import { randomBytes, randomUUID } from 'node:crypto';
import { readdir, readFile } from 'node:fs/promises';
import pg from 'pg';
import { afterAll, beforeAll, beforeEach, expect, test } from 'vitest';
import { ORDER_EVENT_KINDS } from '../src/device/push_order_event.js';
import { withBusiness } from '../src/db/tenant.js';
import { testApp, type TestApp } from './support/app.js';
import { createBusiness } from './support/businesses.js';
import { createStaff, pairDevice, syncFixture } from './support/device.js';
import { pushEntries, reportKinds } from './support/push.js';
import { createProvider } from './support/admin_data.js';
import { createTestDb, withDatabase } from './support/db.js';
import type { TestUser } from './support/users.js';

// Stufe 4a: das Protokoll nimmt die Art `handed_over` an (Migration 0009). Die Beispieldatei `order_handed_over.json` ist der
// Eintrag, den das Tablet sendet.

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
  details: Record<string, any>;
};

const HAND = syncFixture('order_handed_over') as { deviceId: string; entries: OrderEvent[] };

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

// Jeder Test in einem eigenen Betrieb.
beforeEach(async () => {
  a = (await createBusiness(f.app, provider.cookie)).id;
  await createStaff(f.app, provider.cookie, a, { name: 'Chefin', role: 'chef', pin: '1234' });
  ({ token: t, registerId: reg } = await pairDevice(f.app, provider.cookie, a));
});

const rows = (biz: string, sql: string, params: unknown[] = []) =>
  withBusiness(f.db, biz, async (c) => (await c.query(sql, params)).rows);
const push = (entries: object[], deviceId = HAND.deviceId) => pushEntries(f.app, t, deviceId, entries);
const stored = () =>
  rows(
    a,
    `select order_id, seq, to_char(at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') as at, business_day_id,
            staff_id, staff_name, kind, details
       from order_events order by order_id, seq`,
  );
const asRows = (entries: OrderEvent[]) =>
  entries.map((e) => ({
    order_id: e.orderId,
    seq: e.eventSeq,
    at: e.at,
    business_day_id: e.businessDayId,
    staff_id: e.staffId,
    staff_name: e.staffName,
    kind: e.event,
    details: e.details,
  }));
const handed = HAND.entries[0]!;

test('nimmt einen Eintrag handed_over an und speichert die Einzelheiten', async () => {
  expect(ORDER_EVENT_KINDS.at(-1)).toBe('handed_over');
  expect(handed.event).toBe('handed_over');
  expect(Object.keys(handed.details)).toEqual(['fromId', 'fromName', 'toId', 'toName']);
  const res = await push([handed]);
  expect(res.status).toBe(200);
  expect(res.results).toEqual([{ seq: handed.seq, status: 'accepted' }]);
  expect(await stored()).toEqual(asRows([handed]));
  const [row] = await rows(a, `select register_id, details->>'toName' as to_name, received_at is not null as got from order_events`);
  expect(row).toEqual({ register_id: reg, to_name: 'Ben', got: true });
  expect(await reportKinds(f, a)).toEqual([]);
});

test('derselbe Eintrag noch einmal ist duplicate', async () => {
  expect((await push([handed])).results).toEqual([{ seq: handed.seq, status: 'accepted' }]);
  const reordered = { ...handed, seq: 901, details: { toName: 'Ben', toId: 'staff-ben', fromName: 'Anna', fromId: 'staff-anna' } };
  expect((await push([handed, reordered])).results).toEqual([
    { seq: handed.seq, status: 'duplicate' },
    { seq: 901, status: 'duplicate' },
  ]);
  expect(await rows(a, 'select count(*)::int as n from order_events')).toEqual([{ n: 1 }]);
});

test('eine unbekannte Art wird weiter abgelehnt', async () => {
  const bad = [
    { ...handed, seq: 1, event: 'hand_over' },
    { ...handed, seq: 2, event: 'Handed_Over' },
    { ...handed, seq: 3, event: '' },
  ];
  expect((await push(bad)).results).toEqual(bad.map((e) => ({ seq: e.seq, status: 'rejected', reason: 'invalid' })));
  expect(await rows(a, 'select count(*)::int as n from order_events')).toEqual([{ n: 0 }]);
});

// 0009 auf einer Datenbank mit Stand 0008.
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

