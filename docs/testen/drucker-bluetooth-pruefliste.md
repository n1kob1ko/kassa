# Prüfliste 1.20.2: Schnitt und Küchenbon über Bluetooth

Neu in 1.20.2 (Build 24). Datenbank und Server bleiben gleich.

Vorher:

- Kein Zettel wurde geschnitten. Die Kassa schickte den Schnittbefehl
  GS V 66 ("bis zum Messer vorschieben, dann schneiden"); manche Drucker
  kennen ihn nicht und lassen ihn aus.
- Über Bluetooth kam der Küchenbon als Zeichensalat: die Kassa schickte das
  ganze Bild auf einmal und trennte die Verbindung 0,3 Sekunden danach,
  höchstens nach 5 Sekunden. Günstige Drucker verlieren dabei Bytes und
  drucken den Rest des Bildes als Zeichen.

Jetzt:

- Schnitt mit GS V 0 (voller Schnitt), den fast jeder Bondrucker kennt,
  davor 2 Zeilen mehr Vorschub, damit das Ende des Zettels am Messer vorbei
  ist.
- Über Bluetooth gehen die Daten in Stücken zu 512 Bytes hinaus, höchstens
  20 KB pro Sekunde. Die Verbindung bleibt offen, bis alles drüben ist
  (beim Küchenbon bis zu 20 Sekunden statt 5).
- USB und Netzwerk schicken wie bisher, nur der Schnittbefehl ist neu.

## A. Schnitt

1. **Einstellungen**, Karte "Geräte an dieser Kassa", **Testdruck**.
2. Der Zettel kommt ganz heraus und wird am Ende **abgeschnitten**.
3. Die letzte Zeile ("ä ö ü ß € sind lesbar") ist ganz zu sehen, der Schnitt
   geht nicht durch die Schrift.
4. Einen echten Bon kassieren: auch er wird abgeschnitten, unten mit
   QR-Code.

## B. Küchenbon über Bluetooth

1. **Einstellungen**, Küche, Sprache **Türkisch**, **Probe drucken**.
2. Oben kommt der schwarze Balken mit **DENEME** in weißer Schrift, ganz.
3. Darunter Überschrift, Nummer und die Artikel als saubere Schrift, kein
   Zeichensalat.
4. Am Ende wird der Zettel abgeschnitten.
5. Dasselbe auf Deutsch (Balken **PROBE**) und, wenn gewünscht, auf
   Chinesisch und Arabisch.
6. Notiere grob, wie lange der Küchenbon braucht. Erwartet: wenige Sekunden.
   Ein sehr langer Küchenbon (40 Zeilen) darf bis etwa 10 Sekunden brauchen.

## C. Wenn es noch nicht geht

- Wird weiter nicht geschnitten: Foto vom Ende des Zettels, und Marke und
  Modell des Druckers (steht unten oder hinten drauf).
- Kommt weiter Zeichensalat: Foto, und ob die Kassa eine Meldung zeigt
  ("Drucker nicht bereit. Er antwortet nicht.").
