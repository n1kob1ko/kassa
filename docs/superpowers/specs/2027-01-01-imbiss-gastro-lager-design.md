# Imbisskasse mit Lager, Gastrokasse getrennt (1.23.0)

Stand: 2027-01-01. Auftrag von niko im Thread "Imbisskasse mit Lager und Gastrokasse trennen":

> Mache 2 APKs, eine für die Gastrokasse und eine für die Imbisskasse, damit ich das getrennt zeigen kann. Was noch
> wichtig wäre für die Imbisskasse, wäre, dass es bei der Imbisskasse auch eine Lagerverwaltung gibt, ja. Zum Beispiel,
> für Rezepte, also dass er dann automatisch, sieht, was nachgekauft werden muss. Oder auch Getränke, ja, Getränke sind
> auch wichtig. Das soll bei der Imbisskasse noch reingebaut werden. Sonst nichts. Mach nur das.

Nach nikos Vorgabe vom 2026-11-29 ("geh einfach alles durch ohne um Erlaubnis zu fragen") hat Claude alle Punkte unten
selbst festgelegt und niko im Thread mitgeteilt. Meldet niko Änderungen, gelten seine.

## 1. Warum

niko zeigt die Kassa Kunden. Ein Imbiss und ein Restaurant brauchen Verschiedenes; zwei getrennte Apps machen das beim
Zeigen klar (wie die getrennten Angebote auf der Website seit 1.19.0). Ein Imbiss will außerdem ohne Zettel wissen, was
er nachkaufen muss: Zutaten nach Rezept und Getränke nach Stück.

## 2. Ziele

- **Zwei Installationsdateien** aus demselben Code, Version 1.23.0:
  - **Kassa Imbiss**: dieselbe App wie bisher (gleiche Android-Kennung `io.github.n1kob1ko.kassa`), installiert sich
    über die bisherige Kassa, Kopplung und Daten bleiben. Nur Imbiss: keine Wahl "Art der Kassa", keine Tische. Neu mit
    dem Bereich **Lager**.
  - **Kassa Gastro**: eigene App (Kennung `io.github.n1kob1ko.kassa.gastro`, Name "Kassa Gastro"), läuft neben der
    Imbisskasse am selben Gerät, mit eigenen Daten. Startet bei neuer Installation auf Restaurant, sonst alles wie
    1.22.0. Kein Lager.
- **Lager (nur Imbiss):**
  - Waren anlegen: Name, Einheit (Stück, kg, Liter), Mindestbestand, "Auffüllen bis", Gebinde (z. B. Kiste à 24).
  - Rezept je Artikel und je Option einer Auswahl (z. B. "extra Käse", "Lachs" in der Bowl): Ware und Menge je Portion.
  - Jeder Verkauf bucht die Mengen ab, jeder Storno bucht sie zurück.
  - Getränke: "Zählt sich selbst" legt mit einem Tipp eine Ware mit dem Namen des Artikels an (Stück, Rezept 1), auch
    für alle Artikel einer Kategorie auf einmal.
  - Liste "Nachkaufen": alles unter dem Mindestbestand oder leer, mit der Menge zum Kaufen (bei Gebinde in ganzen
    Gebinden). Am Bondrucker druckbar. Die Zahl steht am Reiter "Lager".
  - Lieferung eintragen (+), Gezählt (Inventur, setzt den Bestand), Weggeworfen (−).

## 3. Nicht-Ziele

- Lager am Server, in der Verwaltung im Browser oder auf anderen Geräten. Das Lager liegt nur an diesem Tablet (wie
  Räume und Tischplan).
- Lager in der Gastrokasse ("Sonst nichts. Mach nur das.").
- Einkaufspreise, Wareneinsatz, Lieferanten, Bestellungen an Lieferanten, Mindesthaltbarkeit.
- Verkauf sperren, wenn der Bestand 0 ist. Dafür gibt es weiter "Ausverkauft".
- Änderungen an Website, Server oder Verwaltung.

## 4. Anti-Ziele

- Ein Fehler im Lager verhindert einen Bon oder einen Storno.
- Die Imbisskasse verliert beim Update Kopplung, Signatur oder Bons.
- Tippen im Kassenablauf. Die Tastatur kommt nur beim Namen einer neuen Ware vor; Mengen gehen über das Zahlenfeld.

## 5. Ansätze

**Zwei Apps:**

