import { randomBytes } from 'node:crypto';
import { afterAll, beforeAll, beforeEach, describe, expect, test } from 'vitest';
import { withBusiness } from '../src/db/tenant.js';
import { testApp, type TestApp } from './support/app.js';
import { createBusiness } from './support/businesses.js';
import { createStaff, pairDevice, syncFixture } from './support/device.js';
import { pushEntries, receiptV3, reportKinds } from './support/push.js';
import { createProvider } from './support/admin_data.js';
import { authed, type TestUser } from './support/users.js';

// Stufe 2: ein Bon aus einer offenen Bestellung kommt als v: 4 (v: 3 und dazu orderId und orderName).

type Entry = { seq: number; kind: string; receipt: Record<string, any> };

let f: TestApp;
let provider: TestUser;
let a: string;
let t: string;
const deviceId = '0b8f6a52-3c1d-4e7a-9f21-5d6c8a1e4b90';

beforeAll(async () => {
  f = await testApp();
  provider = await createProvider(f.app, f.db);
});
afterAll(async () => {
  await f.close();
});

// Jeder Test in einem eigenen Betrieb: so zählen nur seine Bons und Berichte.
beforeEach(async () => {
  a = (await createBusiness(f.app, provider.cookie)).id;
  await createStaff(f.app, provider.cookie, a, { name: 'Chefin', role: 'chef', pin: '1234' });
  ({ token: t } = await pairDevice(f.app, provider.cookie, a));
});

const rows = (sql: string, params: unknown[] = []) => withBusiness(f.db, a, async (c) => (await c.query(sql, params)).rows);
const push = (entries: object[]) => pushEntries(f.app, t, deviceId, entries);
/** Der Schlüssel der Seite gilt über alle Betriebe: jeder Test bekommt eigene. */
const newToken = () => randomBytes(16).toString('base64url');

const V4 = syncFixture('push_request_v4') as { deviceId: string; entries: Entry[] };
const ORDER_ID = '5a7d3e10-8c2b-4f61-9d4e-2b6f0c8a1e05';

/** Der Bon mit `seq` [seq] aus push_request_v4.json (wie in v3: 1 Gutschein-Verkauf, 2 Gutschein und bar, 3 Storno von 2, …). */
const v4 = (seq: number, overrides: Record<string, unknown> = {}): Record<string, any> => ({
  ...V4.entries.find((e) => e.seq === seq)!.receipt,
  publicToken: newToken(),
  ...overrides,
});
const receipt = (seq: number, value: object) => ({ seq, kind: 'receipt', receipt: value });
const orderColumns = (id: string) => rows('select order_id, order_name from receipts where id = $1', [id]);

