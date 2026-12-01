import { randomBytes } from 'node:crypto';
import { readdir, readFile } from 'node:fs/promises';
import pg from 'pg';
import { afterAll, beforeAll, expect, test } from 'vitest';
import { withSystem } from '../src/db/tenant.js';
import { testApp, type TestApp } from './support/app.js';
import { createBusiness, menuFixture } from './support/businesses.js';
import { createStaff, pairDevice, pull } from './support/device.js';
import { createTestDb, withDatabase } from './support/db.js';
import { authed, createChef, createProvider, type TestUser } from './support/users.js';

// Das Angebot eines Betriebs (Imbiss oder Restaurant), siehe docs/superpowers/specs/2026-12-01-angebote-imbiss-restaurant-design.md.

let a: TestApp;
let provider: TestUser;
beforeAll(async () => {
  a = await testApp();
  provider = await createProvider(a.app, a.db);
});
afterAll(async () => {
  await a.close();
});

const create = (payload: object) =>
  a.app.inject({ method: 'POST', url: '/api/admin/businesses', headers: authed(provider.cookie), payload });
const setPlan = (b: string, payload: unknown, cookie = provider.cookie) =>
  a.app.inject({ method: 'PUT', url: `/api/admin/businesses/${b}/plan`, headers: authed(cookie), payload: payload as object });
const detail = async (b: string, cookie = provider.cookie) =>
  (await a.app.inject({ method: 'GET', url: `/api/admin/businesses/${b}`, headers: { cookie } })).json().business;
const list = async () =>
  (await a.app.inject({ method: 'GET', url: '/api/admin/businesses', headers: { cookie: provider.cookie } })).json().businesses as {
    id: string;
    plan: string | null;
  }[];
const seqOf = async (b: string) =>
  Number((await withSystem(a.db, (c) => c.query('select change_seq from businesses where id = $1', [b]))).rows[0].change_seq);
const auditOf = async (b: string) =>
  (await withSystem(a.db, (c) => c.query(`select action, detail from audit_log where business_id = $1 and action = 'business.plan' order by id`, [b])))
    .rows;

/** Betrieb mit Chefin und gekoppelter Kassa. */
async function site() {
  const b = (await createBusiness(a.app, provider.cookie)).id;
  await createStaff(a.app, provider.cookie, b, { name: 'Chefin', role: 'chef', pin: '1234' });
  const { token } = await pairDevice(a.app, provider.cookie, b);
  return { id: b, token };
}

test('ohne Angabe beim Anlegen: plan ist null in Liste und Einzelansicht', async () => {
  const b = (await createBusiness(a.app, provider.cookie)).id;
  expect((await detail(b)).plan).toBeNull();
  expect((await list()).find((x) => x.id === b)?.plan).toBeNull();
});

test('beim Anlegen mit plan: gespeichert und überall zu sehen', async () => {
  for (const plan of ['imbiss', 'restaurant'] as const) {
    const res = await create({ menuFile: menuFixture('beispiel-imbiss'), plan });
    expect(res.statusCode).toBe(201);
    const id = res.json().business.id;
    expect((await detail(id)).plan).toBe(plan);
    expect((await list()).find((x) => x.id === id)?.plan).toBe(plan);
  }
});

test('beim Anlegen mit falschem plan: 422 plan_invalid, kein Betrieb entsteht', async () => {
  const count = async () => (await withSystem(a.db, (c) => c.query('select count(*)::int as n from businesses'))).rows[0].n;
  const before = await count();
  for (const plan of ['handel', 'Imbiss', '', 3, null]) {
    const res = await create({ menuFile: menuFixture('beispiel-imbiss'), plan });
    expect(res.statusCode, String(plan)).toBe(422);
    expect(res.json().error.code).toBe('plan_invalid');
  }
  expect(await count()).toBe(before);
});

test('PUT plan: Anbieter stellt um, neue Änderungs-Nummer, Verlauf mit alt und neu', async () => {
  const b = (await createBusiness(a.app, provider.cookie)).id;
  const seq0 = await seqOf(b);
  const res = await setPlan(b, { plan: 'restaurant' });
  expect(res.statusCode).toBe(200);
  expect(res.json()).toEqual({ plan: 'restaurant' });
  expect((await detail(b)).plan).toBe('restaurant');
  const seq1 = await seqOf(b);
  expect(seq1).toBeGreaterThan(seq0);

  expect((await setPlan(b, { plan: 'imbiss' })).statusCode).toBe(200);
  expect(await seqOf(b)).toBeGreaterThan(seq1);
  expect(await auditOf(b)).toEqual([
    { action: 'business.plan', detail: { from: null, to: 'restaurant' } },
    { action: 'business.plan', detail: { from: 'restaurant', to: 'imbiss' } },
  ]);
});

