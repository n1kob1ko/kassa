import { createHash } from 'node:crypto';
import { test as base, expect, type Page } from '@playwright/test';
import { E2E_CLIENT_HEADER, E2E_PROVIDER, E2E_SETUP_TOKEN } from './server';

/**
 * `test` mit einer Prüfung nach jedem Test: kein Fehler im Skript der Seite und keine Meldung in der Konsole,
 * vor allem keine Verletzung der Content-Security-Policy. Erwartete Fehlerantworten (401 bei der Anmeldung)
 * meldet Chromium als "Failed to load resource"; die zählen nicht.
 */
export const test = base.extend<{ pageProblems: string[] }>({
  // Alle Tests kommen von 127.0.0.1. Der Server zählt Anmeldungen pro Adresse (30 in 15 Minuten) und liest sie hier
  // aus E2E_CLIENT_HEADER (CLIENT_IP_HEADER in server.ts): Jeder Test ist so ein eigenes Gegenüber.
  // Der Server nimmt dort nur eine echte IP-Adresse an und zählt IPv6 je Netz /64: darum eine erfundene Adresse
  // aus dem Bereich für eigene Netze (fd00::/8), deren erste vier Gruppen aus der Kennung des Tests kommen.
  extraHTTPHeaders: async ({}, use, testInfo) => {
    const h = createHash('sha256').update(testInfo.testId).digest('hex');
    await use({ [E2E_CLIENT_HEADER]: `fd00:${h.slice(0, 4)}:${h.slice(4, 8)}:${h.slice(8, 12)}::1` });
  },
  pageProblems: [
    async ({ page }, use) => {
      const problems: string[] = [];
      page.on('pageerror', (err) => problems.push(`Skriptfehler: ${err.message}`));
      page.on('console', (msg) => {
        if (msg.type() !== 'error' && msg.type() !== 'warning') return;
        const text = msg.text();
        if (/^Failed to load resource: the server responded with a status of 4\d\d/.test(text)) return;
        problems.push(`Konsole (${msg.type()}): ${text}`);
      });
      await use(problems);
      expect(problems, 'Meldungen der Seite').toEqual([]);
    },
    { auto: true },
  ],
});

export { expect };

/**
 * Meldet die Seite als Anbieter an (Cookie im Kontext der Seite). Gibt es das Konto noch nicht (Anmeldung 401
 * `login_failed` und der Einmal-Schlüssel gilt noch), legt der Schlüssel es an. auth.spec.ts läuft zuerst und legt
 * es dabei über die Seite "Einrichten" an. Jede andere Antwort bricht mit ihrem echten Grund ab.
 */
export async function signInAsProvider(page: Page): Promise<void> {
  const headers = { 'X-Kassa-Request': '1' };
  const login = await page.request.post('/api/auth/login', { headers, data: E2E_PROVIDER });
  if (login.ok()) return;
  const loginBody = await login.text();
  const loginCode = login.status() === 401 ? (JSON.parse(loginBody) as { error?: { code?: string } }).error?.code : undefined;
  if (loginCode !== 'login_failed') {
    throw new Error(`Anmeldung als Anbieter gescheitert: ${login.status()} ${loginBody}`);
  }

  const check = await page.request.get(`/api/auth/setup?token=${encodeURIComponent(E2E_SETUP_TOKEN)}`);
  const { valid } = (await check.json()) as { valid?: boolean };
  if (!valid) {
    throw new Error(
      'Anmeldung als Anbieter gescheitert (login_failed), und der Einmal-Schlüssel ist schon verbraucht: ' +
        'das Konto gibt es mit einem anderen Passwort, oder eine Testdatei hat es geändert.',
    );
  }
  const setup = await page.request.post('/api/auth/setup', {
    headers,
    data: { token: E2E_SETUP_TOKEN, ...E2E_PROVIDER },
  });
  if (!setup.ok()) {
    throw new Error(`Anbieter-Konto anlegen gescheitert: ${setup.status()} ${await setup.text()}`);
  }
}
