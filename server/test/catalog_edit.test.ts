import { randomBytes, randomUUID } from 'node:crypto';
import { readdir, readFile } from 'node:fs/promises';
import pg from 'pg';
import { afterAll, beforeAll, describe, expect, test } from 'vitest';
import { withBusiness } from '../src/db/tenant.js';
import { testApp, type TestApp } from './support/app.js';
import { createBusiness, menuFixture } from './support/businesses.js';
import { createStaff, pairDevice, pull } from './support/device.js';
import { createProvider } from './support/admin_data.js';
import { createTestDb, withDatabase } from './support/db.js';
import { pushEntries } from './support/push.js';
import { authed, type TestUser } from './support/users.js';

// 1.22.0: Artikel und Kategorien am Tablet anlegen, ändern, stilllegen (Spec 2026-12-29-artikel-selbst-verwalten).

let f: TestApp;
let provider: TestUser;

beforeAll(async () => {
  f = await testApp();
  f.now.value = new Date('2026-12-29T09:00:00.000Z');
  provider = await createProvider(f.app, f.db);
});
afterAll(async () => {
  await f.close();
});

const T0 = new Date('2026-12-29T10:00:00.000Z');
const NOW = new Date('2026-12-29T12:00:00.000Z');

/** Ein eigener Betrieb aus beispiel-imbiss (Kategorien bowls, getraenke) mit gekoppeltem Tablet. */
async function site(): Promise<{ b: string; token: string }> {
  f.now.value = T0;
  const b = (await createBusiness(f.app, provider.cookie, 'beispiel-imbiss')).id;
  await createStaff(f.app, provider.cookie, b, { name: 'Chefin', role: 'chef', pin: '1234' });
  const { token } = await pairDevice(f.app, provider.cookie, b);
  f.now.value = NOW;
  return { b, token };
}

type R = { results: { seq: number; status: string; reason?: string }[] };
const statuses = (r: R) => r.results.map((x) => (x.reason ? `${x.status}/${x.reason}` : x.status));
const send = (token: string, ...entries: [string, object][]) =>
  pushEntries(f.app, token, randomUUID(), entries.map(([kind, body], i) => ({ seq: i + 1, kind, ...body }))) as Promise<R>;
const row = async (b: string, table: 'items' | 'categories', id: string) =>
  (await withBusiness(f.db, b, (c) => c.query(`select * from ${table} where id = $1`, [id]))).rows[0];
const newItem = (over: Record<string, unknown> = {}) => ({
  item: {
    id: 'k-abc123def456',
    name: 'Mango Lassi',
    priceCents: 450,
    categoryId: 'getraenke',
    taxPercent: 10,
    depositCents: 0,
    tags: ['vegan'],
    position: 99,
    createdAt: '2026-12-29T11:00:00.000Z',
    ...over,
  },
});
const itemChange = (itemId: string, field: string, value: unknown, changedAt = '2026-12-29T11:30:00.000Z') => ({
  change: { itemId, field, value, changedAt },
});
const categoryChange = (categoryId: string, field: string, value: unknown, changedAt = '2026-12-29T11:30:00.000Z') => ({
  change: { categoryId, field, value, changedAt },
});

