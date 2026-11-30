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

// Stufe 3a: das Protokoll nimmt die Art `course_called` an (Migration 0007), Runden tragen Station und Gang je Zeile.
// Die Beispieldatei `order_events_courses.json` entsteht aus dem, was das Tablet sendet
// (`app/test/sync/order_event_course_sync_test.dart`); `order_events.json` ist der Stand von 1.13.0.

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

const COURSES = syncFixture('order_events_courses') as { deviceId: string; entries: OrderEvent[] };
const OLD = syncFixture('order_events') as { deviceId: string; entries: OrderEvent[] };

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
const push = (entries: object[], deviceId = COURSES.deviceId) => pushEntries(f.app, t, deviceId, entries);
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
const called = COURSES.entries.find((e) => e.event === 'course_called')!;

test('order_events_courses.json: Tisch 5 mit Gängen, eine Bestellung, laufende Nummern ab 1, Art course_called dabei', () => {
  const entries = COURSES.entries;
  expect(entries.map((e) => e.eventSeq)).toEqual(entries.map((_, i) => i + 1));
  expect(new Set(entries.map((e) => e.orderId)).size).toBe(1);
  expect(entries.map((e) => e.event)).toEqual(['opened', 'round', 'course_called', 'round']);
  expect(Object.keys(called)).toEqual(['seq', 'kind', 'orderId', 'eventSeq', 'at', 'businessDayId', 'staffId', 'staffName', 'event', 'details']);
  expect(ORDER_EVENT_KINDS).toContain('course_called');
});

test('course_called kommt an und steht mit Gang und Mengen in order_events', async () => {
  const res = await push([called]);
  expect(res.status).toBe(200);
  expect(res.results).toEqual([{ seq: called.seq, status: 'accepted' }]);
  expect(await stored()).toEqual(asRows([called]));
  const [row] = await rows(a, `select register_id, details->>'course' as course, jsonb_array_length(details->'lines') as n, details->'lines'->0 as line, received_at is not null as got from order_events`);
  expect(row).toEqual({ register_id: reg, course: '2', n: 1, line: called.details.lines[0], got: true });
  expect(called.details.lines[0]).toEqual({ lineId: expect.any(String), quantity: 1 });
  expect(await reportKinds(f, a)).toEqual([]);
});

test('derselbe Eintrag zweimal gesendet: einmal gespeichert, beide Antworten gut', async () => {
  const again = { ...called, seq: 900 };
  expect((await push([called])).results).toEqual([{ seq: called.seq, status: 'accepted' }]);
  // Zweimal in einer Sendung und noch einmal später, auch mit anderer Reihenfolge der Schlüssel in details.
  const reordered = { ...called, seq: 901, details: { lines: called.details.lines, course: called.details.course } };
  const res = await push([called, again, reordered]);
  expect(res.results).toEqual([
    { seq: called.seq, status: 'duplicate' },
    { seq: 900, status: 'duplicate' },
    { seq: 901, status: 'duplicate' },
  ]);
  expect(await rows(a, 'select count(*)::int as n from order_events')).toEqual([{ n: 1 }]);
  // Andere Mengen unter demselben Schlüssel sind ein Widerspruch, der erste bleibt.
  const other = { ...called, seq: 902, details: { course: 2, lines: [{ lineId: called.details.lines[0].lineId, quantity: 2 }] } };
  expect((await push([other])).results).toEqual([{ seq: 902, status: 'rejected', reason: 'conflict' }]);
  expect(await stored()).toEqual(asRows([called]));
  expect(await reportKinds(f, a)).toEqual(['order_event_conflict']);
});

test('round mit station und course je Zeile kommt unverändert an (Einzelheiten Byte für Byte)', async () => {
  const rounds = COURSES.entries.filter((e) => e.event === 'round');
  expect(rounds).toHaveLength(2);
  // Die Datei zeigt, was gemeint ist: Bar, 2. Gang und der abgerufene Gang einmal, jede Angabe nur bei Abweichung.
  expect(rounds[0]!.details.lines.map((l: any) => [l.station ?? null, l.course ?? null])).toEqual([['bar', null], [null, 2]]);
  expect(rounds[1]!.details.courseCalled).toBe(2);
  const res = await push(COURSES.entries);
  expect(res.results).toEqual(COURSES.entries.map((e) => ({ seq: e.seq, status: 'accepted' })));
  const got = await stored();
  expect(got).toEqual(asRows(COURSES.entries));
  // jsonb ordnet die Schlüssel neu; verglichen wird darum der Wert, und zwar der ganze, auch jeder Schlüssel einer Zeile.
  const lines = await rows(a, `select details->'lines' as lines from order_events where kind = 'round' order by seq`);
  expect(lines.map((r) => r.lines)).toEqual(rounds.map((r) => r.details.lines));
  expect(got.filter((r) => r.kind === 'round').map((r) => JSON.stringify(Object.keys(r.details).sort()))).toEqual(
    rounds.map((r) => JSON.stringify(Object.keys(r.details).sort())),
  );
  expect(await reportKinds(f, a)).toEqual([]);
});

