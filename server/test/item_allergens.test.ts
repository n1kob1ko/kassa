import { randomBytes, randomUUID } from 'node:crypto';
import { readdir, readFile } from 'node:fs/promises';
import pg from 'pg';
import { afterAll, beforeAll, expect, test } from 'vitest';
import { withBusiness } from '../src/db/tenant.js';
import { MenuImportError, parseMenuFile } from '../src/menu/parse_menu.js';
import { testApp, type TestApp } from './support/app.js';
import { createBusiness, menuFixture } from './support/businesses.js';
import { createStaff, pairDevice, pull, syncFixture } from './support/device.js';
import { createProvider } from './support/admin_data.js';
import { createTestDb, withDatabase } from './support/db.js';
import { entry, pushEntries } from './support/push.js';
import { authed, type TestUser } from './support/users.js';

// Stufe 3b: die Allergene eines Artikels am Server (Spec 5.3 "Abgleich", 5.5). Drei Zustände auf dem ganzen Weg:
// nicht erfasst (null), keine ('' / []) und Buchstaben ('A,C,G' / ["A","C","G"]).
// Die Beispieldatei `item_allergens.json` entsteht aus dem, was das Tablet sendet und erwartet (Task 7).

type PullRow = Record<string, unknown> & { id: string };
const SHARED = syncFixture('item_allergens') as { push: { seq: number }[]; pullRows: PullRow[]; pullRowOld: PullRow };

let f: TestApp;
let provider: TestUser;

beforeAll(async () => {
  f = await testApp();
  provider = await createProvider(f.app, f.db);
});
afterAll(async () => {
  await f.close();
});

const T0 = new Date('2026-11-18T10:00:00.000Z');
const NOW = new Date('2026-11-30T12:00:00.000Z');

/** Ein eigener Betrieb aus einer Beispieldatei mit gekoppeltem Tablet. */
async function site(fixture = 'beispiel-imbiss'): Promise<{ b: string; token: string }> {
  // Angelegt vor allen Änderungen der Tests: jeder Zeitpunkt des Artikels ist T0.
  f.now.value = T0;
  const b = (await createBusiness(f.app, provider.cookie, fixture)).id;
  await createStaff(f.app, provider.cookie, b, { name: 'Chefin', role: 'chef', pin: '1234' });
  const { token } = await pairDevice(f.app, provider.cookie, b);
  return { b, token };
}

const item = async (b: string, id: string) =>
  (await withBusiness(f.db, b, (c) => c.query('select * from items where id = $1', [id]))).rows[0];
const change = (itemId: string, value: unknown, changedAt: string) => ({ itemId, field: 'allergens', value, changedAt });
const send = (token: string, seq: number, c: object) => pushEntries(f.app, token, randomUUID(), [entry(seq, 'item_change', c)]);
const status = (r: { results: { status: string; reason?: string }[] }) =>
  r.results[0]!.reason ? `${r.results[0]!.status}/${r.results[0]!.reason}` : r.results[0]!.status;
const pulledItems = async (token: string, since = 0): Promise<PullRow[]> => (await pull(f.app, token, `?since=${since}`)).json().items;
const pulledItem = async (token: string, id: string) => (await pulledItems(token)).find((i) => i.id === id)!;

/** Spielt eine Speisekarten-Datei über die Verwaltung ein und gibt die Zusammenfassung zurück. */
async function importFile(b: string, menuFile: string) {
  const res = await f.app.inject({
    method: 'POST',
    url: `/api/admin/businesses/${b}/menu`,
    headers: authed(provider.cookie),
    payload: { menuFile },
  });
  expect(res.statusCode).toBe(200);
  return res.json().summary;
}

// 0008 auf einer Datenbank mit Stand 0007.
const MIGRATIONS = new URL('../migrations/', import.meta.url);