1. **Eine Angabe beim Bauen, `KASSA_EDITION=imbiss|gastro` (gewählt).** Dart liest sie über `--dart-define`, Gradle
   über die Umgebung und setzt für Gastro Kennung und Namen. Ein Code, zwei Dateien, die Tests laufen wie bisher mit der
   Ausgabe "alle" (ohne Angabe).
2. Android-Flavors mit `--flavor`: ändert Pfade der Bauausgabe und alle Aufrufe von `flutter run`, mehr Umbau ohne
   Vorteil.
3. Zwei Zweige: doppelte Pflege, verworfen.

**Lager abbuchen:**

1. **Buchungen (Bewegungen) je Ware, beim Bon im selben Schritt geschrieben (gewählt).** Der Bestand ist die Summe der
   Bewegungen. Der Storno spiegelt genau die Buchungen seines Bons, auch wenn das Rezept sich inzwischen geändert hat.
2. Bestand jedes Mal aus allen Bons und den heutigen Rezepten rechnen: eine Rezeptänderung änderte rückwirkend den
   Bestand.
3. Ein Bestandsfeld je Ware, das der Bon ändert: keine Nachvollziehbarkeit, Storno schwer.

## 6. Die zwei Ausgaben

- `lib/core/edition.dart`: `AppEdition { all, imbiss, gastro }` aus `String.fromEnvironment('KASSA_EDITION')`,
  `editionProvider` (Tests setzen ihn). `all` ist die Ausgabe ohne Angabe (Tests, Entwicklung) und verhält sich wie
  1.22.0, ohne Lager.
- **Imbiss:** `planProvider` liefert immer das Angebot Imbiss (auch ungekoppelt), also greift der bestehende Schutz
  (`planGuardProvider`): steht die Kassa noch auf Restaurant, stellt sie sich auf Imbiss, sobald nichts offen ist. Die
  Karte "Art der Kassa" ist weg, solange die Kassa auf Imbiss steht. Der Abgleich stellt die Kassa beim Angebot
  Restaurant nicht auf Restaurant. Der Reiter "Lager" (nur Chef, wie "Artikel") steht nach "Artikel".
- **Gastro:** Beim ersten Start ohne Zeile der Einstellungen legt die App sie mit "Restaurant" an. Danach darf der Chef
  wie bisher wählen.
- Unten in den Einstellungen steht "Kassa Imbiss 1.23.0" bzw. "Kassa Gastro 1.23.0".
- `tool/build_apk.sh` verlangt `KASSA_EDITION=imbiss|gastro` und legt `kassa-imbiss-1.23.0-arm64.apk` bzw.
  `kassa-gastro-1.23.0-arm64.apk` ab. Build-Nummern: Imbiss 28, Gastro 29 (am Server ist Version und Build zusammen
  eindeutig; so stehen beide nebeneinander).

## 7. Lager: Daten (Tablet-Datenbank 18)

- `stock_items`: `id`, `name`, `unit` (`piece`, `kg`, `liter`), `min_milli`, `target_milli`, `pack_milli` (alle
  leer erlaubt), `position`, `archived`, `created_at`.
- `stock_recipes`: `owner_kind` (`item` oder `option`), `owner_id`, `stock_item_id`, `amount_milli` (> 0);
  Schlüssel (owner_kind, owner_id, stock_item_id).
- `stock_moves`: `id` (fortlaufend), `stock_item_id`, `delta_milli`, `kind` (`sale`, `void`, `delivery`, `count`,
  `waste`), `receipt_id` (bei sale/void), `at`, `staff_id`, `staff_name`.
- Mengen sind ganze Tausendstel der Einheit: 1 Stück = 1000, 120 g = 120 (Einheit kg), 330 ml = 330 (Einheit Liter).
- Bestand = Summe von `delta_milli`. "Gezählt" schreibt die Differenz zum bisherigen Bestand (`kind = count`).
- Keine Verbindung zum Abgleich, keine Sende-Einträge.

## 8. Lager: Regeln

- **Abbuchen:** In `_writeSale` nach dem Schreiben des Bons, in derselben Transaktion: je Zeile das Rezept des Artikels
  mal Menge, dazu je gewählter Option ihr Rezept mal Menge. Eine Bewegung `sale` je Ware und Bon. Ohne Rezepte wird
  nichts geschrieben. Freier Betrag, Pfand zurück und Gutschein-Zeilen buchen nie. Auch Übungs-Bons buchen ab
  (beim Bau festgelegt: so lässt sich das Lager an einer Kassa im Probebetrieb zeigen). Ein Fehler beim Buchen wird
  verschluckt, der Bon bleibt.