describe('item_create', () => {
  test('legt den Artikel mit origin kassa an, im Verkauf; das Holen liefert ihn', async () => {
    const { b, token } = await site();
    expect(statuses(await send(token, ['item_create', newItem()]))).toEqual(['accepted']);
    const r = await row(b, 'items', 'k-abc123def456');
    expect(r).toMatchObject({
      name: 'Mango Lassi',
      price_cents: 450,
      category_id: 'getraenke',
      tax_percent: 10,
      deposit_cents: 0,
      tags: 'vegan',
      position: 99,
      origin: 'kassa',
      in_sale: true,
      favorite: false,
      archived: false,
      allergens: null,
    });
    for (const col of ['price_changed_at', 'name_changed_at', 'tax_changed_at', 'category_changed_at', 'archived_changed_at']) {
      expect((r[col] as Date).toISOString()).toBe('2026-12-29T11:00:00.000Z');
    }
    const pulled = (await pull(f.app, token, '?since=0')).json().items.find((i: { id: string }) => i.id === 'k-abc123def456');
    expect(pulled).toMatchObject({ name: 'Mango Lassi', priceCents: 450, taxPercent: 10, archived: false });
  });

  test('zweimal gesendet: angenommen, ändert nichts', async () => {
    const { b, token } = await site();
    await send(token, ['item_create', newItem()]);
    const first = await row(b, 'items', 'k-abc123def456');
    expect(statuses(await send(token, ['item_create', newItem({ name: 'Anders', priceCents: 1 })]))).toEqual(['accepted']);
    expect(await row(b, 'items', 'k-abc123def456')).toEqual(first);
  });

  test('unbekannte Kategorie wird abgelehnt; eine Kategorie aus derselben Sendung davor geht', async () => {
    const { b, token } = await site();
    expect(statuses(await send(token, ['item_create', newItem({ categoryId: 'k-neu000000000' })]))).toEqual([
      'rejected/unknown_category',
    ]);
    const res = await send(
      token,
      ['category_create', { category: { id: 'k-neu000000000', name: 'Desserts', position: 5, createdAt: '2026-12-29T11:00:00.000Z' } }],
      ['item_create', newItem({ categoryId: 'k-neu000000000' })],
    );
    expect(statuses(res)).toEqual(['accepted', 'accepted']);
    expect(await row(b, 'categories', 'k-neu000000000')).toMatchObject({ name: 'Desserts', origin: 'kassa', archived: false });
  });

  test('Satz 5, leerer Name und negativer Preis sind nicht lesbar', async () => {
    const { token } = await site();
    const res = await send(
      token,
      ['item_create', newItem({ taxPercent: 5 })],
      ['item_create', newItem({ name: '   ' })],
      ['item_create', newItem({ priceCents: -1 })],
    );
    expect(statuses(res)).toEqual(['rejected/invalid', 'rejected/invalid', 'rejected/invalid']);
  });

  test('Zeitpunkt in der Zukunft gilt als jetzt', async () => {
    const { b, token } = await site();
    await send(token, ['item_create', newItem({ createdAt: '2027-01-01T00:00:00.000Z' })]);
    expect(((await row(b, 'items', 'k-abc123def456')).name_changed_at as Date).toISOString()).toBe(NOW.toISOString());
  });
});

describe('item_change mit Name, Satz, Kategorie, stillgelegt', () => {
  test('alle vier Felder werden gesetzt und kommen beim Holen', async () => {
    const { b, token } = await site();
    const before = Number((await row(b, 'items', 'cola')).change_seq);
    const res = await send(
      token,
      ['item_change', itemChange('cola', 'name', '  Cola Zero ')],
      ['item_change', itemChange('cola', 'taxPercent', 10)],
      ['item_change', itemChange('cola', 'categoryId', 'bowls')],
      ['item_change', itemChange('cola', 'archived', true)],
    );
    expect(statuses(res)).toEqual(['accepted', 'accepted', 'accepted', 'accepted']);
    const r = await row(b, 'items', 'cola');
    expect(r).toMatchObject({ name: 'Cola Zero', tax_percent: 10, category_id: 'bowls', archived: true });
    expect(Number(r.change_seq)).toBeGreaterThan(before);
    const pulled = (await pull(f.app, token, `?since=${before}`)).json().items.find((i: { id: string }) => i.id === 'cola');
    expect(pulled).toMatchObject({ name: 'Cola Zero', taxPercent: 10, categoryId: 'bowls', archived: true });
  });

  test('eine ältere Änderung gewinnt nicht', async () => {
    const { b, token } = await site();
    await send(token, ['item_change', itemChange('cola', 'name', 'Neu', '2026-12-29T11:30:00.000Z')]);
    await send(token, ['item_change', itemChange('cola', 'name', 'Alt', '2026-12-29T11:00:00.000Z')]);
    expect((await row(b, 'items', 'cola')).name).toBe('Neu');
  });

  test('unbekannte Kategorie wird abgelehnt, Satz 5 ist nicht lesbar', async () => {
    const { b, token } = await site();
    const res = await send(
      token,
      ['item_change', itemChange('cola', 'categoryId', 'gibt-es-nicht')],
      ['item_change', itemChange('cola', 'taxPercent', 5)],
    );
    expect(statuses(res)).toEqual(['rejected/unknown_category', 'rejected/invalid']);
    expect(await row(b, 'items', 'cola')).toMatchObject({ category_id: 'getraenke', tax_percent: 20 });
  });
});