async function migrateTo(c: pg.Client, last: string): Promise<string[]> {
  await c.query('create table if not exists schema_migrations (name text primary key, applied_at timestamptz not null default now())');
  const done = new Set((await c.query<{ name: string }>('select name from schema_migrations')).rows.map((r) => r.name));
  const names = (await readdir(MIGRATIONS)).filter((n) => n.endsWith('.sql') && n <= last && !done.has(n)).sort();
  for (const name of names) {
    await c.query('begin');
    await c.query(await readFile(new URL(name, MIGRATIONS), 'utf8'));
    await c.query('insert into schema_migrations (name) values ($1)', [name]);
    await c.query('commit');
  }
  return names;
}

test('0008 auf Stand 0007 mit Artikeln: allergens ist null, change_seq bleibt, läuft nur einmal', async () => {
  const own = await createTestDb({ migrated: false });
  const database = `kassa_test_mig_${randomBytes(6).toString('hex')}`;
  const admin = new pg.Client({ connectionString: own.ownerUrl });
  await admin.connect();
  await admin.query(`create database ${database}`);
  const c = new pg.Client({ connectionString: withDatabase(own.ownerUrl, database) });
  await c.connect();
  try {
    await migrateTo(c, '0007_course_called.sql');
    const biz = (await c.query<{ id: string }>(`insert into businesses (name, change_seq) values ('Beispiel-Gasthaus', nextval('change_seq')) returning id`)).rows[0]!.id;
    await c.query(`insert into categories (business_id, id, name, position, change_seq) values ($1, 'speisen', 'Speisen', 0, nextval('change_seq'))`, [biz]);
    for (const [i, id] of ['schnitzel', 'salat', 'tagessuppe'].entries()) {
      await c.query(
        `insert into items (business_id, id, name, price_cents, category_id, tax_percent, tags, position, change_seq)
         values ($1, $2, $2, 990, 'speisen', 10, 'vegan', $3, nextval('change_seq'))`,
        [biz, id, i],
      );
    }
    const before = (await c.query('select * from items order by id')).rows;
    const seqBefore = (await c.query('select last_value from change_seq')).rows;
    expect(before).toHaveLength(3);
    expect(Object.keys(before[0]!)).not.toContain('allergens');

    expect(await migrateTo(c, '0008_item_allergens.sql')).toEqual(['0008_item_allergens.sql']);

    const after = (await c.query('select * from items order by id')).rows;
    expect(after).toHaveLength(3);
    for (const [i, row] of after.entries()) {
      const { allergens, allergens_changed_at, ...rest } = row;
      // Kein Wert = nicht erfasst; alles andere, auch die Änderungs-Nummer, wie vorher.
      expect(allergens).toBeNull();
      expect(allergens_changed_at).toBeInstanceOf(Date);
      expect(rest).toEqual(before[i]);
    }
    expect((await c.query('select last_value from change_seq')).rows).toEqual(seqBefore);
    // Die Spalte des Zeitpunkts darf nicht fehlen, ein neuer Artikel ohne Angabe ist nicht erfasst.
    await c.query(
      `insert into items (business_id, id, name, price_cents, category_id, tax_percent, position, change_seq)
       values ($1, 'neu', 'Neu', 100, 'speisen', 10, 3, nextval('change_seq'))`,
      [biz],
    );
    expect((await c.query(`select allergens, allergens_changed_at is not null as has_at from items where id = 'neu'`)).rows).toEqual([
      { allergens: null, has_at: true },
    ]);
    await expect(c.query(`update items set allergens_changed_at = null where id = 'neu'`)).rejects.toThrow(/null/);

    // Ein zweiter Lauf wendet 0008 nicht noch einmal an.
    expect(await migrateTo(c, '0008_item_allergens.sql')).toEqual([]);
    expect((await c.query(`select count(*)::int as n from schema_migrations where name = '0008_item_allergens.sql'`)).rows).toEqual([{ n: 1 }]);
  } finally {
    await c.end();
    await admin.query(`drop database if exists ${database} with (force)`);
    await admin.end();
    await own.drop();
  }
});

