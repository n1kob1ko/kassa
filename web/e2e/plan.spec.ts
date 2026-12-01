import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import type { Page } from '@playwright/test';
import { expect, signInAsProvider, test } from './support/fixtures';
import { createSite } from './support/seed';

// Das Angebot eines Betriebs (Imbiss oder Restaurant), siehe docs/superpowers/specs/2026-12-01-angebote-imbiss-restaurant-design.md.

const HEADERS = { 'X-Kassa-Request': '1' };
const MENU_FILE = fileURLToPath(new URL('../../shared/fixtures/menu/inputs/beispiel-imbiss.json', import.meta.url));
const MENU = readFileSync(MENU_FILE, 'utf8');
const SYNC_HINT = 'Kommt beim nächsten Abgleich an die Kassa.';

async function createBusiness(page: Page, name: string, plan?: 'imbiss' | 'restaurant'): Promise<string> {
  const menuFile = MENU.replace(/Beispiel-Imbiss/g, name);
  const res = await page.request.post('/api/admin/businesses', { headers: HEADERS, data: plan ? { menuFile, plan } : { menuFile } });
  expect(res.status(), await res.text()).toBe(201);
  return ((await res.json()) as { business: { id: string } }).business.id;
}

async function planOf(page: Page, b: string): Promise<string | null> {
  const res = await page.request.get(`/api/admin/businesses/${b}`);
  return ((await res.json()) as { business: { plan: string | null } }).business.plan;
}

const toast = (page: Page) => page.locator('[popover]');
const radio = (page: Page, name: 'Imbiss' | 'Restaurant' | 'Handel') => page.getByRole('radio', { name: new RegExp(`^${name}`) });

test.beforeEach(async ({ page }) => {
  await signInAsProvider(page);
});

test('Anbieter: Angebot festlegen und wechseln, mit Rückgängig; die Liste zeigt es', async ({ page }) => {
  const b = await createBusiness(page, 'Angebot ohne Wert');
  await page.goto(`/b/${b}/betrieb`);
  await expect(page.getByRole('heading', { name: 'Angebot' })).toBeVisible();
  await expect(page.getByText('Noch nicht festgelegt. Bis dahin wählt der Chef am Tablet selbst', { exact: false })).toBeVisible();
  await expect(radio(page, 'Imbiss')).not.toBeChecked();
  await expect(radio(page, 'Restaurant')).not.toBeChecked();
  await expect(radio(page, 'Handel')).toBeDisabled();
  await expect(page.getByText('Kommt bald')).toBeVisible();

  await radio(page, 'Restaurant').click();
  await expect(radio(page, 'Restaurant')).toBeChecked();
  await expect(toast(page).getByText(`Angebot: Restaurant. ${SYNC_HINT}`)).toBeVisible();
  // Vom ersten Festlegen gibt es kein Zurück auf "nicht festgelegt".
  await expect(toast(page).getByRole('button', { name: 'Rückgängig' })).toHaveCount(0);
  await expect.poll(() => planOf(page, b)).toBe('restaurant');
  await expect(page.getByText('Noch nicht festgelegt', { exact: false })).toHaveCount(0);

  await radio(page, 'Imbiss').click();
  await expect(toast(page).getByText('Angebot: Imbiss. Offene Bestellungen am Tablet bleiben, bis sie bezahlt sind.')).toBeVisible();
  await expect.poll(() => planOf(page, b)).toBe('imbiss');
  await toast(page).getByRole('button', { name: 'Rückgängig' }).click();
  await expect(radio(page, 'Restaurant')).toBeChecked();
  await expect.poll(() => planOf(page, b)).toBe('restaurant');

  // Handel lässt sich nicht wählen, auch nicht mit der Tastatur: die Pfeiltaste springt darüber zum Imbiss.
  await radio(page, 'Restaurant').focus();
  await page.keyboard.press('ArrowRight');
  await expect(radio(page, 'Imbiss')).toBeChecked();
  await expect.poll(() => planOf(page, b)).toBe('imbiss');

  await page.goto('/betriebe');
  const card = page.getByRole('listitem').filter({ hasText: 'Angebot ohne Wert' });
  await expect(card.getByText('Imbiss', { exact: true })).toBeVisible();
  const missing = await createBusiness(page, 'Angebot fehlt noch');
  await page.reload();
  await expect(page.getByRole('listitem').filter({ hasText: 'Angebot fehlt noch' }).getByText('Angebot fehlt', { exact: true })).toBeVisible();
  expect(await planOf(page, missing)).toBeNull();
});

test('Betrieb anlegen mit Angebot: es steht danach auf der Seite Betrieb', async ({ page }) => {
  await page.goto('/betriebe');
  await page.getByRole('button', { name: 'Betrieb anlegen' }).first().click();
  const dialog = page.getByRole('dialog');
  await dialog.getByRole('radio', { name: /^Restaurant/ }).check();
  await dialog.locator('input[type=file]').setInputFiles({ name: 'karte.json', mimeType: 'application/json', buffer: Buffer.from(MENU.replace(/Beispiel-Imbiss/g, 'Gasthaus Probe')) });
  await expect(page).toHaveURL(/\/b\/[0-9a-f-]{36}\/mitarbeiter$/);
  const b = /\/b\/([0-9a-f-]{36})\//.exec(page.url())![1]!;
  expect(await planOf(page, b)).toBe('restaurant');
  await page.goto(`/b/${b}/betrieb`);
  await expect(radio(page, 'Restaurant')).toBeChecked();
});

test('Chef: sieht das Angebot, kann es nicht ändern', async ({ page }) => {
  const site = await createSite(page, { name: 'Imbiss mit Angebot', owner: true });
  const set = await page.request.put(`/api/admin/businesses/${site.businessId}/plan`, { headers: HEADERS, data: { plan: 'imbiss' } });
  expect(set.ok()).toBe(true);
  await page.context().clearCookies();
  const login = await page.request.post('/api/auth/login', { headers: HEADERS, data: site.owner });
  expect(login.ok(), await login.text()).toBe(true);

  await page.goto(`/b/${site.businessId}/betrieb`);
  await expect(page.getByText('Das Angebot legt dein Anbieter fest.', { exact: false })).toBeVisible();
  await expect(radio(page, 'Imbiss')).toBeChecked();
  await expect(radio(page, 'Restaurant')).toBeDisabled();
  const res = await page.request.put(`/api/admin/businesses/${site.businessId}/plan`, { headers: HEADERS, data: { plan: 'restaurant' } });
  expect(res.status()).toBe(403);
});

test('360 px: kein waagrechtes Scrollen, Wahlflächen mindestens 44 px hoch und so breit wie die Karte', async ({ page }) => {
  const b = await createBusiness(page, 'Schmaler Betrieb', 'imbiss');
  await page.setViewportSize({ width: 360, height: 780 });
  await page.goto(`/b/${b}/betrieb`);
  await expect(radio(page, 'Imbiss')).toBeChecked();
  const { scrollWidth, clientWidth } = await page.evaluate(() => ({
    scrollWidth: document.documentElement.scrollWidth,
    clientWidth: document.documentElement.clientWidth,
  }));
  expect(scrollWidth).toBeLessThanOrEqual(clientWidth);
  for (const name of ['Imbiss', 'Restaurant'] as const) {
    const box = (await radio(page, name).boundingBox())!;
    expect(box.height).toBeGreaterThanOrEqual(44);
    expect(box.width).toBeGreaterThanOrEqual(280);
  }
});