test('eine unbekannte Art wird weiter abgelehnt', async () => {
  const bad = [
    { ...called, seq: 1, event: 'course_fired' },
    { ...called, seq: 2, event: 'Course_Called' },
    { ...called, seq: 3, event: '' },
  ];
  const res = await push(bad);
  expect(res.results).toEqual(bad.map((e) => ({ seq: e.seq, status: 'rejected', reason: 'invalid' })));
  expect(await rows(a, 'select count(*)::int as n from order_events')).toEqual([{ n: 0 }]);
  // Auch in der Datenbank selbst gilt die Prüfung der Art (eigene Datenbank wie in push_order_event.test.ts nicht nötig:
  // der Besitzer-Weg wird unten in 0007 geprüft).
});

test('Sendung eines Tablets mit 1.13.0 (shared/fixtures/sync/order_events.json) geht wie vorher', async () => {
  const res = await push(OLD.entries, OLD.deviceId);
  expect(res.status).toBe(200);
  expect(res.results).toEqual(OLD.entries.map((e) => ({ seq: e.seq, status: 'accepted' })));
  expect(await stored()).toEqual(asRows(OLD.entries));
  // Noch einmal: alles duplicate.
  expect((await push(OLD.entries, OLD.deviceId)).results).toEqual(OLD.entries.map((e) => ({ seq: e.seq, status: 'duplicate' })));
  expect(await rows(a, 'select count(*)::int as n from order_events')).toEqual([{ n: OLD.entries.length }]);
  expect(await reportKinds(f, a)).toEqual([]);
});

// 0007 auf einer Datenbank mit Stand 0006.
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

test('0007 auf Stand 0006 mit Einträgen: nichts geht verloren, läuft nur einmal', async () => {
  const own = await createTestDb({ migrated: false });
  const database = `kassa_test_mig_${randomBytes(6).toString('hex')}`;
  const admin = new pg.Client({ connectionString: own.ownerUrl });
  await admin.connect();
  await admin.query(`create database ${database}`);
  const c = new pg.Client({ connectionString: withDatabase(own.ownerUrl, database) });
  await c.connect();
  try {
    await migrateTo(c, '0006_orders.sql');
    const biz = (await c.query<{ id: string }>(`insert into businesses (name, change_seq) values ('Beispiel-Gasthaus', nextval('change_seq')) returning id`)).rows[0]!.id;
    // Einträge aus 1.13.0: jede der neun Arten.
    const order = randomUUID();
    const register = randomUUID();
    const day = randomUUID();
    const kinds = ['opened', 'round', 'line_cancelled', 'interim_printed', 'moved', 'paid', 'payment_voided', 'reopened', 'closed'];
    for (const [i, kind] of kinds.entries()) {
      await c.query(
        `insert into order_events (business_id, register_id, order_id, seq, at, business_day_id, staff_id, staff_name, kind, details)
         values ($1, $2, $3, $4, '2026-11-27T11:00:00Z', $5, 'staff-anna', 'Anna', $6, $7::jsonb)`,
        [biz, register, order, i + 1, day, kind, JSON.stringify({ n: i })],
      );
    }
    const before = (await c.query('select * from order_events order by seq')).rows;
    expect(before).toHaveLength(9);
    // Auf Stand 0006 gibt es die Art noch nicht.
    const insertCalled = (seq: number) =>
      c.query(
        `insert into order_events (business_id, register_id, order_id, seq, at, business_day_id, staff_id, staff_name, kind, details)
         values ($1, $2, $3, $4, now(), $5, 'staff-anna', 'Anna', 'course_called', '{"course": 2, "lines": []}')`,
        [biz, register, order, seq, day],
      );
    await expect(insertCalled(10)).rejects.toThrow(/check constraint/);

    expect(await migrateTo(c, '0007_course_called.sql')).toEqual(['0007_course_called.sql']);

    // Keine Zeile geändert (auch received_at gleich), keine verloren.
    expect((await c.query('select * from order_events order by seq')).rows).toEqual(before);
    // Die neue Art geht, jede alte geht weiter, eine unbekannte nicht.
    await insertCalled(10);
    await expect(
      c.query(
        `insert into order_events (business_id, register_id, order_id, seq, at, business_day_id, staff_id, staff_name, kind, details)
         values ($1, $2, $3, 11, now(), $4, 's', 'S', 'course_fired', '{}')`,
        [biz, register, order, day],
      ),
    ).rejects.toThrow(/check constraint/);
    for (const [i, kind] of kinds.entries()) {
      await c.query(
        `insert into order_events (business_id, register_id, order_id, seq, at, business_day_id, staff_id, staff_name, kind, details)
         values ($1, $2, $3, $4, now(), $5, 's', 'S', $6, '{}')`,
        [biz, register, randomUUID(), i + 1, day, kind],
      );
    }
    // Nur die Prüfung der Art ist ersetzt: genau eine Prüfung der Art, sonst unverändert (Schutz, Rechte, Schlüssel).
    const checks = await c.query(
      `select conname, pg_get_constraintdef(oid) as def from pg_constraint where conrelid = 'order_events'::regclass and contype = 'c'`,
    );
    expect(checks.rows).toHaveLength(1);
    expect(checks.rows[0]!.def).toContain('course_called');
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

    // Ein zweiter Lauf wendet 0007 nicht noch einmal an.
    expect(await migrateTo(c, '0007_course_called.sql')).toEqual([]);
    expect((await c.query(`select count(*)::int as n from schema_migrations where name = '0007_course_called.sql'`)).rows).toEqual([{ n: 1 }]);
  } finally {
    await c.end();
    await admin.query(`drop database if exists ${database} with (force)`);
    await admin.end();
    await own.drop();
  }
});