test('Tablet sendet ["G","A","A"]: gespeichert "A,G"; der Abruf liefert ["A","G"]', async () => {
  const { b, token } = await site();
  f.now.value = NOW;
  const before = await item(b, 'huhn-bowl');
  const res = await send(token, 1, change('huhn-bowl', ['G', 'A', 'A'], '2026-11-30T09:00:00.000Z'));
  expect(res.results).toEqual([{ seq: 1, status: 'accepted' }]);
  const row = await item(b, 'huhn-bowl');
  expect(row.allergens).toBe('A,G');
  expect(row.allergens_changed_at.toISOString()).toBe('2026-11-30T09:00:00.000Z');
  expect(Number(row.change_seq)).toBeGreaterThan(Number(before.change_seq));
  const delta = await pulledItems(token, Number(before.change_seq));
  expect(delta.find((i) => i.id === 'huhn-bowl')!.allergens).toEqual(['A', 'G']);
});

test('Tablet sendet []: gespeichert ""; der Abruf liefert []', async () => {
  const { b, token } = await site();
  f.now.value = NOW;
  const res = await send(token, 1, change('huhn-bowl', [], '2026-11-30T09:00:00.000Z'));
  expect(res.results).toEqual([{ seq: 1, status: 'accepted' }]);
  expect((await item(b, 'huhn-bowl')).allergens).toBe('');
  expect((await pulledItem(token, 'huhn-bowl')).allergens).toEqual([]);
});

test('Tablet sendet null: kein Wert; der Abruf liefert null', async () => {
  const { b, token } = await site();
  f.now.value = NOW;
  await send(token, 1, change('huhn-bowl', ['D'], '2026-11-30T09:00:00.000Z'));
  expect((await item(b, 'huhn-bowl')).allergens).toBe('D');
  const res = await send(token, 2, change('huhn-bowl', null, '2026-11-30T09:01:00.000Z'));
  expect(res.results).toEqual([{ seq: 2, status: 'accepted' }]);
  expect((await item(b, 'huhn-bowl')).allergens).toBeNull();
  const got = await pulledItem(token, 'huhn-bowl');
  // Ausdrücklich null, nicht fehlend.
  expect(Object.keys(got)).toContain('allergens');
  expect(got.allergens).toBeNull();
});

test('gemeinsame Datei item_allergens.json: nach jedem der drei Einträge liefert der Abruf die Zeile aus pullRows', async () => {
  expect(SHARED.push).toHaveLength(3);
  expect(SHARED.pullRows).toHaveLength(3);
  const { token } = await site();
  f.now.value = NOW;
  const deviceId = randomUUID();
  for (const [i, e] of SHARED.push.entries()) {
    const res = await pushEntries(f.app, token, deviceId, [e]);
    expect(res.results).toEqual([{ seq: e.seq, status: 'accepted' }]);
    expect(await pulledItem(token, 'huhn-bowl')).toEqual(SHARED.pullRows[i]);
  }
});