test('0009 lässt vorhandene Zeilen stehen und läuft auf einer Datenbank mit Einträgen aller alten Arten', async () => {
  const own = await createTestDb({ migrated: false });
  const database = `kassa_test_mig_${randomBytes(6).toString('hex')}`;
  const admin = new pg.Client({ connectionString: own.ownerUrl });
  await admin.connect();
  await admin.query(`create database ${database}`);
  const c = new pg.Client({ connectionString: withDatabase(own.ownerUrl, database) });
  await c.connect();
  try {
    await migrateTo(c, '0008_item_allergens.sql');
    const biz = (await c.query<{ id: string }>(`insert into businesses (name, change_seq) values ('Beispiel-Gasthaus', nextval('change_seq')) returning id`)).rows[0]!.id;
    const order = randomUUID();
    const register = randomUUID();
    const day = randomUUID();
    const kinds = ['opened', 'round', 'line_cancelled', 'interim_printed', 'moved', 'paid', 'payment_voided', 'reopened', 'closed', 'course_called'];
    for (const [i, kind] of kinds.entries()) {
      await c.query(
        `insert into order_events (business_id, register_id, order_id, seq, at, business_day_id, staff_id, staff_name, kind, details)
         values ($1, $2, $3, $4, '2026-11-27T11:00:00Z', $5, 'staff-anna', 'Anna', $6, $7::jsonb)`,
        [biz, register, order, i + 1, day, kind, JSON.stringify({ n: i })],
      );
    }
    const before = (await c.query('select * from order_events order by seq')).rows;
    expect(before).toHaveLength(10);
    const insertKind = (kind: string, seq: number, orderId = order) =>
      c.query(
        `insert into order_events (business_id, register_id, order_id, seq, at, business_day_id, staff_id, staff_name, kind, details)
         values ($1, $2, $3, $4, now(), $5, 'staff-anna', 'Anna', $6, '{}')`,
        [biz, register, orderId, seq, day, kind],
      );
    await expect(insertKind('handed_over', 11)).rejects.toThrow(/check constraint/);

    expect(await migrateTo(c, '0009_order_handed_over.sql')).toEqual(['0009_order_handed_over.sql']);

    expect((await c.query('select * from order_events order by seq')).rows).toEqual(before);
    await insertKind('handed_over', 11);
    await expect(insertKind('hand_over', 12)).rejects.toThrow(/check constraint/);
    for (const [i, kind] of kinds.entries()) await insertKind(kind, i + 1, randomUUID());

    const checks = await c.query(
      `select conname, pg_get_constraintdef(oid) as def from pg_constraint where conrelid = 'order_events'::regclass and contype = 'c'`,
    );
    expect(checks.rows).toHaveLength(1);
    expect(checks.rows[0]!.def).toContain('handed_over');
    const rls = await c.query(`select relrowsecurity, relforcerowsecurity from pg_class where relname = 'order_events'`);
    expect(rls.rows).toEqual([{ relrowsecurity: true, relforcerowsecurity: true }]);
    const triggers = await c.query(
      `select string_agg(event_manipulation, ',' order by event_manipulation) as events from information_schema.triggers
        where action_statement = 'EXECUTE FUNCTION reject_change()' and event_object_table = 'order_events'`,
    );
    expect(triggers.rows).toEqual([{ events: 'DELETE,UPDATE' }]);
    const grants = await c.query(
      `select has_table_privilege('kassa_app', 'order_events', 'select') as sel, has_table_privilege('kassa_app', 'order_events', 'insert') as ins,
              has_table_privilege('kassa_app', 'order_events', 'update') as upd, has_table_privilege('kassa_app', 'order_events', 'delete') as del`,
    );
    expect(grants.rows).toEqual([{ sel: true, ins: true, upd: false, del: false }]);
    await expect(c.query(`update order_events set staff_name = 'x'`)).rejects.toThrow(/unveränderlich/);

    expect(await migrateTo(c, '0009_order_handed_over.sql')).toEqual([]);
    expect((await c.query(`select count(*)::int as n from schema_migrations where name = '0009_order_handed_over.sql'`)).rows).toEqual([{ n: 1 }]);
  } finally {
    await c.end();
    await admin.query(`drop database if exists ${database} with (force)`);
    await admin.end();
    await own.drop();
  }
});
