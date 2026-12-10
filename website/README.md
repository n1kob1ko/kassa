# Kassa Website

Die Seite, mit der Kassa Betrieben gezeigt wird. Eine einzige Seite, ohne Server, ohne Tracking, ohne fremde Schriften.

## Aufbau

- `src/page.html` ist die Quelle (Stil, Inhalt, Skript in einer Datei).
- `build.mjs` setzt die Symbole ein (Phosphor, Schnitt bold, über `{{i:name}}`) und schreibt `index.html`, `app.js` (das Skript als eigene Datei, damit die Sicherheitsregel ohne `'unsafe-inline'` für Skripte auskommt) und `404.html` (aus `src/404.html`). Bilder, Schrift und Skript bekommen `?v=<Prüfsumme>` an die Adresse, deshalb dürfen Browser sie ein Jahr behalten; die Seite selbst wird immer neu gefragt.
- `robots.txt` erlaubt das Lesen; solange `noindex` im Kopf steht, nimmt trotzdem keine Suchmaschine die Seite auf.
- `fonts/` Figtree als woff2 (aus `app/assets/fonts`), `img/` Fotos und Bildschirmfotos als WebP und das Vorschaubild zum Teilen `teilen.jpg` (Quellen in `img/QUELLEN.md`).

## Bauen

```
npm install
node build.mjs                 # schreibt index.html
node build.mjs vorschau.html   # zusätzlich eine Fassung mit eingebetteter Schrift für die Vorschau
```

Zum Hosten reichen `index.html`, `app.js`, `404.html`, `robots.txt`, `fonts/` und `img/`.

## Gestaltung

Die Seite ist wie der Kassenbildschirm gebaut: Kategorien links, Inhalt in der Mitte, Bon rechts. Farben, Schrift und Rundungen kommen aus `DESIGN.md`. Ganz oben ist eine kleine Kassa zum Antippen (Bestellung, Bar oder Karte, Bon).

## Angebote

Der Abschnitt "Angebote" zeigt Imbiss, Restaurant und Handel (bald) getrennt, jedes mit Ablauf und Funktionen. Ein Link mit `#imbiss`, `#restaurant` oder `#handel` am Ende öffnet gleich das passende Angebot, zum Beispiel zum Weiterschicken an ein Lokal. Was dort als "bald" steht, ist noch nicht gebaut; was ohne "bald" steht, ist in der App gebaut (Stand 1.20.0: Handgerät bestellt und kassiert bar, Karte am Handgerät kommt mit 1.21.0).

## Zum Ausprobieren auf der Seite

- Ganz oben: Kassa mit sechs Artikeln, Bar mit Rückgeld oder Karte, der Bon druckt.
- Bonieren: Schalter für Extras und die Sprache der Bedienung (Deutsch, Englisch, Türkisch, Chinesisch, Arabisch von rechts nach links); der Bon bleibt Deutsch.
- Ohne Internet: zwei Schalter, Internet und Signatur. Fällt die Signatur aus, zeigt die Seite den Vermerk am Bon und danach den Sammelbeleg.

## Online

Die Seite läuft als eigener Dienst `kassa-website` im Railway-Projekt `kassa` (Ordner `website/`, `Dockerfile` mit Caddy, liefert nur die gebauten Dateien aus). Der Dienst ist auf einen Commit festgelegt: ein Push stellt nichts online, ausgerollt wird bewusst.

## Noch offen

- Telefon und E-Mail im Abschnitt Kontakt (dort steht "folgt in Kürze").
- Impressum und Datenschutz.
- Solange das fehlt, steht im Kopf `<meta name="robots" content="noindex">`, damit Suchmaschinen die Seite noch nicht aufnehmen.
- Preise stehen bewusst keine auf der Seite.