test('eine ältere Änderung gewinnt nicht; bei anderem Wert steigt nur die Änderungs-Nummer', async () => {
  const { b, token } = await site();
  f.now.value = NOW;
  await send(token, 1, change('huhn-bowl', ['A', 'G'], '2026-11-30T10:00:00.000Z'));
  const start = await item(b, 'huhn-bowl');

  // Älter mit demselben Wert: nichts ändert sich, auch die Nummer nicht.
  expect(status(await send(token, 2, change('huhn-bowl', ['G', 'A'], '2026-11-30T09:00:00.000Z')))).toBe('accepted');
  expect(await item(b, 'huhn-bowl')).toEqual(start);

  // Älter mit anderem Wert: Wert und Zeitpunkt bleiben, die Nummer steigt, der Abruf bringt den Wert des Servers.
  expect(status(await send(token, 3, change('huhn-bowl', ['C'], '2026-11-30T09:00:00.000Z')))).toBe('accepted');
  const after = await item(b, 'huhn-bowl');
  expect(after).toEqual({ ...start, change_seq: after.change_seq });
  expect(Number(after.change_seq)).toBeGreaterThan(Number(start.change_seq));
  const delta = await pulledItems(token, Number(start.change_seq));
  expect(delta.find((i) => i.id === 'huhn-bowl')!.allergens).toEqual(['A', 'G']);

  // "nicht erfasst" und "keine" sind verschiedene Werte: ein älteres [] gegen null hebt die Nummer.
  await send(token, 4, change('huhn-bowl', null, '2026-11-30T11:00:00.000Z'));
  const nul = await item(b, 'huhn-bowl');
  expect(nul.allergens).toBeNull();
  expect(status(await send(token, 5, change('huhn-bowl', [], '2026-11-30T10:30:00.000Z')))).toBe('accepted');
  const still = await item(b, 'huhn-bowl');
  expect(still.allergens).toBeNull();
  expect(Number(still.change_seq)).toBeGreaterThan(Number(nul.change_seq));
  // Älter und auch null: nichts ändert sich.
  expect(status(await send(token, 6, change('huhn-bowl', null, '2026-11-30T10:30:00.000Z')))).toBe('accepted');
  expect(await item(b, 'huhn-bowl')).toEqual(still);
});

test('["X"], "A" (Text statt Liste) und 15 Einträge werden als ungültig abgelehnt', async () => {
  const { b, token } = await site();
  f.now.value = NOW;
  const before = await item(b, 'huhn-bowl');
  const fifteen = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'L', 'M', 'N', 'O', 'P', 'R', 'A'];
  const results = [
    await send(token, 1, change('huhn-bowl', ['X'], '2026-11-30T09:00:00.000Z')),
    await send(token, 2, change('huhn-bowl', 'A', '2026-11-30T09:00:00.000Z')),
    await send(token, 3, change('huhn-bowl', fifteen, '2026-11-30T09:00:00.000Z')),
    await send(token, 4, change('huhn-bowl', ['a'], '2026-11-30T09:00:00.000Z')),
  ];
  expect(results.map(status)).toEqual(['rejected/invalid', 'rejected/invalid', 'rejected/invalid', 'rejected/invalid']);
  expect(await item(b, 'huhn-bowl')).toEqual(before);
  // Alle 14 auf einmal gehen.
  expect(status(await send(token, 5, change('huhn-bowl', fifteen.slice(0, 14), '2026-11-30T09:00:00.000Z')))).toBe('accepted');
  expect((await item(b, 'huhn-bowl')).allergens).toBe('A,B,C,D,E,F,G,H,L,M,N,O,P,R');
});

test('Einspielen von allergene.json: vier Artikel mit Wert, der fünfte ohne; der Abruf liefert sie so', async () => {
  const { b, token } = await site('allergene');
  type Row = { id: string; allergens: string | null; allergens_changed_at: Date };
  const rows = (await withBusiness(f.db, b, (c) => c.query<Row>('select id, allergens, allergens_changed_at from items'))).rows;
  const stored = Object.fromEntries(rows.map((r) => [r.id, r]));
  expect(Object.fromEntries(Object.entries(stored).map(([id, r]) => [id, r.allergens]))).toEqual({
    schnitzel: 'A,F,N',
    kaesespaetzle: 'A,G',
    salat: '',
    wasser: '',
    tagessuppe: null,
  });
  for (const r of Object.values(stored)) expect(r.allergens_changed_at).toEqual(T0);
  const pulled = Object.fromEntries((await pulledItems(token)).map((i) => [i.id, i.allergens]));
  expect(pulled).toEqual({ schnitzel: ['A', 'F', 'N'], kaesespaetzle: ['A', 'G'], salat: [], wasser: [], tagessuppe: null });
});

