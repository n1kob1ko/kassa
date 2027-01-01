# Prüfliste: Kassa Imbiss mit Lager, Kassa Gastro getrennt (Version 1.23.0)

Diese Liste ist zum Abhaken am Tablet. Wenn etwas anders aussieht oder nicht geht: Punkt offen lassen und kurz dazuschreiben, was passiert ist. Ein Foto hilft.

Was neu ist: Es gibt jetzt zwei Apps.

- **Kassa Imbiss** (Datei `kassa-imbiss-1.23.0-arm64.apk`) ist die Kassa, die du schon hast. Sie installiert sich über die bisherige Kassa, Kopplung, Signatur und Bons bleiben. Sie ist immer eine Imbisskasse (keine Tische) und hat neu den Bereich **Lager**.
- **Kassa Gastro** (Datei `kassa-gastro-1.23.0-arm64.apk`) ist eine eigene App mit eigenem Symbol. Sie läuft neben der Imbisskasse auf demselben Tablet, mit eigenen Daten. Sie startet als Restaurant (Tische, Bestellungen) und hat kein Lager.

Das Lager liegt nur auf diesem Tablet. Es geht nicht an den Server und nicht in die Verwaltung im Browser.

## 0. Kassa Imbiss einspielen

- [ ] Die Datei `kassa-imbiss-1.23.0-arm64.apk` laden und installieren.
  Android fragt "Aktualisieren", nicht "Installieren". Die Kassa startet wie vorher. Bons, Artikel, Kopplung und Einstellungen sind noch da.
- [ ] Einstellungen öffnen und ganz nach unten sehen.
  Unten steht "Kassa Imbiss Version 1.23.0". Die Karte "Art der Kassa" gibt es nicht mehr.
- [ ] Als Chef anmelden.
  Oben steht nach "Artikel" der neue Reiter "Lager".
- [ ] Als Kellner (nicht Chef) anmelden.
  Der Reiter "Lager" ist nicht da.

## 1. Ware anlegen

- [ ] "Lager" öffnen.
  Oben die drei Tasten "Bestand", "Nachkaufen", "Rezepte". In der Mitte steht "Noch keine Waren".
- [ ] Unten "Neue Ware" antippen, einen Namen tippen (zum Beispiel "Fladenbrot"), "Weiter".
  Es kommt "Wie wird die Ware gezählt?" mit drei großen Tasten: Stück, Kilogramm, Liter.
- [ ] "Stück" antippen.
  Fladenbrot steht in der Liste mit "0 Stk." in Rot und dem Schild "Leer". Rechts steht die Ware groß mit den Tasten "Lieferung", "Gezählt", "Weggeworfen".
- [ ] Noch eine Ware anlegen, zum Beispiel "Hühnerfleisch" mit "Kilogramm".

## 2. Lieferung, Zählen, Wegwerfen

- [ ] Fladenbrot wählen, "Lieferung" antippen, mit dem Zahlenfeld 40 tippen, "Übernehmen".
  Der Bestand zeigt "40 Stk.". Unten kommt kurz "Fladenbrot: 40 Stk. geliefert." mit "Rückgängig".
- [ ] Hühnerfleisch wählen, "Lieferung", 5 tippen, "Übernehmen".
  Der Bestand zeigt "5 kg".
- [ ] Fladenbrot, "Gezählt", 38 tippen, "Übernehmen".
  Über dem Zahlenfeld stand vorher "Bisher: 40 Stk.". Jetzt zeigt der Bestand "38 Stk.".
- [ ] Fladenbrot, "Weggeworfen", 3 tippen, "Übernehmen".
  Der Bestand zeigt "35 Stk.". "Rückgängig" in der Meldung bringt ihn auf 38 zurück.

## 3. Mindestbestand und Nachkaufen

- [ ] Fladenbrot wählen, "Mindestbestand" antippen, 40 tippen, "Übernehmen".
  Fladenbrot bekommt das gelbe Schild "Nachkaufen". Am Reiter "Lager" steht eine gelbe 1.
- [ ] "Gebinde" antippen, 10 tippen, "Übernehmen".
- [ ] Oben "Nachkaufen (1)" antippen.
  Fladenbrot steht da mit "Bestand …" und "Kaufen: 5 × 10 Stk. (50 Stk.)" oder ähnlich (Ziel ist das Doppelte vom Mindestbestand, aufgerundet auf ganze Gebinde).