describe('Bon v: 4', () => {
  test('push_request_v4.json ist push_request_v3.json mit v: 4, orderId und orderName "Tisch 5"', () => {
    const v3 = syncFixture('push_request_v3') as { deviceId: string; entries: Entry[] };
    expect(V4.deviceId).toBe(v3.deviceId);
    expect(V4.entries).toEqual(
      v3.entries.map((e) => ({ ...e, receipt: { ...e.receipt, v: 4, orderId: ORDER_ID, orderName: 'Tisch 5' } })),
    );
  });

  test('nimmt einen Bon v: 4 an und speichert order_id und order_name', async () => {
    const r = v4(2);
    const res = await push([receipt(1, r)]);
    expect(res.results).toEqual([{ seq: 1, status: 'accepted' }]);
    expect(await orderColumns(r.id)).toEqual([{ order_id: ORDER_ID, order_name: 'Tisch 5' }]);
    // Geprüft und gespeichert wie v: 3: Spalten der Zahlung, Bewegung des Gutscheins, Schlüssel der Seite, das Original.
    const [cols] = await rows('select payment_kind, voucher_cents, cash_cents, public_token, payload from receipts where id = $1', [r.id]);
    expect(cols).toMatchObject({ payment_kind: 'mixed', voucher_cents: 500, cash_cents: 490, public_token: r.publicToken });
    expect(cols.payload).toEqual(r);
    expect(await rows('select kind, amount_cents from voucher_movements where receipt_id = $1', [r.id])).toEqual([
      { kind: 'redeem', amount_cents: -500 },
    ]);
    expect(await rows('select count(*)::int as n from receipt_lines where receipt_id = $1', [r.id])).toEqual([{ n: 1 }]);
    expect(await reportKinds(f, a)).toEqual([]);
  });

  test('derselbe Bon v: 4 noch einmal: duplicate; mit anderem orderName: conflict', async () => {
    const r = v4(1);
    expect((await push([receipt(1, r)])).results).toEqual([{ seq: 1, status: 'accepted' }]);
    const again = await push([
      receipt(2, r),
      receipt(3, { ...r, orderName: 'Tisch 6' }),
      receipt(4, { ...r, orderId: '5a7d3e10-8c2b-4f61-9d4e-2b6f0c8a1e06' }),
    ]);
    expect(again.results).toEqual([
      { seq: 2, status: 'duplicate' },
      { seq: 3, status: 'rejected', reason: 'conflict' },
      { seq: 4, status: 'rejected', reason: 'conflict' },
    ]);
    // Der Server behält seine Fassung; nichts doppelt.
    expect(await orderColumns(r.id)).toEqual([{ order_id: ORDER_ID, order_name: 'Tisch 5' }]);
    expect(await rows('select count(*)::int as n from voucher_movements')).toEqual([{ n: 1 }]);
    expect(await rows('select count(*)::int as n from vouchers')).toEqual([{ n: 1 }]);
    expect(await reportKinds(f, a)).toEqual(['receipt_conflict', 'receipt_conflict']);
  });

  test('derselbe Bon erst als v: 3, dann als v: 4 (mit Bestellung): conflict; umgekehrt auch', async () => {
    const plain = receiptV3(4, { publicToken: newToken() });
    const ordered = v4(1);
    expect((await push([receipt(1, plain), receipt(2, ordered)])).results.map((x) => x.status)).toEqual(['accepted', 'accepted']);
    const res = await push([
      receipt(3, { ...plain, v: 4, orderId: ORDER_ID, orderName: 'Tisch 5' }),
      receipt(4, (({ orderId: _o, orderName: _n, ...rest }) => ({ ...rest, v: 3 }))(ordered)),
    ]);
    expect(res.results).toEqual([
      { seq: 3, status: 'rejected', reason: 'conflict' },
      { seq: 4, status: 'rejected', reason: 'conflict' },
    ]);
    expect(await orderColumns(plain.id)).toEqual([{ order_id: null, order_name: null }]);
  });

  test('v: 4 ohne orderId oder mit orderName über 40 Zeichen: rejected invalid mit Pfad', async () => {
    const { orderId: _o, ...withoutOrderId } = v4(1);
    const { orderName: _n, ...withoutOrderName } = v4(1);
    const res = await push([
      receipt(1, withoutOrderId),
      receipt(2, v4(1, { orderName: 'T'.repeat(41) })),
      receipt(3, v4(1, { orderName: '' })),
      receipt(4, v4(1, { orderId: 'tisch-5' })),
      receipt(5, withoutOrderName),
      receipt(6, v4(1, { orderId: null })),
    ]);
    expect(res.results.map((x) => `${x.status}/${x.reason}`)).toEqual(Array(6).fill('rejected/invalid'));
    expect(await rows('select count(*)::int as n from receipts')).toEqual([{ n: 0 }]);
    const paths = (await rows(`select content from reports where kind = 'push_rejected' order by (content->>'seq')::int`)).map(
      (r) => r.content.paths,
    );
    expect(paths).toEqual([
      ['receipt.orderId'],
      ['receipt.orderName'],
      ['receipt.orderName'],
      ['receipt.orderId'],
      ['receipt.orderName'],
      ['receipt.orderId'],
    ]);
    // Genau 40 Zeichen gehen.
    const forty = v4(1, { orderName: 'T'.repeat(40) });
    expect((await push([receipt(7, forty)])).results).toEqual([{ seq: 7, status: 'accepted' }]);
    expect(await orderColumns(forty.id)).toEqual([{ order_id: ORDER_ID, order_name: 'T'.repeat(40) }]);
  });

  test('v: 4 bricht eine feste Regel wie v: 3: invalid', async () => {
    const r = v4(2);
    const res = await push([receipt(1, { ...r, payments: [...r.payments].reverse().map((p, i) => ({ ...p, position: i })) })]);
    expect(res.results).toEqual([{ seq: 1, status: 'rejected', reason: 'invalid' }]);
  });

  test('ein Bon v: 3 aus push_request_v3.json wird angenommen wie vorher und hat beide Spalten leer', async () => {
    const request = syncFixture('push_request_v3') as { entries: Entry[] };
    const res = await push(request.entries.map((e) => ({ ...e, receipt: { ...e.receipt, publicToken: newToken() } })));
    expect(res.results).toEqual(request.entries.map((e) => ({ seq: e.seq, status: 'accepted' })));
    expect(await rows('select distinct order_id, order_name from receipts')).toEqual([{ order_id: null, order_name: null }]);
    expect(await rows('select count(*)::int as n from receipts')).toEqual([{ n: 5 }]);
    expect(await reportKinds(f, a)).toEqual([]);
  });

  test('push_request_v4.json wird ganz angenommen, ohne Bericht', async () => {
    // Die Schlüssel der Seiten aus der Datei kommen in dieser Testdatei nur hier vor.
    expect((await push(V4.entries)).results).toEqual(V4.entries.map((e) => ({ seq: e.seq, status: 'accepted' })));
    expect(await reportKinds(f, a)).toEqual([]);
    expect(await rows('select distinct order_id, order_name from receipts')).toEqual([{ order_id: ORDER_ID, order_name: 'Tisch 5' }]);
    const balance = await rows('select sum(amount_cents)::int as cents from voucher_movements where voucher_id = $1', [
      '3b000000-0000-4000-8000-0000000000a1',
    ]);
    expect(balance).toEqual([{ cents: 0 }]);
  });

  test('Storno-Bon v: 4 zu einem Bon v: 4: angenommen, der Bon gilt als storniert', async () => {
    const sale = v4(2);
    const storno = v4(3);
    expect(storno.voidsReceiptId).toBe(sale.id);
    const res = await push([receipt(1, sale), receipt(2, storno)]);
    expect(res.results.map((x) => x.status)).toEqual(['accepted', 'accepted']);
    expect(await orderColumns(storno.id)).toEqual([{ order_id: ORDER_ID, order_name: 'Tisch 5' }]);
    const list = await f.app.inject({ method: 'GET', url: `/api/admin/businesses/${a}/receipts`, headers: authed(provider.cookie) });
    const heads = (list.json().receipts as Record<string, unknown>[]).map((r) => [r.id, r.kind, r.voided, r.orderName]);
    expect(heads).toEqual([
      [storno.id, 'voided', false, 'Tisch 5'],
      [sale.id, 'sale', true, 'Tisch 5'],
    ]);
    expect(await reportKinds(f, a)).toEqual([]);
  });
});
