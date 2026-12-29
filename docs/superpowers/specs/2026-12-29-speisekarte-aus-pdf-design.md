# Speisekarte aus PDF: Entwurf

Stand 2026-12-29. Auftrag von niko im Thread "Speisekarte aus PDF in Kassa importieren":
"es soll in der kassa app auch ein pdf hochgeladen werden können und daraus dann die speisekarte".

## 1. Wozu

Betriebe schicken niko ihre Speisekarte fast immer als PDF (oft gestaltet, mit Spalten, manchmal eingescannt
oder als Handyfoto). Heute nimmt die Kassa nur die eigene Speisekarten-Datei (JSON, Anhang A des ersten
Entwurfs, gelesen von `app/lib/domain/menu_import.dart` und `server/src/menu/parse_menu.ts`). Diese Datei baut
heute jemand von Hand. Ziel: Karte hochladen, die Kassa macht daraus einen Vorschlag, der Mensch prüft und
übernimmt. Das spart beim Einrichten eines neuen Betriebs und bei jeder neuen Karte die Tipparbeit.

## 2. Ziele, Nicht-Ziele, Anti-Ziele

**Ziele**
- Am Tablet (gekoppelt, Chef angemeldet) ein PDF oder ein Foto der Karte wählen und daraus einen Vorschlag der
  Speisekarte bekommen: Kategorien, Artikel, Preise, Vorschlag für den Steuersatz, Allergene (wenn die Karte sie
  nennt), Auswahlgruppen (wenn die Karte sie klar zeigt, z. B. "Wahl: Huhn, Tofu, Garnelen +2,00").
- Vorschlag am Tablet prüfen und ausbessern, dann übernehmen. Erst das Übernehmen ändert die Speisekarte.
- Dasselbe in der Verwaltung im Browser (für nikos Einrichtung neuer Betriebe), dort einfacher: Vorschau,
  Übernehmen oder als Speisekarten-Datei herunterladen.

**Nicht-Ziele (diese Stufe)**
- Kein Übernehmen ohne Prüfen.
- Keine Betriebsdaten (Name, Adresse, UID, Bon-Ende) aus dem PDF: die bleiben, wie sie am Server stehen.
- Keine Fotos der Gerichte aus dem PDF, keine Übersetzungen, keine Mitarbeiter.
- Kein PDF am ungekoppelten Tablet (siehe 4.1).

**Anti-Ziele (wäre ein Fehlschlag, auch wenn es technisch geht)**
- Falsche Preise oder Steuersätze gehen unbemerkt live.
- Der Schlüssel für die KI landet im Repo, im Chat oder auf dem Tablet.
- Kosten laufen davon (jemand lädt hundertmal hoch).
- Bestehende Artikel verschwinden still, weil sie im PDF fehlen.
- Die Kassa an der Theke wird langsamer oder hängt, während eine Karte gelesen wird.

## 3. Wege (vor dem Entwurf mit niko besprochen)

| Weg | Gewinn | Preis |
|---|---|---|
| **A. KI am Server liest das PDF (Claude)** | liest gestaltete Karten, Scans und Fotos; schlägt Kategorien, Steuersatz, Allergene vor | Konto bei Anthropic mit Guthaben, Schlüssel als Railway-Variable, etwa 10 bis 30 Cent pro Karte (Schätzung), nur mit Internet |
| B. Tablet liest das PDF selbst (Textschicht + Regeln) | kostenlos, ohne Internet | nur PDFs mit echtem Text; Spalten, Größen, Beschreibungen geraten durcheinander; alle Steuersätze von Hand |
| C. Beides (B als Rückfall) | geht auch offline | doppelte Arbeit für einen Fall, der beim Einrichten kaum vorkommt |

Empfehlung A, Karte an niko am 2026-12-29. **Wahl von niko: _offen_** (wird hier eingetragen).

## 4. Wie es abläuft

### 4.1 Wo der Knopf ist

Am gekoppelten Tablet gehört die Speisekarte dem Server (`reimport_panel.dart` zeigt "Die Speisekarte kommt vom
Server"). Deshalb ändert das PDF die Speisekarte am Server, und das Tablet holt sie sich danach wie jede andere
Änderung. Einstellungen > Speisekarte bekommt eine Zeile **"Speisekarte aus PDF oder Foto"** mit Knopf
"Datei wählen". Nur für den Chef (wie die übrigen Einstellungen). Ungekoppelt zeigt die Zeile "Geht nur mit
dem Server. Erst koppeln." (die KI braucht den Schlüssel am Server; ein ungekoppeltes Tablet hat keine
Anmeldung, mit der es Kosten auslösen dürfte).

