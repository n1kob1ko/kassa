import { afterAll, beforeAll, expect, test } from 'vitest';
import { withBusiness } from '../src/db/tenant.js';
import { testApp, type TestApp } from './support/app.js';
import { createBusiness } from './support/businesses.js';
import { createPairingCode, createStaff, pairDevice, syncFixture } from './support/device.js';
import { pushEntries, reportKinds } from './support/push.js';
import { createProvider } from './support/admin_data.js';
import { authed, type TestUser } from './support/users.js';

// Stufe 2, Task 20 (Spec 7 "Zusammenspiel"): der ganze Weg einer Bestellung vom Tablet in die Verwaltung. Die Dateien
// push_request_v4.json und order_events.json sind dieselben, die das Tablet in Task 18 erzeugt
// (app/test/sync/push_wire_orders_test.dart, order_event_sync_test.dart) und der Server in Task 17 annimmt. Hier gehen
// sie zusammen als eine Sendung ein, wie das Tablet sie schickt (Bons und Protokoll nach seq), danach ein zweites Mal.
// Dann sendet ein Tablet mit 1.12.0 push_request_v3.json: angenommen wie auf einem Server ohne Bestellungen.

type Entry = { seq: number; kind: string; receipt?: Record<string, any>; orderId?: string; eventSeq?: number; event?: string };

const V4 = syncFixture('push_request_v4') as { deviceId: string; entries: Entry[] };
const EVENTS = syncFixture('order_events') as { deviceId: string; entries: Entry[] };
const V3 = syncFixture('push_request_v3') as { deviceId: string; entries: Entry[] };

/** Eine Sendung des Tablets mit 1.13.0: Bons v: 4 und Protokoll, nach seq. */
const SENDUNG = [...V4.entries, ...EVENTS.entries].sort((x, y) => x.seq - y.seq);

let f: TestApp;
let provider: TestUser;
beforeAll(async () => {
  f = await testApp();
  provider = await createProvider(f.app, f.db);
});
afterAll(async () => {
  await f.close();
});

async function newBusiness(app: TestApp, user: TestUser): Promise<string> {
  const id = (await createBusiness(app.app, user.cookie)).id;
  await createStaff(app.app, user.cookie, id, { name: 'Chefin', role: 'chef', pin: '1234' });
  return id;
}

/** Koppelt wie das Tablet mit [appVersion]. */
async function pairAs(app: TestApp, user: TestUser, businessId: string, appVersion: string): Promise<string> {
  const code = await createPairingCode(app.app, user.cookie, businessId);
  const res = await app.app.inject({
    method: 'POST',
    url: '/api/device/pair',
    payload: { code, previousBusinessId: null, appVersion, deviceModel: 'Redmi Pad Pro' },
  });
  expect(res.statusCode).toBe(200);
  return res.json().token;
}

const rows = (app: TestApp, biz: string, sql: string) => withBusiness(app.db, biz, async (c) => (await c.query(sql)).rows);

/** Alles, was der Server zu Bons und Protokoll des Betriebs hält. */
async function stored(app: TestApp, biz: string) {
  return {
    receipts: await rows(app, biz, 'select id, number, kind, order_id, order_name, total_cents, public_token, payload from receipts order by number'),
    lines: await rows(app, biz, 'select receipt_id, position, item_id, quantity from receipt_lines order by receipt_id, position'),
    links: await rows(app, biz, 'select l.token, l.receipt_id from receipt_links l join receipts r on r.id = l.receipt_id order by l.token'),
    events: await rows(app, biz, 'select order_id, seq, at, business_day_id, staff_id, staff_name, kind, details, received_at from order_events order by order_id, seq'),
    reports: await rows(app, biz, 'select kind, content from reports order by kind'),
  };
}

/** Die Liste der Bons in der Verwaltung, neueste zuerst. */
async function adminList(app: TestApp, user: TestUser, biz: string): Promise<Record<string, any>[]> {
  const res = await app.app.inject({ method: 'GET', url: `/api/admin/businesses/${biz}/receipts`, headers: authed(user.cookie) });
  expect(res.statusCode).toBe(200);
  return res.json().receipts;
}

async function adminDetail(app: TestApp, user: TestUser, biz: string, id: string): Promise<Record<string, any>> {
  const res = await app.app.inject({ method: 'GET', url: `/api/admin/businesses/${biz}/receipts/${id}`, headers: authed(user.cookie) });
  expect(res.statusCode).toBe(200);
  return res.json();
}