/** allergene.json als Objekt, nach `edit` wieder als Text. */
function allergeneFile(edit: (artikel: Record<string, unknown>[]) => void): string {
  const file = JSON.parse(menuFixture('allergene'));
  edit(file.artikel);
  return JSON.stringify(file);
}

test('erneutes Einspielen ohne den Schlüssel: "A,G" und "" bleiben; nichts zählt als geändert', async () => {
  const { b, token } = await site('allergene');
  const before = (await withBusiness(f.db, b, (c) => c.query('select * from items order by id'))).rows;
  const next = (await pull(f.app, token, '?since=0')).json().next;

  f.now.value = new Date('2026-11-19T12:00:00.000Z');
  const summary = await importFile(b, allergeneFile((artikel) => artikel.forEach((a) => delete a.allergene)));
  expect(summary.items).toEqual({ added: 0, changed: 0, archived: 0 });
  expect((await withBusiness(f.db, b, (c) => c.query('select * from items order by id'))).rows).toEqual(before);
  expect((await pull(f.app, token, `?since=${next}`)).json().items).toEqual([]);

  // Ausdrücklich null in der Datei gilt wie ein fehlender Schlüssel.
  const again = await importFile(b, allergeneFile((artikel) => artikel.forEach((a) => (a.allergene = null))));
  expect(again.items).toEqual({ added: 0, changed: 0, archived: 0 });
  expect((await withBusiness(f.db, b, (c) => c.query('select * from items order by id'))).rows).toEqual(before);

  // Derselbe Wert anders geschrieben ist kein Unterschied.
  const same = await importFile(
    b,
    allergeneFile((artikel) => {
      artikel[0]!.allergene = ['n', 'F', 'a'];
      artikel[1]!.allergene = 'g;a';
      artikel[2]!.allergene = [];
      artikel[3]!.allergene = 'KEINE';
    }),
  );
  expect(same.items).toEqual({ added: 0, changed: 0, archived: 0 });
  expect((await withBusiness(f.db, b, (c) => c.query('select * from items order by id'))).rows).toEqual(before);
});

test('Einspielen mit anderem Wert: zählt als geändert, allergens_changed_at ist neu; eine ältere Änderung vom Tablet verliert danach', async () => {
  const T1 = new Date('2026-11-30T10:00:00.000Z');
  const { b, token } = await site('allergene');
  const before = await item(b, 'kaesespaetzle');
  const untouched = await item(b, 'schnitzel');

  f.now.value = T1;
  const summary = await importFile(
    b,
    allergeneFile((artikel) => {
      artikel[1]!.allergene = 'A';
      artikel[4]!.allergene = '';
    }),
  );
  expect(summary).toEqual({
    categories: { added: 0, changed: 0, archived: 0 },
    items: { added: 0, changed: 2, archived: 0 },
    templates: { added: 0, changed: 0, archived: 0 },
    translations: 0,
  });
  const k = await item(b, 'kaesespaetzle');
  expect(k.allergens).toBe('A');
  expect(k.allergens_changed_at).toEqual(T1);
  expect(Number(k.change_seq)).toBeGreaterThan(Number(before.change_seq));
  // Die anderen Zeitpunkte bleiben.
  expect([k.price_changed_at, k.tags_changed_at]).toEqual([before.price_changed_at, before.tags_changed_at]);
  const soup = await item(b, 'tagessuppe');
  expect([soup.allergens, soup.allergens_changed_at]).toEqual(['', T1]);
  expect(await item(b, 'schnitzel')).toEqual(untouched);

  // Das Tablet hat vor dem Einspielen etwas anderes erfasst: es verliert, der Abruf bringt den Wert aus der Datei.
  f.now.value = NOW;
  expect(status(await send(token, 1, change('kaesespaetzle', ['G'], '2026-11-30T09:00:00.000Z')))).toBe('accepted');
  expect((await item(b, 'kaesespaetzle')).allergens).toBe('A');
  expect((await pulledItem(token, 'kaesespaetzle')).allergens).toEqual(['A']);
  // Eine spätere gewinnt.
  expect(status(await send(token, 2, change('kaesespaetzle', ['G'], '2026-11-30T11:00:00.000Z')))).toBe('accepted');
  expect((await item(b, 'kaesespaetzle')).allergens).toBe('G');
});

