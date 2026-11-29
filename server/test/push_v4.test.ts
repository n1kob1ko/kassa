import { afterEach, beforeEach, describe, expect, test } from 'vitest';
import { withBusiness } from '../src/db/tenant.js';
import { testApp, type TestApp } from './support/app.js';
import { createBusiness } from './support/businesses.js';
import { createStaff, pairDevice, syncFixture } from './support/device.js';
import { pushEntries, receiptV3, reportKinds } from './support/push.js';
import { createProvider } from './support/admin_data.js';
import { authed, type TestUser } from './support/users.js';

// Stufe 2: ein Bon aus einer offenen Bestellung kommt als v: 4 (v: 3 und dazu orderId und orderName). Die Datei
// push_request_v4.json geht in jedem Test so ein, wie sie ist: die Schlüssel der Seite gelten über alle Betriebe, darum
// bekommt jeder Test eine eigene Datenbank.

type Entry = { seq: number; kind: string; receipt: Record<string, any> };
type OrderEvent = { orderId: string; event: string; details: Record<string, any> };

let f: TestApp;
let provider: TestUser;
let a: string;
let t: string;

beforeEach(async () => {
  f = await testApp();
  provider = await createProvider(f.app, f.db);
  a = (await createBusiness(f.app, provider.cookie)).id;
  await createStaff(f.app, provider.cookie, a, { name: 'Chefin', role: 'chef', pin: '1234' });
  ({ token: t } = await pairDevice(f.app, provider.cookie, a));
});
afterEach(async () => {
  await f.close();
});

const V4 = syncFixture('push_request_v4') as { deviceId: string; entries: Entry[] };
const V3 = syncFixture('push_request_v3') as { deviceId: string; entries: Entry[] };
const EVENTS = (syncFixture('order_events') as { entries: OrderEvent[] }).entries;

/** Die Bestellung "Tisch 5" aus order_events.json und die Bestellung "Theke 1", die nur einen Bon hat. */
const TISCH_5 = '6b2e9f40-1d3c-4a57-8e60-3c7a1f9b2d07';
const THEKE_1 = '8e4f2a61-5b7c-4d93-a0e2-6c1b9d3f7a18';

const rows = (sql: string, params: unknown[] = []) => withBusiness(f.db, a, async (c) => (await c.query(sql, params)).rows);
const push = (entries: object[]) => pushEntries(f.app, t, V4.deviceId, entries);
/** Der Bon mit `seq` [seq] aus push_request_v4.json: 1 Tisch 5 bar, 2 Tisch 5 Karte, 3 Theke 1 bar, 4 Storno von 1. */
const v4 = (seq: number, overrides: Record<string, unknown> = {}): Record<string, any> => ({
  ...V4.entries.find((e) => e.seq === seq)!.receipt,
  ...overrides,
});
const receipt = (seq: number, value: object) => ({ seq, kind: 'receipt', receipt: value });
const orderColumns = (id: string) => rows('select order_id, order_name from receipts where id = $1', [id]);

