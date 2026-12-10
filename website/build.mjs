// Baut die Website aus src/page.html.
//
//   node build.mjs            schreibt index.html und app.js (für echtes Hosting)
//   node build.mjs <datei>    schreibt zusätzlich eine Vorschau-Fassung ohne Dokument-Rahmen,
//                             mit eingebetteter Schrift und eingebettetem Skript (für die Vorschau auf claude.ai)
//
// Symbole: {{i:name}} wird durch das Phosphor-Symbol "name" (Schnitt bold) ersetzt.
//
// Für das Hosting:
// - Das Skript kommt in eine eigene Datei app.js. So braucht die Sicherheitsregel (CSP) kein 'unsafe-inline' für Skripte.
// - Jede Datei unter img/ und fonts/ und app.js bekommt ?v=<Prüfsumme>. Ändert sich eine Datei, ändert sich die Adresse,
//   deshalb dürfen Browser diese Dateien ein Jahr lang behalten (siehe Caddyfile).
import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const iconDir = join(here, 'node_modules/@phosphor-icons/core/assets');
const SITE = 'https://kassa-website-production.up.railway.app';

function icon(name, weight = 'bold') {
  const file = join(iconDir, weight, weight === 'regular' ? `${name}.svg` : `${name}-${weight}.svg`);
  let svg;
  try {
    svg = readFileSync(file, 'utf8');
  } catch {
    throw new Error(`Symbol fehlt: ${name} (${weight})`);
  }
  const inner = svg.replace(/^<svg[^>]*>/, '').replace(/<\/svg>\s*$/, '');
  return `<svg class="ic" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true" focusable="false">${inner}</svg>`;
}

const hash = buf => createHash('sha256').update(buf).digest('hex').slice(0, 10);

const src = readFileSync(join(here, 'src/page.html'), 'utf8')
  .replace(/\{\{i:([a-z0-9-]+)(?::([a-z]+))?\}\}/g, (_, n, w) => icon(n, w));

const [head, body] = src.split('<!--BODY-->');
if (!body) throw new Error('Marke <!--BODY--> fehlt in src/page.html');

// Skript herauslösen
const scripts = [...body.matchAll(/<script>([\s\S]*?)<\/script>/g)];
if (scripts.length !== 1) throw new Error(`Genau ein <script> erwartet, gefunden: ${scripts.length}`);
const js = scripts[0][1].trim() + '\n';
writeFileSync(join(here, 'app.js'), js);

// Adressen mit Prüfsumme
const versioned = html => html.replace(/(["(])((?:img|fonts)\/[A-Za-z0-9._-]+)(?=[")])/g, (_, q, path) =>
  `${q}${path}?v=${hash(readFileSync(join(here, path)))}`);

const bodyHosted = body.replace(scripts[0][0], `<script src="app.js?v=${hash(js)}" defer></script>`);

const meta = `<link rel="canonical" href="${SITE}/">
<meta property="og:type" content="website">
<meta property="og:locale" content="de_AT">
<meta property="og:site_name" content="Kassa">
<meta property="og:title" content="Kassa · Tippen. Kassieren. Nächster, bitte.">
<meta property="og:description" content="Das Kassensystem für Imbiss und Restaurant in Österreich. Karte, Bon und RKSV-Signatur in einem Schritt, auch ohne Internet.">
<meta property="og:url" content="${SITE}/">
<meta property="og:image" content="${SITE}/img/teilen.jpg">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="Die Kassa am Tablet: Artikel antippen, Bon rechts, Bar oder Karte">
<meta name="twitter:card" content="summary_large_image">`;

const full = versioned(`<!doctype html>
<html lang="de">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<link rel="icon" href="img/favicon.svg" type="image/svg+xml">
<link rel="preload" href="fonts/Figtree-ExtraBold.woff2" as="font" type="font/woff2" crossorigin>
${head.trim()}
${meta}
</head>
<body>
${bodyHosted.trim()}
</body>
</html>
`);
writeFileSync(join(here, 'index.html'), full);
writeFileSync(join(here, '404.html'), versioned(readFileSync(join(here, 'src/404.html'), 'utf8')));
console.log('index.html', full.length, 'app.js', js.length);

const out = process.argv[2];
if (out) {
  const inlined = (head + body).replace(/url\("fonts\/([^"]+\.woff2)"\)/g, (_, f) => {
    const b64 = readFileSync(join(here, 'fonts', f)).toString('base64');
    return `url("data:font/woff2;base64,${b64}")`;
  });
  writeFileSync(out, inlined);
  console.log(out, inlined.length);
}
