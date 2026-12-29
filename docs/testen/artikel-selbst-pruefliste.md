# Prüfliste: Artikel in der Kassa selbst verwalten (Version 1.22.0)

Diese Liste ist zum Abhaken am Tablet. Wenn etwas anders aussieht oder nicht geht: Punkt offen lassen und kurz dazuschreiben, was passiert ist. Ein Foto hilft.

Was neu ist: Der Chef kann im Bereich "Artikel" selbst neue Artikel anlegen, Namen, Steuersatz und Kategorie ändern, Artikel entfernen und zurückholen, und neue Kategorien anlegen. Bei jeder Kategorie stellt er gleich ein, wohin der Bon geht (zum Beispiel Küche oder Schank). Ist die Kassa mit dem Server gekoppelt, kommt jede Änderung auch auf die anderen Geräte des Betriebs und in die Verwaltung im Browser.

Was gleich bleibt: Bereits bonierte Zeilen und gedruckte Bons behalten ihren Preis und Steuersatz. Spielst du später wieder eine Speisekarten-Datei ein, bleiben die Artikel stehen, die am Tablet angelegt wurden.

## 0. Update einspielen

- [ ] Neue Version laden und installieren.
  Die Kassa startet wie vorher. Bons, Artikel und Einstellungen sind noch da.
- [ ] Einstellungen öffnen und ganz nach unten sehen.
  Unten steht "Kassa Version 1.22.0".
- [ ] Als Chef anmelden und oben "Artikel" öffnen.
  Unter der Liste stehen zwei Tasten: "+ Neuer Artikel" und "Kategorie bearbeiten". Links unter den Kategorien steht "+ Kategorie". Rechts unten beim gewählten Artikel steht rot "Artikel entfernen".

## 1. Neuen Artikel anlegen

- [ ] Links eine Kategorie wählen, zum Beispiel Getränke. "+ Neuer Artikel" antippen.
  Rechts steht "Neuer Artikel" mit einem Feld "Name", die Tastatur geht auf.
- [ ] Einen Namen tippen, zum Beispiel "Mango Lassi", dann "Weiter".
  Rechts stehen der Name, darunter "Steuersatz" mit den Tasten 20 %, 10 %, 13 %, 0 % und ein Ziffernblock für den Preis. Vorgewählt ist der Satz, den die meisten Artikel dieser Kategorie haben.
- [ ] Steuersatz wählen, Preis tippen (zum Beispiel 3,50) und "Anlegen".
  Der Artikel steht in der Liste, ist gewählt und "Im Verkauf" ist an.
- [ ] Zur Kassa wechseln.
  Der neue Artikel steht in seiner Kategorie und lässt sich bonieren. Auf dem Bon steht der richtige Steuersatz.
- [ ] Noch einmal "+ Neuer Artikel", Namen tippen, "Weiter", dann "Abbrechen".
  Du bist zurück beim Namen, der Name steht noch da. Noch einmal "Abbrechen": es wurde nichts angelegt.

## 2. Name, Steuersatz und Kategorie ändern

- [ ] Einen Artikel wählen und rechts oben auf seinen Namen (mit dem Stift) tippen.
  Ein Feld mit dem Namen geht auf. Namen ändern und "Speichern". Der neue Name steht in der Liste und an der Kassa.
- [ ] Beim selben Artikel unter "Steuersatz" einen anderen Satz antippen.
  Der Satz wechselt sofort. Ein neu bonierter Artikel bekommt den neuen Satz am Bon.
- [ ] Wenn eine offene Bestellung diesen Artikel schon hat (Restaurant): sie zahlen.
  Die schon bonierte Zeile hat noch den alten Satz.
- [ ] Unter "Kategorie" tippen und eine andere Kategorie wählen.
  Der Artikel verschwindet aus der Liste und steht in der neuen Kategorie.

## 3. Artikel entfernen und zurückholen

- [ ] Einen Artikel wählen und "Artikel entfernen" antippen.
  Unten kommt kurz "… entfernt" mit "Rückgängig". Ein Tipp auf "Rückgängig" holt ihn sofort zurück.
- [ ] Noch einmal entfernen und den Hinweis ablaufen lassen.
  Unter der Liste steht "Entfernter Artikel (1)". Aufklappen zeigt den Artikel mit Preis und der Taste "Zurückholen". An der Kassa ist er weg.
- [ ] "Zurückholen" antippen.
  Er steht wieder in der Liste und an der Kassa.

## 4. Kategorien und wohin der Bon geht

Zuerst in den Einstellungen unter "Küche" nachsehen, welche Stellen es gibt (zum Beispiel Küche und Schank). Nur diese Stellen stehen dann bei "Bon geht an".

- [ ] Links "+ Kategorie" antippen.
  Ein Blatt "Neue Kategorie" mit Name und "Bon geht an" geht auf.
- [ ] Namen tippen (zum Beispiel "Cocktails"), bei "Bon geht an" die Schank wählen und "Speichern".
  Die Kategorie steht links in der Liste und ist gewählt, noch ohne Artikel.
- [ ] Einen Artikel in dieser Kategorie anlegen, an der Kassa bonieren und senden.
  Der Zettel kommt an der Schank, nicht in der Küche.
- [ ] Eine Kategorie mit Essen wählen, "Kategorie bearbeiten", "Bon geht an": Küche.
  Ein Artikel daraus geht nach dem Senden an die Küche.
- [ ] Bei einer Kategorie "Kein Zettel" wählen.
  Artikel daraus drucken keinen Zettel.
- [ ] "Kategorie bearbeiten" bei einer Kategorie, in der noch Artikel stehen.
  "Kategorie entfernen" ist grau, darunter steht, wie viele Artikel noch drin sind.
- [ ] Alle Artikel einer neuen Kategorie entfernen, dann "Kategorie bearbeiten" und "Kategorie entfernen".
  Unten kommt "… entfernt" mit "Rückgängig". Ohne Rückgängig ist die Kategorie weg.

## 5. Mit dem Server (nur wenn das Tablet gekoppelt ist)

- [ ] Einen Artikel anlegen, kurz warten, dann in der Verwaltung im Browser die Artikel des Betriebs ansehen.
  Der neue Artikel steht dort mit Preis.
- [ ] Hat der Betrieb ein zweites Gerät: dort "Artikel" öffnen.
  Neuer Artikel, neue Kategorie und ein geänderter Steuersatz sind nach kurzer Zeit auch dort.
- [ ] Tablet kurz ohne WLAN, einen Artikel anlegen, WLAN wieder an.
  Unter Einstellungen › Server ist "noch zu senden" nach kurzer Zeit wieder 0.

## 6. Speisekarten-Datei (nur wenn du sie einspielst)

- [ ] Nach den Punkten oben die Speisekarten-Datei des Betriebs wieder einspielen.
  Die am Tablet angelegten Artikel und Kategorien sind noch da. Artikel aus der Datei bekommen die Werte aus der Datei.

## Bekannt und nicht in dieser Version

- Auswahl und Extras (zum Beispiel "ohne Gurken") lassen sich am Tablet noch nicht anlegen.
- Die Reihenfolge der Artikel und Kategorien lässt sich noch nicht verschieben, neue kommen ans Ende.
- Im Browser kann man Artikel noch nicht anlegen, nur ansehen und Preis, Verkauf und Favorit ändern.
- 4,9 % gibt es als Steuersatz nicht. Er gilt laut WKO nicht für Gastronomie.
