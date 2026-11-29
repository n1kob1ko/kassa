import { randomUUID } from 'node:crypto';
import pg from 'pg';
import { afterAll, beforeAll, beforeEach, expect, test } from 'vitest';
import { handlers, WRITE_KINDS } from '../src/device/push.js';
import { withBusiness, withSystem } from '../src/db/tenant.js';
import { testApp, type TestApp } from './support/app.js';
import { createBusiness } from './support/businesses.js';
import { createStaff, pairDevice, syncFixture } from './support/device.js';
import { pushEntries, reportKinds } from './support/push.js';
import { createProvider } from './support/admin_data.js';
import { createTestDb } from './support/db.js';
import type { TestUser } from './support/users.js';

// Stufe 2: das Protokoll der Bestellungen (Eintrag order_event). Der Server prüft nur die Form und legt ab, unveränderlich.

type OrderEvent = {
  seq: number;
  kind: 'order_event';
  orderId: string;
  eventSeq: number;
  at: string;
  businessDayId: string;
  staffId: string;
  staffName: string;
  event: string;
  details: Record<string, unknown>;
};

const FIXTURE = syncFixture('order_events') as { deviceId: string; entries: OrderEvent[] };

let f: TestApp;
let provider: TestUser;
let a: string;
let t: string;
let reg: string;

beforeAll(async () => {
  f = await testApp();
  provider = await createProvider(f.app, f.db);
});
afterAll(async () => {
  await f.close();
});

async function newSite(): Promise<{ businessId: string; token: string; registerId: string }> {
  const businessId = (await createBusiness(f.app, provider.cookie)).id;
  await createStaff(f.app, provider.cookie, businessId, { name: 'Chefin', role: 'chef', pin: '1234' });
  const { token, registerId } = await pairDevice(f.app, provider.cookie, businessId);
  return { businessId, token, registerId };
}

// Jeder Test in einem eigenen Betrieb.
beforeEach(async () => {
  ({ businessId: a, token: t, registerId: reg } = await newSite());
});

const rows = (biz: string, sql: string, params: unknown[] = []) =>
  withBusiness(f.db, biz, async (c) => (await c.query(sql, params)).rows);
const push = (entries: object[], token = t) => pushEntries(f.app, token, FIXTURE.deviceId, entries);
const stored = (biz: string) =>
  rows(
    biz,
    `select register_id, order_id, seq, to_char(at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') as at, business_day_id,
            staff_id, staff_name, kind, details
       from order_events order by order_id, seq`,
  );
/** Ein Eintrag aus order_events.json mit neuer seq und geänderten Feldern. */
const event = (i: number, o: Record<string, unknown> = {}): Record<string, unknown> => ({ ...FIXTURE.entries[i]!, ...o });

test('order_events.json: eine Bestellung mit jeder Art, laufende Nummern ab 1, Einzelheiten wie am Tablet', () => {
  const entries = FIXTURE.entries;
  expect(entries.map((e) => e.eventSeq)).toEqual(entries.map((_, i) => i + 1));
  expect(new Set(entries.map((e) => e.orderId)).size).toBe(1);
  expect([...new Set(entries.map((e) => e.event))].sort()).toEqual(
    ['closed', 'interim_printed', 'line_cancelled', 'moved', 'opened', 'paid', 'payment_voided', 'reopened', 'round'],
  );
  // "alles Offene stornieren" trägt all: true, ein Einzel-Storno nicht.
  const cancels = entries.filter((e) => e.event === 'line_cancelled');
  expect(cancels.map((e) => e.details.all ?? false)).toEqual([false, true, true, true]);
  expect(Object.keys(entries[0]!)).toEqual(['seq', 'kind', 'orderId', 'eventSeq', 'at', 'businessDayId', 'staffId', 'staffName', 'event', 'details']);
});

test('legt jeden Eintrag aus order_events.json ab', async () => {
  const res = await push(FIXTURE.entries);
  expect(res.status).toBe(200);
  expect(res.results).toEqual(FIXTURE.entries.map((e) => ({ seq: e.seq, status: 'accepted' })));
  expect(await stored(a)).toEqual(
    FIXTURE.entries.map((e) => ({
      register_id: reg,
      order_id: e.orderId,
      seq: e.eventSeq,
      at: e.at,
      business_day_id: e.businessDayId,
      staff_id: e.staffId,
      staff_name: e.staffName,
      kind: e.event,
      details: e.details,
    })),
  );
  const [received] = await rows(a, 'select bool_and(received_at is not null) as ok from order_events');
  expect(received.ok).toBe(true);
  expect(await reportKinds(f, a)).toEqual([]);
});