describe('category_change', () => {
  test('Name und stillgelegt, spätere gewinnt, unbekannt abgelehnt', async () => {
    const { b, token } = await site();
    // Stilllegen geht nur ohne aktive Artikel (sonst bleibt die Kategorie, siehe unten).
    await withBusiness(f.db, b, (c) => c.query("update items set archived = true where category_id = 'bowls'"));
    const res = await send(
      token,
      ['category_change', categoryChange('getraenke', 'name', 'Drinks')],
      ['category_change', categoryChange('getraenke', 'name', 'Alt', '2026-12-29T11:00:00.000Z')],
      ['category_change', categoryChange('bowls', 'archived', true)],
      ['category_change', categoryChange('nix', 'name', 'X')],
    );
    expect(statuses(res)).toEqual(['accepted', 'accepted', 'accepted', 'rejected/unknown_category']);
    expect(await row(b, 'categories', 'getraenke')).toMatchObject({ name: 'Drinks' });
    expect(await row(b, 'categories', 'bowls')).toMatchObject({ archived: true });
    const cats = (await pull(f.app, token, '?since=0')).json().categories;
    expect(cats).toContainEqual(expect.objectContaining({ id: 'getraenke', name: 'Drinks' }));
  });
});

describe('Kategorie mit aktiven Artikeln bleibt sichtbar (zwei Geräte)', () => {
  test('stilllegen, während noch ein aktiver Artikel darin steht: bleibt aktiv, das Holen bringt sie zurück', async () => {
    const { b, token } = await site();
    const before = (await row(b, 'categories', 'getraenke')).change_seq;
    expect(statuses(await send(token, ['category_change', categoryChange('getraenke', 'archived', true)]))).toEqual([
      'accepted',
    ]);
    const r = await row(b, 'categories', 'getraenke');
    expect(r.archived).toBe(false);
    expect(Number(r.change_seq)).toBeGreaterThan(Number(before));
  });

  test('ein Artikel landet in einer inzwischen stillgelegten Kategorie: die Kategorie kommt zurück', async () => {
    const { b, token } = await site();
    await withBusiness(f.db, b, (c) => c.query("update items set archived = true where category_id = 'getraenke'"));
    expect(statuses(await send(token, ['category_change', categoryChange('getraenke', 'archived', true)]))).toEqual([
      'accepted',
    ]);
    expect((await row(b, 'categories', 'getraenke')).archived).toBe(true);
    expect(statuses(await send(token, ['item_create', newItem()]))).toEqual(['accepted']);
    expect((await row(b, 'categories', 'getraenke')).archived).toBe(false);
    // Später am Tablet: erst den Artikel, dann die Kategorie entfernen geht; zurückgeholt kommt sie wieder.
    f.now.value = new Date('2026-12-29T13:00:00.000Z');
    await send(token, ['item_change', itemChange('k-abc123def456', 'archived', true, '2026-12-29T12:41:00.000Z')]);
    await send(token, ['category_change', categoryChange('getraenke', 'archived', true, '2026-12-29T12:42:00.000Z')]);
    expect((await row(b, 'categories', 'getraenke')).archived).toBe(true);
    await send(token, ['item_change', itemChange('k-abc123def456', 'archived', false, '2026-12-29T12:43:00.000Z')]);
    expect((await row(b, 'categories', 'getraenke')).archived).toBe(false);
  });
});