- [ ] Unten "Einkaufsliste drucken" antippen (Bondrucker eingeschaltet).
  Der Drucker druckt einen Zettel "Einkaufsliste" mit Datum und Fladenbrot. Es entsteht kein Bon.
- [ ] Bei Fladenbrot "Geliefert" antippen.
  Die Menge wird als Lieferung gebucht, die Zeile verschwindet, die Zahl am Reiter geht weg. "Alles da." steht in der Liste.

## 4. Rezepte und Getränke

- [ ] Oben "Rezepte" antippen, links eine Kategorie mit Speisen wählen, einen Artikel antippen (zum Beispiel einen Kebap oder eine Bowl).
  Rechts steht der Artikel mit "Wird bei jedem Verkauf abgezogen." und "Zutat hinzufügen".
- [ ] "Zutat hinzufügen", Fladenbrot wählen, 1 tippen, "Übernehmen". Noch einmal "Zutat hinzufügen", Hühnerfleisch, 120 tippen (Gramm), "Übernehmen".
  Beide Zutaten stehen rechts mit Menge. In der Mitte steht beim Artikel "Fladenbrot 1 Stk. · Hühnerfleisch 120 g".
- [ ] Links "Getränke" wählen, unten "Ganze Kategorie zählt sich selbst" antippen.
  Meldung "… Waren angelegt." Unter "Bestand" steht jetzt jedes Getränk als eigene Ware in Stück.
- [ ] Links "Auswahl" wählen (wenn es Extras gibt, zum Beispiel "extra Käse"), eine Option wählen und eine Zutat mit Menge eintragen.
  Rechts steht "Wird abgezogen, wenn diese Auswahl gewählt ist."
- [ ] Bei einem Getränk "Lieferung" 24 buchen.

## 5. Verkauf und Storno ziehen ab

- [ ] An der Kassa den Artikel mit Rezept zweimal und ein Getränk einmal bonieren und bar zahlen.
- [ ] Zurück ins Lager, "Bestand".
  Fladenbrot ist um 2 Stück weniger, Hühnerfleisch um 240 g, das Getränk um 1 Stück.
- [ ] Unter "Bons" diesen Bon stornieren.
  Im Lager sind die Mengen wieder wie vor dem Verkauf.
- [ ] Einen Bon mit Pfand zurück oder freiem Betrag machen.
  Im Lager ändert sich dadurch nichts.

## 6. Ware ändern und entfernen

- [ ] Eine Ware wählen und oben auf ihren Namen (mit dem Stift) tippen, Namen ändern, "Übernehmen".
  Der neue Name steht in der Liste und im Rezept.
- [ ] Bei einer Ware, die schon gebucht wurde, auf "Einheit" sehen.
  Die Einheit ist grau, darunter steht, dass sie sich nach der ersten Buchung nicht mehr ändern lässt.
- [ ] Unten "Ware entfernen" antippen.
  Die Ware verschwindet, auch aus den Rezepten. "Rückgängig" holt sie mit ihren Rezepten zurück.

## 7. Kassa Gastro daneben

- [ ] Die Datei `kassa-gastro-1.23.0-arm64.apk` laden und installieren.
  Android fragt "Installieren". Danach gibt es zwei Symbole: "Kassa Imbiss" und "Kassa Gastro". Die Imbisskasse bleibt unverändert.
- [ ] Kassa Gastro öffnen.
  Sie startet neu wie eine frisch installierte Kassa (eigene Daten, eigene Einrichtung). In den Einstellungen steht unten "Kassa Gastro Version 1.23.0", die Karte "Art der Kassa" steht auf Restaurant.
- [ ] Als Chef anmelden.
  Es gibt keinen Reiter "Lager". Tische und Bestellungen sind da wie in 1.22.0.
- [ ] Wenn du die Gastrokasse mit dem Server koppeln willst: das geht wie bei einer neuen Kassa über die Verwaltung im Browser. Sie zählt dort als eigene Kassa.

## Bekannt und gewollt

- Das Lager ist nur auf diesem Tablet. Nach einem Wechsel des Tablets fängt es leer an.
- Ein Bestand unter 0 ist erlaubt (rot). Die Kassa sperrt dann nichts; dafür gibt es weiter "Ausverkauft".
- Auch Übungs-Bons ziehen vom Lager ab, damit man das Lager beim Herzeigen zeigen kann.