test('Tablet mit 1.13.0: Bons v: 4 und Protokoll in einer Sendung, Bon mit Name in der Verwaltung, Protokoll abgelegt; zweimal senden ändert nichts; danach ein Tablet mit 1.12.0: push_request_v3.json angenommen wie vorher', async () => {
  // Beide Dateien kommen vom selben Tablet.
  expect(EVENTS.deviceId).toBe(V4.deviceId);
  expect(new Set(SENDUNG.map((e) => e.seq)).size).toBe(SENDUNG.length);

  const a = await newBusiness(f, provider);
  const token = await pairAs(f, provider, a, '1.13.0');
  const first = await pushEntries(f.app, token, V4.deviceId, SENDUNG);
  expect(first.status).toBe(200);
  expect(first.results).toEqual(SENDUNG.map((e) => ({ seq: e.seq, status: 'accepted' })));
  expect(await reportKinds(f, a)).toEqual([]);

  // In der Verwaltung: jeder Bon mit dem Namen seiner Bestellung, der Storno-Bon auch; der stornierte Bon gilt als storniert.
  const bons = V4.entries.map((e) => e.receipt!);
  const list = await adminList(f, provider, a);
  expect(list.map((r) => [r.number, r.kind, r.voided, r.orderId, r.orderName]).sort((x, y) => x[0] - y[0])).toEqual(
    bons.map((r) => [r.number, r.kind, bons.some((v) => v.voidsReceiptId === r.id), r.orderId, r.orderName]),
  );
  for (const r of bons) {
    const detail = await adminDetail(f, provider, a, r.id);
    expect([detail.number, detail.orderId, detail.orderName], r.id).toEqual([r.number, r.orderId, r.orderName]);
  }

  // Das Protokoll liegt ab, Eintrag für Eintrag wie gesendet.
  const before = await stored(f, a);
  expect(before.events.map((e) => [e.order_id, e.seq, e.kind, e.staff_name, e.details])).toEqual(
    EVENTS.entries.map((e: Record<string, any>) => [e.orderId, e.eventSeq, e.event, e.staffName, e.details]),
  );
  // Die Bons im Protokoll ("paid", "payment_voided") sind die Bons der Sendung.
  const receiptIds = new Set(before.receipts.map((r) => r.id));
  for (const e of before.events.filter((x) => x.kind === 'paid' || x.kind === 'payment_voided')) {
    expect(receiptIds.has(e.details.receiptId), e.details.receiptId).toBe(true);
  }

  // Dieselbe Sendung noch einmal (das Tablet hat die Antwort nicht bekommen): alles duplicate, nichts ändert sich.
  const again = await pushEntries(f.app, token, V4.deviceId, SENDUNG);
  expect(again.results).toEqual(SENDUNG.map((e) => ({ seq: e.seq, status: 'duplicate' })));
  expect(await stored(f, a)).toEqual(before);
  expect(await reportKinds(f, a)).toEqual([]);

  // Ein Tablet mit 1.12.0 in einem anderen Betrieb sendet push_request_v3.json.
  const b = await newBusiness(f, provider);
  const old = await pairAs(f, provider, b, '1.12.0');
  const v3 = await pushEntries(f.app, old, V3.deviceId, V3.entries);

  // Wie vorher: derselbe Server, aber ohne jede Sendung mit Bestellung (eigene Datenbank).
  const plain = await testApp();
  try {
    const plainProvider = await createProvider(plain.app, plain.db);
    const p = await newBusiness(plain, plainProvider);
    const plainToken = await pairAs(plain, plainProvider, p, '1.12.0');
    const expected = await pushEntries(plain.app, plainToken, V3.deviceId, V3.entries);
    expect(expected.results).toEqual(V3.entries.map((e) => ({ seq: e.seq, status: 'accepted' })));
    expect(v3.status).toBe(expected.status);
    expect(v3.results).toEqual(expected.results);
    const { receipts, lines, links, reports } = await stored(f, b);
    const want = await stored(plain, p);
    expect({ receipts, lines, links, reports }).toEqual({ receipts: want.receipts, lines: want.lines, links: want.links, reports: want.reports });
    expect(receipts.map((r) => [r.order_id, r.order_name])).toEqual(V3.entries.map(() => [null, null]));
    const oldList = await adminList(f, provider, b);
    expect(oldList).toEqual(await adminList(plain, plainProvider, p));
    expect(oldList.map((r) => r.orderName)).toEqual(V3.entries.map(() => null));
  } finally {
    await plain.close();
  }

  // Die Bestellungen im ersten Betrieb bleiben, wie sie waren.
  expect(await stored(f, a)).toEqual(before);
  expect(await reportKinds(f, b)).toEqual([]);
});