describe('Bon v: 4', () => {
  test('push_request_v4.json: nur Bons, die aus einer Bestellung entstehen, mit eigenen Kennungen, passend zu order_events.json', () => {
    expect(V4.deviceId).toBe(V3.deviceId);
    const bons = V4.entries.map((e) => e.receipt);
    expect(bons.map((r) => [r.v, r.number, r.kind, r.orderName])).toEqual([
      [4, 21, 'sale', 'Tisch 5'],
      [4, 22, 'sale', 'Tisch 5'],
      [4, 23, 'sale', 'Theke 1'],
      [4, 24, 'voided', 'Tisch 5'],
    ]);
    expect(bons.map((r) => r.orderId)).toEqual([TISCH_5, TISCH_5, THEKE_1, TISCH_5]);
    expect(bons[3]!.voidsReceiptId).toBe(bons[0]!.id);
    // Keine Kennung, kein Schlüssel der Seite und keine Nummer aus push_request_v3.json.
    const old = V3.entries.map((e) => e.receipt);
    for (const key of ['id', 'publicToken', 'number']) {
      for (const r of bons) expect(old.map((o) => o[key]), key).not.toContain(r[key]);
    }
    // Kein Gutschein und kein "Pfand zurück": das gibt es nur bei "Sofort kassieren".
    for (const r of bons) {
      expect(r.vouchers).toEqual([]);
      expect(r.lines.filter((l: { itemId: string }) => l.itemId === 'voucher-sale' || l.itemId.startsWith('deposit-return-'))).toEqual([]);
      expect(r.payments.filter((p: { kind: string }) => p.kind === 'voucher')).toEqual([]);
    }
    // Die zwei Rechnungen und das Storno stehen so im Protokoll von "Tisch 5".
    const paid = EVENTS.filter((e) => e.event === 'paid');
    expect(new Set(EVENTS.map((e) => e.orderId))).toEqual(new Set([TISCH_5]));
    expect(paid.map((e) => [e.details.receiptId, e.details.receiptNumber, e.details.totalCents])).toEqual(
      bons.slice(0, 2).map((r) => [r.id, r.number, r.totalCents]),
    );
    const voided = EVENTS.find((e) => e.event === 'payment_voided')!;
    expect([voided.details.receiptId, voided.details.voidReceiptId]).toEqual([bons[0]!.id, bons[3]!.id]);
    expect(voided.details.units).toEqual(paid[0]!.details.units);
    expect(bons[3]!.totalCents).toBe(-bons[0]!.totalCents);
  });

  test('push_request_v4.json wird ganz angenommen, wie sie ist, ohne Bericht', async () => {
    expect((await push(V4.entries)).results).toEqual(V4.entries.map((e) => ({ seq: e.seq, status: 'accepted' })));
    expect(await reportKinds(f, a)).toEqual([]);
    expect(await rows('select number, order_id, order_name, public_token from receipts order by number')).toEqual(
      V4.entries.map((e) => ({ number: e.receipt.number, order_id: e.receipt.orderId, order_name: e.receipt.orderName, public_token: e.receipt.publicToken })),
    );
  });

  test('nimmt einen Bon v: 4 an und speichert order_id und order_name', async () => {
    const r = v4(2);
    const res = await push([receipt(1, r)]);
    expect(res.results).toEqual([{ seq: 1, status: 'accepted' }]);
    expect(await orderColumns(r.id)).toEqual([{ order_id: TISCH_5, order_name: 'Tisch 5' }]);
    // Geprüft und gespeichert wie v: 3: Spalten der Zahlung, Schlüssel der Seite, Zeilen, das Original.
    const [cols] = await rows('select payment_kind, card_cents, cash_cents, total_cents, public_token, payload from receipts where id = $1', [r.id]);
    expect(cols).toMatchObject({ payment_kind: 'card', card_cents: 2290, cash_cents: 0, total_cents: 2290, public_token: r.publicToken });
    expect(cols.payload).toEqual(r);
    expect(await rows('select count(*)::int as n from receipt_lines where receipt_id = $1', [r.id])).toEqual([{ n: 2 }]);
    expect(await rows('select receipt_id from receipt_links where token = $1', [r.publicToken])).toEqual([{ receipt_id: r.id }]);
    expect(await reportKinds(f, a)).toEqual([]);
  });

  test('derselbe Bon v: 4 noch einmal: duplicate; mit anderem orderName oder anderer Bestellung: conflict', async () => {
    const r = v4(1);
    expect((await push([receipt(1, r)])).results).toEqual([{ seq: 1, status: 'accepted' }]);
    const again = await push([
      receipt(2, r),
      receipt(3, { ...r, orderName: 'Tisch 6' }),
      receipt(4, { ...r, orderId: THEKE_1 }),
    ]);
    expect(again.results).toEqual([
      { seq: 2, status: 'duplicate' },
      { seq: 3, status: 'rejected', reason: 'conflict' },
      { seq: 4, status: 'rejected', reason: 'conflict' },
    ]);
    // Der Server behält seine Fassung; nichts doppelt.
    expect(await orderColumns(r.id)).toEqual([{ order_id: TISCH_5, order_name: 'Tisch 5' }]);
    expect(await rows('select count(*)::int as n from receipts')).toEqual([{ n: 1 }]);
    expect(await rows('select count(*)::int as n from receipt_lines')).toEqual([{ n: 1 }]);
    expect(await reportKinds(f, a)).toEqual(['receipt_conflict', 'receipt_conflict']);
  });

  test('derselbe Bon erst als v: 3, dann als v: 4 (mit Bestellung): conflict; umgekehrt auch', async () => {
    const plain = receiptV3(4);
    const ordered = v4(3);
    expect((await push([receipt(1, plain), receipt(2, ordered)])).results.map((x) => x.status)).toEqual(['accepted', 'accepted']);
    const res = await push([
      receipt(3, { ...plain, v: 4, orderId: TISCH_5, orderName: 'Tisch 5' }),
      receipt(4, (({ orderId: _o, orderName: _n, ...rest }) => ({ ...rest, v: 3 }))(ordered)),
    ]);
    expect(res.results).toEqual([
      { seq: 3, status: 'rejected', reason: 'conflict' },
      { seq: 4, status: 'rejected', reason: 'conflict' },
    ]);
    expect(await orderColumns(plain.id)).toEqual([{ order_id: null, order_name: null }]);
    expect(await orderColumns(ordered.id)).toEqual([{ order_id: THEKE_1, order_name: 'Theke 1' }]);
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
    expect(await orderColumns(forty.id)).toEqual([{ order_id: TISCH_5, order_name: 'T'.repeat(40) }]);
  });

  test('v: 4 bricht eine feste Regel wie v: 3 (zwei Bar-Zahlungen): invalid', async () => {
    const r = v4(1);
    const cash = r.payments[0];
    const twice = [{ ...cash, position: 0, amountCents: 345, givenCents: 345, changeCents: 0 }, { ...cash, position: 1, amountCents: 345, givenCents: 355, changeCents: 10 }];
    const res = await push([receipt(1, { ...r, payments: twice })]);
    expect(res.results).toEqual([{ seq: 1, status: 'rejected', reason: 'invalid' }]);
  });

  test('ein Bon v: 3 aus push_request_v3.json wird angenommen wie vorher und hat beide Spalten leer', async () => {
    const res = await push(V3.entries);
    expect(res.results).toEqual(V3.entries.map((e) => ({ seq: e.seq, status: 'accepted' })));
    expect(await rows('select distinct order_id, order_name from receipts')).toEqual([{ order_id: null, order_name: null }]);
    expect(await rows('select count(*)::int as n from receipts')).toEqual([{ n: 5 }]);
    expect(await reportKinds(f, a)).toEqual([]);
  });

  test('erst push_request_v4.json, dann push_request_v3.json, im selben Betrieb von derselben Kassa: beides angenommen', async () => {
    const first = await push(V4.entries);
    expect(first.results).toEqual(V4.entries.map((e) => ({ seq: e.seq, status: 'accepted' })));
    const second = await push(V3.entries);
    expect(second.results).toEqual(V3.entries.map((e) => ({ seq: e.seq, status: 'accepted' })));
    expect(await reportKinds(f, a)).toEqual([]);
    expect(await rows('select number, order_id, order_name from receipts order by number')).toEqual([
      ...V3.entries.map((e) => ({ number: e.receipt.number, order_id: null, order_name: null })),
      ...V4.entries.map((e) => ({ number: e.receipt.number, order_id: e.receipt.orderId, order_name: e.receipt.orderName })),
    ]);
    expect(await rows('select count(*)::int as n from receipt_links')).toEqual([{ n: 9 }]);
  });

  test('Storno-Bon v: 4 zu einem Bon v: 4: angenommen, der Bon gilt als storniert', async () => {
    const sale = v4(1);
    const storno = v4(4);
    expect(storno.voidsReceiptId).toBe(sale.id);
    const res = await push([receipt(1, sale), receipt(2, storno)]);
    expect(res.results.map((x) => x.status)).toEqual(['accepted', 'accepted']);
    expect(await orderColumns(storno.id)).toEqual([{ order_id: TISCH_5, order_name: 'Tisch 5' }]);
    const list = await f.app.inject({ method: 'GET', url: `/api/admin/businesses/${a}/receipts`, headers: authed(provider.cookie) });
    const heads = (list.json().receipts as Record<string, unknown>[]).map((r) => [r.id, r.kind, r.voided, r.orderName]);
    expect(heads).toEqual([
      [storno.id, 'voided', false, 'Tisch 5'],
      [sale.id, 'sale', true, 'Tisch 5'],
    ]);
    expect(await reportKinds(f, a)).toEqual([]);
  });
});