describe('Einspielen der Datei', () => {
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
  const withoutDrinks = () => {
    const file = JSON.parse(menuFixture('beispiel-imbiss'));
    file.kategorien = file.kategorien.filter((k: { id: string }) => k.id !== 'getraenke');
    file.artikel = file.artikel.filter((a: { kategorie: string }) => a.kategorie !== 'getraenke');
    return JSON.stringify(file);
  };

  test('Kassa-Artikel und Kassa-Kategorien bleiben; eine Kategorie mit aktivem Kassa-Artikel auch', async () => {
    const { b, token } = await site();
    await send(
      token,
      ['category_create', { category: { id: 'k-dessert00000', name: 'Desserts', position: 9, createdAt: '2026-12-29T11:00:00.000Z' } }],
      ['item_create', newItem({ id: 'k-eis000000000', categoryId: 'k-dessert00000' })],
      ['item_create', newItem({ id: 'k-lassi0000000', categoryId: 'getraenke' })],
    );
    const summary = await importFile(b, withoutDrinks());
    expect(summary.items.archived).toBe(1); // nur cola
    expect(summary.categories.archived).toBe(0);
    expect(await row(b, 'items', 'cola')).toMatchObject({ archived: true });
    expect(await row(b, 'items', 'k-eis000000000')).toMatchObject({ archived: false });
    expect(await row(b, 'items', 'k-lassi0000000')).toMatchObject({ archived: false });
    expect(await row(b, 'categories', 'getraenke')).toMatchObject({ archived: false });
    expect(await row(b, 'categories', 'k-dessert00000')).toMatchObject({ archived: false });
  });

  test('ohne aktiven Kassa-Artikel wird die Kategorie wie bisher stillgelegt', async () => {
    const { b, token } = await site();
    await send(token, ['item_create', newItem({ id: 'k-lassi0000000' })], ['item_change', itemChange('k-lassi0000000', 'archived', true)]);
    const summary = await importFile(b, withoutDrinks());
    expect(summary.categories.archived).toBe(1);
    expect(await row(b, 'categories', 'getraenke')).toMatchObject({ archived: true });
  });

  test('die Datei setzt die Zeitpunkte der Felder, die sie ändert; ein am Tablet stillgelegter Artikel aus der Datei kommt zurück', async () => {
    const { b, token } = await site();
    await send(token, ['item_change', itemChange('cola', 'archived', true)], ['item_change', itemChange('huhn-bowl', 'name', 'Hendl')]);
    f.now.value = new Date('2026-12-29T13:00:00.000Z');
    await importFile(b, menuFixture('beispiel-imbiss'));
    const cola = await row(b, 'items', 'cola');
    expect(cola.archived).toBe(false);
    expect((cola.archived_changed_at as Date).toISOString()).toBe('2026-12-29T13:00:00.000Z');
    expect((cola.name_changed_at as Date).toISOString()).toBe(T0.toISOString());
    const bowl = await row(b, 'items', 'huhn-bowl');
    expect(bowl.name).not.toBe('Hendl');
    expect((bowl.name_changed_at as Date).toISOString()).toBe('2026-12-29T13:00:00.000Z');
    expect((bowl.tax_changed_at as Date).toISOString()).toBe(T0.toISOString());
  });
});

// 0011 auf einer Datenbank mit Stand 0010.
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

test('0011 auf Stand 0010: origin menu, change_seq bleibt, nur menu und kassa erlaubt, läuft nur einmal', async () => {
  const own = await createTestDb({ migrated: false });
  const database = `kassa_test_mig_${randomBytes(6).toString('hex')}`;
  const admin = new pg.Client({ connectionString: own.ownerUrl });
  await admin.connect();
  await admin.query(`create database ${database}`);
  const c = new pg.Client({ connectionString: withDatabase(own.ownerUrl, database) });
  await c.connect();
  try {
    await migrateTo(c, '0010_business_plan.sql');
    const biz = (await c.query<{ id: string }>(`insert into businesses (name, change_seq) values ('Beispiel', nextval('change_seq')) returning id`))
      .rows[0]!.id;
    await c.query(`insert into categories (business_id, id, name, position, change_seq) values ($1, 'k', 'K', 0, nextval('change_seq'))`, [biz]);
    await c.query(
      `insert into items (business_id, id, name, price_cents, category_id, tax_percent, position, change_seq)
       values ($1, 'a', 'A', 100, 'k', 20, 0, nextval('change_seq'))`,
      [biz],
    );
    const before = (await c.query('select change_seq from items')).rows;

    expect(await migrateTo(c, '0011_kassa_items.sql')).toEqual(['0011_kassa_items.sql']);

    expect((await c.query('select change_seq from items')).rows).toEqual(before);
    expect((await c.query('select origin from items')).rows).toEqual([{ origin: 'menu' }]);
    expect((await c.query('select origin from categories')).rows).toEqual([{ origin: 'menu' }]);
    await c.query(`update items set origin = 'kassa'`);
    await expect(c.query(`update items set origin = 'x'`)).rejects.toThrow(/check constraint/);
    await expect(c.query(`update categories set origin = 'x'`)).rejects.toThrow(/check constraint/);
    expect(await migrateTo(c, '0011_kassa_items.sql')).toEqual([]);
  } finally {
    await c.end();
    await admin.query(`drop database if exists ${database} with (force)`);
    await admin.end();
    await own.drop();
  }
});