test('derselbe Eintrag noch einmal: duplicate, eine Zeile', async () => {
  expect((await push([event(1)])).results).toEqual([{ seq: 102, status: 'accepted' }]);
  // Auch mit anderer seq der Sendung und mit anderer Reihenfolge der Schlüssel in details.
  const reordered = Object.fromEntries(Object.entries(FIXTURE.entries[1]!.details).reverse());
  const res = await push([event(1), event(1, { seq: 900, details: reordered })]);
  expect(res.results).toEqual([
    { seq: 102, status: 'duplicate' },
    { seq: 900, status: 'duplicate' },
  ]);
  expect(await rows(a, 'select count(*)::int as n from order_events')).toEqual([{ n: 1 }]);
  expect(await reportKinds(f, a)).toEqual([]);
});

test('gleicher Schlüssel, anderer Inhalt: conflict, der erste bleibt', async () => {
  const first = event(4);
  expect((await push([first])).results).toEqual([{ seq: 105, status: 'accepted' }]);
  const changes: Record<string, unknown>[] = [
    { at: '2026-11-27T12:00:00.001Z' },
    { businessDayId: randomUUID() },
    { staffId: 'staff-chefin' },
    { staffName: 'Chefin' },
    { event: 'closed' },
    { details: { totalCents: 2981 } },
    { details: { totalCents: 2980, extra: true } },
  ];
  const res = await push(changes.map((o, i) => event(4, { seq: 200 + i, ...o })));
  expect(res.results).toEqual(changes.map((_, i) => ({ seq: 200 + i, status: 'rejected', reason: 'conflict' })));
  const [row] = await stored(a);
  expect(row).toMatchObject({ at: first.at, staff_id: 'staff-anna', staff_name: 'Anna', kind: 'interim_printed', details: { totalCents: 2980 } });
  expect(await rows(a, 'select count(*)::int as n from order_events')).toEqual([{ n: 1 }]);
  expect(await reportKinds(f, a)).toEqual(Array(changes.length).fill('order_event_conflict'));
  const [report] = await rows(a, `select content from reports where kind = 'order_event_conflict' limit 1`);
  expect(report.content).toEqual({ orderId: first.orderId, eventSeq: first.eventSeq });
});

test('dieselbe Bestellung und Nummer von einer anderen Kassa ist ein eigener Eintrag', async () => {
  const { token: second, registerId: reg2 } = await pairDevice(f.app, provider.cookie, a);
  expect((await push([event(0)])).results).toEqual([{ seq: 101, status: 'accepted' }]);
  expect((await push([event(0, { staffName: 'Ben' })], second)).results).toEqual([{ seq: 101, status: 'accepted' }]);
  expect((await rows(a, 'select register_id, staff_name from order_events order by staff_name')).map((r) => [r.register_id, r.staff_name])).toEqual([
    [reg, 'Anna'],
    [reg2, 'Ben'],
  ]);
});

test('ein Eintrag zu einem Tag und einer Bestellung, die der Server nicht kennt, wird angenommen', async () => {
  const res = await push([event(6, { businessDayId: randomUUID(), orderId: randomUUID(), details: { receiptId: randomUUID(), units: [] } })]);
  expect(res.results).toEqual([{ seq: 107, status: 'accepted' }]);
});

test('unbekannte Art, fehlendes Feld, details über 64 KB: rejected invalid', async () => {
  const { staffName: _s, ...withoutStaffName } = event(0);
  const { details: _d, ...withoutDetails } = event(0);
  // Genau 64 KB (65536 Byte UTF-8) gehen, ein Byte mehr nicht. "ä" zählt zwei Byte.
  const sized = (bytes: number) => {
    const base = JSON.stringify({ note: '' }).length;
    return { note: 'ä'.repeat(Math.floor((bytes - base) / 2)) + 'x'.repeat((bytes - base) % 2) };
  };
  expect(Buffer.byteLength(JSON.stringify(sized(65536)))).toBe(65536);
  expect(Buffer.byteLength(JSON.stringify(sized(65537)))).toBe(65537);
  const bad: Record<string, unknown>[] = [
    event(0, { seq: 1, event: 'deleted' }),
    { ...withoutStaffName, seq: 2 },
    { ...withoutDetails, seq: 3 },
    event(0, { seq: 4, details: sized(65537) }),
    event(0, { seq: 5, eventSeq: 0 }),
    event(0, { seq: 6, eventSeq: 1.5 }),
    event(0, { seq: 7, orderId: 'tisch-5' }),
    event(0, { seq: 8, businessDayId: null }),
    event(0, { seq: 9, at: '27.11.2026 11:00' }),
    event(0, { seq: 10, details: [] }),
    event(0, { seq: 11, details: null }),
    event(0, { seq: 12, details: 'Tisch 5' }),
    event(0, { seq: 13, staffName: 'An\u0000na' }),
    event(0, { seq: 14, details: { name: 'Tisch\u00005' } }),
    event(0, { seq: 15, details: { 'na\u0000me': 'Tisch 5' } }),
  ];
  const res = await push(bad);
  expect(res.results).toEqual(bad.map((e) => ({ seq: e.seq, status: 'rejected', reason: 'invalid' })));
  expect(await rows(a, 'select count(*)::int as n from order_events')).toEqual([{ n: 0 }]);
  const paths = (await rows(a, `select content from reports where kind = 'push_rejected' order by (content->>'seq')::int`)).map(
    (r) => r.content.paths,
  );
  expect(paths).toEqual([
    ['event'], ['staffName'], ['details'], ['details'], ['eventSeq'], ['eventSeq'], ['orderId'], ['businessDayId'], ['at'],
    ['details'], ['details'], ['details'], ['staffName'], ['details'], ['details'],
  ]);

  const ok = await push([event(0, { seq: 20, details: sized(65536) })]);
  expect(ok.results).toEqual([{ seq: 20, status: 'accepted' }]);
});