- **Storno:** In `voidReceipt` die `sale`-Bewegungen des Bons gespiegelt als `void` zum Storno-Bon.
- **Gilt für jeden Verkauf** der Kassa (auch Bestellungen und Handgeräte), obwohl es das Lager nur in der
  Imbisskasse gibt: ohne Rezepte geschieht nichts.
- **Bestand unter 0** ist erlaubt und wird rot gezeigt.
- **Nachkaufen:** Eine Ware steht auf der Liste, wenn ihr Bestand ≤ 0 ist oder ein Mindestbestand gesetzt ist und der
  Bestand ≤ Mindestbestand ist. Zu kaufen = Ziel − Bestand; Ziel ist "Auffüllen bis", ohne es das Doppelte des
  Mindestbestands, ohne beides ein Gebinde, sonst keine Menge. Mit Gebinde aufgerundet auf ganze Gebinde.
- **Status** einer Ware: leer (≤ 0), nachkaufen (auf der Liste), gut.
- **Entfernen** einer Ware stilllegt sie: sie verschwindet aus Listen und Rezepten, alte Bewegungen bleiben; ihre Rezept-
  Zeilen werden gelöscht.
- **Nur der Chef** sieht den Reiter Lager (wie Artikel und Abschluss).

## 9. Lager: Wie es aussieht

Reiter "Lager" mit Zahl (Anzahl auf "Nachkaufen"). Oben drei große Umschalter: **Bestand**, **Nachkaufen (n)**,
**Rezepte**.

- **Bestand:** links die Liste der Waren (Name, Bestand in Tabellenziffern, Zeichen leer/nachkaufen), unten
  "+ Neue Ware". Rechts die gewählte Ware: großer Bestand, drei große Tasten "Lieferung", "Gezählt", "Weggeworfen"
  (jede öffnet das Zahlenfeld), darunter Mindestbestand, Auffüllen bis, Gebinde (je Zeile antippen, Zahlenfeld), Einheit
  (nur solange es keine Bewegung gibt), "Verwendet in" (Artikel und Optionen mit Menge), "Ware entfernen" mit
  Rückgängig.
- **Neue Ware:** Name (Tastatur), dann Einheit als drei große Tasten. Danach ist sie gewählt, Bestand 0.
- **Nachkaufen:** Liste mit Ware, Bestand, zu kaufen ("3 Kisten (72 Stk.)"), je Zeile "Geliefert" (bucht die
  vorgeschlagene Menge als Lieferung, mit Rückgängig). Oben "Einkaufsliste drucken". Leer: "Alles da."
- **Rezepte:** links die Kategorien, in der Mitte ihre Artikel mit der Zahl der Zutaten, dazu unten die Auswahl-Vorlagen
  mit ihren Optionen. Rechts das Rezept: je Zutat eine Zeile mit Menge (antippen: Zahlenfeld) und Entfernen, darunter
  "+ Zutat" (Liste der Waren, dort auch "+ Neue Ware"). Hat der Artikel kein Rezept: große Taste "Zählt sich selbst"
  (Getränke). Im Kopf der Kategorie: "Ganze Kategorie zählt sich selbst" für alle Artikel ohne Rezept.
- **Einheiten im Bild:** Stück "12 Stk.", kg ab 1 kg "3,25 kg", darunter "120 g"; Liter ab 1 l "1,5 l", darunter
  "330 ml". Eingabe: Bestand, Lieferung, Gezählt, Weggeworfen, Mindest, Ziel in der Einheit der Ware (Komma, bis drei
  Stellen); Rezeptmengen bei kg und Liter in g und ml (ganze Zahlen), bei Stück in Stück (Komma erlaubt, z. B. 0,5).
- **Einkaufsliste drucken:** Titel "Einkaufsliste", Datum, je Zeile Ware und Menge, "Kein Bon". Immer Deutsch (wie die
  Allergenliste).

## 10. Was beim Bau festzulegen ist

- Aussehen im Rahmen der Design-Regeln (Tasten ≥ 56 dp, Tabellenziffern, Rückgängig statt Rückfrage).
- Übersetzungen in alle Sprachen der Bedienung (de, en, zh, tr, ar, sr, hr, hi), Listen zum Gegenlesen neu erzeugen.
- Alte Tests und Bilder nur anpassen, wo die neue Datenbank-Version (18) oder die Versionszeile sie berührt (Routine,
  nikos Vorgabe vom 2026-11-29).