test('Tablet mit 1.14.0 (kennt das Feld nicht): der Abruf hat dieselben übrigen Felder wie bisher', async () => {
  const { token } = await site();
  const { allergens, ...rest } = await pulledItem(token, 'huhn-bowl');
  expect(allergens).toBeNull();
  expect(rest).toEqual(SHARED.pullRowOld);
  // Jede Zeile trägt das Feld, auch ohne Wert.
  for (const i of await pulledItems(token)) expect(Object.keys(i)).toContain('allergens');
  // Was 1.14.0 sendet, geht wie vorher.
  f.now.value = NOW;
  const res = await send(token, 1, { itemId: 'huhn-bowl', field: 'priceCents', value: 1090, changedAt: '2026-11-30T09:00:00.000Z' });
  expect(res.results).toEqual([{ seq: 1, status: 'accepted' }]);
  const { allergens: still, ...after } = await pulledItem(token, 'huhn-bowl');
  expect(still).toBeNull();
  expect(after).toEqual({ ...SHARED.pullRowOld, priceCents: 1090 });
});

test('Leser der Datei wie am Tablet: Text, Liste, "keine", null und die Meldungen', () => {
  const file = (allergene: string | undefined) =>
    `{"betrieb":"Beispiel-Gasthaus","kategorien":[{"id":"k","name":"K"}],"artikel":[{"id":"bowl","name":"Bowl","preis_cent":990,"kategorie":"k","mwst":10${allergene === undefined ? '' : `,"allergene":${allergene}`}}]}`;
  const parsed = (allergene: string | undefined) => parseMenuFile(file(allergene)).items[0]!;
  const problems = (allergene: string) => {
    try {
      parseMenuFile(file(allergene));
    } catch (e) {
      expect(e).toBeInstanceOf(MenuImportError);
      return (e as MenuImportError).problems;
    }
    throw new Error('kein Fehler');
  };
  const msg = (piece: string) => [`Artikel "bowl": Allergen "${piece}" kennt die Kassa nicht.`];

  expect(parsed('"a;c g"').allergens).toEqual(['A', 'C', 'G']);
  expect(parsed('" G, A ,,a "').allergens).toEqual(['A', 'G']);
  expect(parsed('["g", " A "]').allergens).toEqual(['A', 'G']);
  expect(parsed('"KEINE"').allergens).toEqual([]);
  expect(parsed('" Keine "').allergens).toEqual([]);
  expect(parsed('""').allergens).toEqual([]);
  expect(parsed('"  "').allergens).toEqual([]);
  expect(parsed('[]').allergens).toEqual([]);
  expect(parsed('null')).not.toHaveProperty('allergens');
  expect(parsed(undefined)).not.toHaveProperty('allergens');

  expect(problems('"A, X"')).toEqual(msg('X'));
  // Das erste unbekannte Stück, wie es in der Datei steht.
  expect(problems('"A, q, Z"')).toEqual(msg('q'));
  expect(problems('"keine, A"')).toEqual(msg('keine'));
  expect(problems('["A, C"]')).toEqual(msg('A, C'));
  expect(problems('[""]')).toEqual(msg(''));
  expect(problems('5')).toEqual(msg('5'));
  expect(problems('true')).toEqual(msg('true'));
  expect(problems('{"a":1}')).toEqual(msg('{"a":1}'));
  expect(problems('["A", 5]')).toEqual(msg('5'));
  expect(problems('["A", ["C"]]')).toEqual(msg('["C"]'));
  // Ein Eintrag, der kein Text ist, zählt vor einem unbekannten Buchstaben (am Tablet wird erst die Liste gelesen).
  expect(problems('["X", 5]')).toEqual(msg('5'));
});