### 4.2 Lesen

1. Chef wählt eine Datei (PDF, JPG, PNG; höchstens 20 MB). Das Tablet schickt die Bytes an
   `POST /api/device/menu/draft` (Gerätekennung wie beim Abgleich, Körper roh mit `Content-Type` der Datei; eigener
   Bereich mit eigenem Leser für PDF/JPEG/PNG bis 20 MB, nach dem Muster des Foto-Uploads in
   `server/src/files/routes.ts`, der aber Verwaltungs-Anmeldung und nur Bilder bis 10 MB kennt).
2. Der Server prüft: Schlüssel eingerichtet (sonst 503 `ai_not_configured`, Text "Das Lesen von PDFs ist am Server
   noch nicht eingerichtet."), Größe, Typ an den ersten Bytes (`%PDF`, JPEG, PNG), Grenze pro Betrieb
   (höchstens 10 Lesungen am Tag, sonst 429 mit Text). Das PDF wird nicht gespeichert, nur an Claude geschickt.
3. Der Server ruft Claude (Abschnitt 5) und baut aus der Antwort einen **Vorschlag**. Das ist noch keine
   gültige Speisekarten-Datei, weil Felder leer sein dürfen (`parseMenuFile` lehnt leere Pflichtfelder für die
   ganze Datei ab, `parse_menu.ts`). Erst die geprüfte Fassung wird am Tablet zur Speisekarten-Datei (4.4).
   - Kennungen: passt ein Artikel nach Name (ohne Groß/Klein, Leerzeichen, Satzzeichen) zu einem bestehenden
     Artikel des Betriebs, bekommt er dessen Kennung; sonst eine neue Kennung aus dem Namen, eindeutig gemacht.
     Dasselbe für Kategorien.
   - **Was das PDF bei einem gefundenen Artikel ändert (Claudes Festlegung):** Preis, Name, Kategorie,
     Reihenfolge, und Allergene nur, wenn die Karte sie nennt. Alles andere bleibt, wie es am Server steht:
     Steuersatz (der gespeicherte schlägt den Vorschlag der KI, die Zeile wird dafür nicht markiert), Pfand,
     Schilder (vegan, scharf), Info, Auswahl-Vorlage. Grund: `importMenu` ersetzt jedes Feld
     (`import_menu.ts`), ein Vorschlag nur aus dem PDF würde Pfand und Auswahl still löschen.
   - Auswahlgruppen der KI bekommen nur neue Artikel. Bestehende Vorlagen bleiben immer erhalten.
   - Betriebsdaten (`betrieb`, `adresse`, `uid`, `bon_ende`) kommen aus der Datenbank, nicht aus dem PDF.
   - Der Server prüft die Datei mit `parseMenuFile` und `checkCentsRange`. Was dort scheitert, wird nicht
     verschwiegen: der Artikel kommt mit Hinweis "bitte prüfen" und leerem Feld in den Vorschlag, die Prüfung
     beim Übernehmen (4.4) verlangt dann die Korrektur.
4. Antwort: `{ draft: <Vorschlag, eigenes Format mit leeren Feldern>, notes: [{ itemId, text }], baseHash, removed: [{ id, name }] }`.
   `notes` sind die Stellen, die Claude als unsicher markiert hat (Preis schwer lesbar, Steuersatz geraten,
   Größe unklar). `removed` sind Artikel, die heute in der Karte sind und im PDF fehlen. `baseHash` ist ein Hash
   der heutigen Speisekarte am Server.
5. Dauer: Claude braucht für eine Karte mit mehreren Seiten 30 bis 90 Sekunden. Das Tablet zeigt so lange eine
   ruhige Lade-Ansicht ("Die Karte wird gelesen. Das dauert etwa eine Minute.") mit Abbrechen. Die Kasse bleibt
   bedienbar: man kann zurück, das Lesen läuft weiter, das Ergebnis wartet in der Zeile. Zeitgrenze am Tablet
   3 Minuten. Der Server hält den letzten Vorschlag pro Betrieb eine Stunde im Speicher, nach Prüfsumme der
   Datei: wer dieselbe Datei nach einem Neustart der App wieder wählt, bekommt ihn sofort, ohne Kosten und ohne
   dass es als Lesung zählt (Claudes Festlegung). "Abbrechen" am Tablet stoppt den Aufruf am Server nicht.

### 4.3 Prüfen am Tablet

Eine eigene Seite "Vorschlag prüfen", für Touch gebaut:

```
 Vorschlag aus "karte.pdf"                          [Abbrechen] [Übernehmen]
 42 Artikel in 6 Kategorien · 5 bitte prüfen · 3 fallen weg
 ┌ Bowls ────────────────────────────────────────────────────────────────┐
 │ Teriyaki Bowl              12,90   10 %   A C F    ›                   │
 │ ⚠ Poke Bowl Lachs          14,90   10 %   D        ›  Preis unklar      │
 ├ Getränke ─────────────────────────────────────────────────────────────┤
 │ ⚠ Cola 0,33 l               3,50   20 %            ›  Steuersatz geraten│
 └───────────────────────────────────────────────────────────────────────┘
 Fällt weg (heute in der Karte, nicht im PDF)
 │ Tagessuppe                                  [ Behalten ⬤ ]             │
```

- Zeile antippen öffnet ein Blatt: Name (Tastatur ist hier erlaubt, das ist Einrichtung, nicht Kassieren),
  Preis über die vorhandene Preiseingabe (`price_entry.dart`), Steuersatz als große Schalter 10 / 20 / 13 / 0,
  Kategorie als Schalter, Allergene als Buchstaben-Schalter, "Weglassen". Hinweis der KI steht oben im Blatt.
- "Bitte prüfen"-Zeilen stehen oben in ihrer Kategorie und sind markiert; ein Filter "Nur bitte prüfen" spart
  Scrollen. Eine Zeile gilt als geprüft, sobald das Blatt einmal mit "Passt" geschlossen wurde.
- **Fällt weg:** standardmäßig "Behalten" an (Anti-Ziel: nichts verschwindet still). Behalten heißt: das Tablet
  schreibt den Artikel mit allen heutigen Feldern in die Datei zurück, denn `importMenu` archiviert alles, was
  in der Datei fehlt. Wer aus schaltet, dessen Artikel wird beim Übernehmen archiviert.
- Kategorien, die im PDF fehlen, bleiben, solange ein behaltener Artikel in ihnen steht; sonst werden sie
  archiviert und in der Zusammenfassung genannt ("1 Kategorie fällt weg"). Auswahl-Vorlagen bleiben immer
  (Claudes Festlegung).
- Übernehmen geht erst, wenn kein Artikel ein leeres Pflichtfeld hat (Preis, Steuersatz, Kategorie). Offene
  "Bitte prüfen" ohne leeres Feld fragen einmal nach: "5 Stellen sind nicht geprüft. Trotzdem übernehmen?"
- Der Vorschlag lebt nur im Speicher der Seite. Verlässt man die Seite, fragt sie einmal, ob er verworfen werden
  soll.

### 4.4 Übernehmen

`POST /api/device/menu` mit `{ menuFile, baseHash }` (`menuFile` als JSON-Text wie in der Verwaltung). Der
Server prüft die Datei wie die Verwaltung (`readMenu` aus `admin/businesses.ts` herauslösen und teilen), vergleicht `baseHash` mit der heutigen Karte (anders: 409 "Die Speisekarte wurde inzwischen
geändert. Bitte neu lesen."), spielt sie mit `importMenu` ein und schreibt ins Protokoll
(`business.menu_import`, `user_id` leer, Kasse und Quelle `pdf` in `detail`, weil `AuditEntry` kein Feld für
Geräte hat). Mitarbeiter in der Datei werden ignoriert wie in
der Verwaltung. Danach holt das Tablet sofort die Änderungen (Abgleich wie nach "Speisekarte laden") und zeigt
"Speisekarte übernommen: 6 neu, 30 geändert, 1 archiviert".

Ein Schlüssel für die Wiederholung (Idempotenz) gehört dazu, damit ein doppeltes Tippen oder ein Netzabbruch
nicht zweimal einspielt.

### 4.5 Verwaltung im Browser

- Seite Betrieb, Karte Speisekarte: der vorhandene Ablagebereich nimmt auch PDF/JPG/PNG. Dann
  `POST /api/admin/businesses/:b/menu/draft` (nur Anbieter, wie das Einspielen heute), danach eine Vorschau
  (Kategorien, Artikel, Preis, Steuersatz, markierte Stellen, "fällt weg") mit "Übernehmen" und
  "Als Datei herunterladen" (die Speisekarten-Datei, zum Ausbessern von Hand). Ausbessern einzelner Preise geht
  danach auf der Seite Speisekarte wie heute.
- Neuer Betrieb anlegen aus PDF: **nicht in dieser Stufe** (Claudes Festlegung). Heute kommen Name und Adresse
  beim Anlegen aus der Datei; ein Formular dafür ist ein eigener Schritt. Bis dahin: Betrieb mit einer kleinen
  Datei anlegen, dann auf der Seite Betrieb das PDF einspielen.

## 5. Claude am Server

- Paket `@anthropic-ai/sdk` im Server, Schlüssel aus der Railway-Variable `ANTHROPIC_API_KEY`. Fehlt sie, ist die
  Funktion aus (503), alles andere läuft normal.
- Modell `claude-opus-5-6`, adaptives Denken, `output_config.effort: "high"` (Preise müssen stimmen),
  Streaming bis zur fertigen Nachricht, strukturierte Ausgabe mit JSON-Schema (`output_config.format`),
  Rückfall bei Ablehnung über `fallbacks: "default"` (Beta `server-side-fallback-2026-07-01`). Prüfen von
  `stop_reason` (`refusal`, `max_tokens`, `schema_enforcement_failed` -> 502 mit verständlichem Text, einmal
  automatisch neu versuchen bei `schema_enforcement_failed`).
- Eingabe: das PDF als `document`-Block (base64) oder das Foto als `image`-Block, davor kein Text des Betriebs.
  Anweisung (Systemtext, fest, deutsch): österreichische Gastronomie; Preise in Euro auf Cent; jede Größe ein
  eigener Artikel ("Cola 0,33 l", "Cola 0,5 l"); Beschreibungen nicht in den Namen; Steuersatz-Vorschlag Speisen
  10 %, Getränke 20 % (die 4,9 % für Lebensmittel gelten nicht für Restaurantleistungen, WKO 2026), unsicher
  markieren; Allergene nur, wenn die Karte die Buchstaben A bis R nennt; Auswahlgruppen nur, wenn die Karte sie
  klar zeigt; nichts erfinden, Unlesbares markieren statt raten.
- Schema der Antwort (eigenes, kleiner als die Speisekarten-Datei; der Server wandelt um): Kategorien
  (`name`), Artikel (`name`, `kategorie`, `preis_cent` oder null, `mwst` 10/20/13/0, `mwst_geraten`,
  `allergene` oder null, `auswahl` oder null, `unsicher` mit kurzem Grund oder null), Auswahlgruppen (Name,
  Pflicht, höchstens, Optionen mit Aufpreis).
- Opus 5.6 verlangt 30 Tage Aufbewahrung bei Anthropic (Standard bei neuen Konten).
- Was ins Protokoll des Servers kommt: Größe, Seitenzahl, Dauer, verbrauchte Tokens, keine Inhalte.

## 6. Grenzen und Sicherheit

- Der Server sieht nur die Gerätekennung (`device/guard.ts`); dass nur der Chef den Knopf sieht, regelt das
  Tablet. Die Grenze pro Tag schützt die Kosten auch ohne das. Anbieter-Anmeldung in der Verwaltung.
- 10 Lesungen pro Betrieb und Tag, höchstens 2 gleichzeitig am ganzen Server.
- Datei höchstens 20 MB (die Anfrage an Claude darf 32 MB haben, base64 macht die Datei um ein Drittel größer).
- Die KI-Antwort ist fremder Text: sie geht nur durch das Schema und `parseMenuFile`, nie als Anweisung irgendwohin.
- Das PDF geht an Anthropic (Speisekarten sind öffentlich; trotzdem in der Verwaltung ein Satz dazu).

## 7. Was niko tun muss (für Weg A)

1. Konto auf https://platform.claude.com anlegen, Guthaben aufladen (5 € reichen für viele Karten),
   einen API-Schlüssel erzeugen.
2. Den Schlüssel bei Railway im Dienst kassa-server als Variable `ANTHROPIC_API_KEY` eintragen (oder in die
   Datei `/mnt/project-files/kassa-build/anthropic.properties`, dann trägt Claude ihn ein). Nie in den Chat.

## 8. Dem Bauenden überlassen

- Genaue Texte, Abstände, Animation der Lade-Ansicht (nach nikos Regel-Listen und den Design-Skills).
- Wie Kennungen genau gebildet und eindeutig gemacht werden.
- Ob die Vorschau in der Verwaltung als eigene Seite oder als Dialog kommt.
- Tests ohne echte KI: der Claude-Aufruf steckt hinter einer Schnittstelle, Tests geben feste Antworten.

## 9. Versionen

App: nächste freie Nummer nach 1.20.3 Build 25; 1.21.0 ist für 4b-2b reserviert. Vorschlag 1.22.0 Build 26,
vor dem Bau beim Koordinator bestätigen. Server: keine Migration nötig (Grenze pro Tag im Speicher oder in der
vorhandenen Protokoll-Tabelle zählen).