test('ein anderer Betrieb sieht die Einträge nicht (RLS)', async () => {
  const other = await newSite();
  expect((await push(FIXTURE.entries)).results.every((r) => r.status === 'accepted')).toBe(true);
  expect(await rows(other.businessId, 'select count(*)::int as n from order_events')).toEqual([{ n: 0 }]);
  expect(await rows(a, 'select count(*)::int as n from order_events')).toEqual([{ n: FIXTURE.entries.length }]);
  expect((await withSystem(f.db, (c) => c.query('select 1 from order_events'))).rowCount).toBe(0);
  // Derselbe Eintrag im anderen Betrieb ist dort neu, nicht duplicate.
  expect((await push([event(0)], other.token)).results).toEqual([{ seq: 101, status: 'accepted' }]);
  // Ein Eintrag mit fremdem Betrieb scheitert an der Sperre.
  await expect(
    withBusiness(f.db, other.businessId, (c) =>
      c.query(
        `insert into order_events (business_id, register_id, order_id, seq, at, business_day_id, staff_id, staff_name, kind, details)
         values ($1, $2, gen_random_uuid(), 1, now(), gen_random_uuid(), 's', 'S', 'opened', '{}')`,
        [a, reg],
      ),
    ),
  ).rejects.toThrow(/row-level security/);
});

test('UPDATE und DELETE auf order_events scheitern', async () => {
  expect((await push([event(0)])).results).toEqual([{ seq: 101, status: 'accepted' }]);
  for (const sql of [`update order_events set staff_name = 'x'`, 'delete from order_events']) {
    // Der Dienst hat dafür kein Recht, der Besitzer scheitert am Trigger.
    await expect(withBusiness(f.db, a, (c) => c.query(sql))).rejects.toThrow(/permission denied/);
  }
  expect(await rows(a, 'select staff_name from order_events')).toEqual([{ staff_name: 'Anna' }]);

  // Der Besitzer umgeht Rechte und Sperre, nicht aber den Trigger (eigene Datenbank, damit nichts anderes stört).
  const own = await createTestDb();
  const owner = new pg.Client({ connectionString: own.ownerUrl });
  await owner.connect();
  try {
    const biz = (await owner.query<{ id: string }>(`insert into businesses (name, change_seq) values ('Beispiel-Imbiss', nextval('change_seq')) returning id`)).rows[0]!.id;
    await owner.query(
      `insert into order_events (business_id, register_id, order_id, seq, at, business_day_id, staff_id, staff_name, kind, details)
       values ($1, gen_random_uuid(), gen_random_uuid(), 1, now(), gen_random_uuid(), 'staff-anna', 'Anna', 'opened', '{}')`,
      [biz],
    );
    await expect(owner.query(`update order_events set staff_name = 'x'`)).rejects.toThrow(/order_events sind unveränderlich/);
    await expect(owner.query('delete from order_events')).rejects.toThrow(/order_events sind unveränderlich/);
    await expect(
      owner.query(
        `insert into order_events (business_id, register_id, order_id, seq, at, business_day_id, staff_id, staff_name, kind, details)
         values ($1, gen_random_uuid(), gen_random_uuid(), 1, now(), gen_random_uuid(), 's', 'S', 'deleted', '{}')`,
        [biz],
      ),
    ).rejects.toThrow(/check constraint/);
    expect((await owner.query('select count(*)::int as n from order_events')).rows).toEqual([{ n: 1 }]);
  } finally {
    await owner.end();
    await own.drop();
  }
});

test('order_event hat einen Handler und ändert nicht den Stand des Abholens (nicht in WRITE_KINDS)', () => {
  expect(Object.hasOwn(handlers, 'order_event')).toBe(true);
  expect(WRITE_KINDS.has('order_event')).toBe(false);
});