test('PUT plan mit demselben Wert: 200, keine neue Nummer, kein Verlauf', async () => {
  const b = (await createBusiness(a.app, provider.cookie)).id;
  await setPlan(b, { plan: 'imbiss' });
  const seq = await seqOf(b);
  const res = await setPlan(b, { plan: 'imbiss' });
  expect(res.statusCode).toBe(200);
  expect(await seqOf(b)).toBe(seq);
  expect(await auditOf(b)).toHaveLength(1);
});

test('PUT plan mit falschem Wert: 422; ohne Körper oder mit Liste: 400; nichts ändert sich', async () => {
  const b = (await createBusiness(a.app, provider.cookie)).id;
  for (const body of [{ plan: 'handel' }, { plan: null }, { plan: 'RESTAURANT' }, {}]) {
    const res = await setPlan(b, body);
    expect(res.statusCode, JSON.stringify(body)).toBe(422);
    expect(res.json().error.code).toBe('plan_invalid');
  }
  expect((await setPlan(b, [])).statusCode).toBe(400);
  expect((await detail(b)).plan).toBeNull();
});

test('Chef sieht das Angebot, darf es aber nicht ändern (403)', async () => {
  const b = (await createBusiness(a.app, provider.cookie)).id;
  await setPlan(b, { plan: 'imbiss' });
  const chef = await createChef(a.db, b);
  expect((await detail(b, chef.cookie)).plan).toBe('imbiss');
  const res = await setPlan(b, { plan: 'restaurant' }, chef.cookie);
  expect(res.statusCode).toBe(403);
  expect((await detail(b)).plan).toBe('imbiss');
});

test('unbekannter Betrieb: 404; ohne Anmeldung: 401', async () => {
  expect((await setPlan('00000000-0000-4000-8000-000000000000', { plan: 'imbiss' })).statusCode).toBe(404);
  const b = (await createBusiness(a.app, provider.cookie)).id;
  const res = await a.app.inject({ method: 'PUT', url: `/api/admin/businesses/${b}/plan`, headers: { 'x-kassa-request': '1' }, payload: { plan: 'imbiss' } });
  expect(res.statusCode).toBe(401);
});

test('Pull: ohne Angebot fehlt plan in business; mit Angebot kommt es beim nächsten Abholen', async () => {
  const s = await site();
  const first = (await pull(a.app, s.token, '?since=0')).json();
  expect(first.business).not.toHaveProperty('plan');

  await setPlan(s.id, { plan: 'restaurant' });
  const second = (await pull(a.app, s.token, `?since=${first.next}`)).json();
  expect(second.business).toMatchObject({ name: 'Beispiel-Imbiss', plan: 'restaurant' });
  expect(second.items).toEqual([]);

  // Gleicher Wert noch einmal: nichts Neues zu holen.
  await setPlan(s.id, { plan: 'restaurant' });
  const third = (await pull(a.app, s.token, `?since=${second.next}`)).json();
  expect(third).not.toHaveProperty('business');

  await setPlan(s.id, { plan: 'imbiss' });
  expect((await pull(a.app, s.token, `?since=${third.next}`)).json().business.plan).toBe('imbiss');
  // Vom Anfang geholt trägt business den aktuellen Wert.
  expect((await pull(a.app, s.token, '?since=0')).json().business.plan).toBe('imbiss');
});

// 0010 auf einer Datenbank mit Stand 0009.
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

test('0010 lässt bestehende Betriebe ohne Angebot und nimmt nur imbiss und restaurant', async () => {
  const own = await createTestDb({ migrated: false });
  const database = `kassa_test_mig_${randomBytes(6).toString('hex')}`;
  const admin = new pg.Client({ connectionString: own.ownerUrl });
  await admin.connect();
  await admin.query(`create database ${database}`);
  const c = new pg.Client({ connectionString: withDatabase(own.ownerUrl, database) });
  await c.connect();
  try {
    await migrateTo(c, '0009_order_handed_over.sql');
    const biz = (await c.query<{ id: string }>(`insert into businesses (name, change_seq) values ('Beispiel-Imbiss', nextval('change_seq')) returning id`))
      .rows[0]!.id;
    const before = (await c.query('select * from businesses')).rows;

    expect(await migrateTo(c, '0010_business_plan.sql')).toEqual(['0010_business_plan.sql']);

    const after = (await c.query('select * from businesses')).rows;
    expect(after).toEqual(before.map((r) => ({ ...r, plan: null })));
    for (const plan of ['imbiss', 'restaurant']) await c.query('update businesses set plan = $2 where id = $1', [biz, plan]);
    await expect(c.query(`update businesses set plan = 'handel' where id = $1`, [biz])).rejects.toThrow(/check constraint/);
    await c.query('update businesses set plan = null where id = $1', [biz]);
    expect(await migrateTo(c, '0010_business_plan.sql')).toEqual([]);
  } finally {
    await c.end();
    await admin.query(`drop database if exists ${database} with (force)`);
    await admin.end();
    await own.drop();
  }
});
