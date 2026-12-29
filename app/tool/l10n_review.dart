// Schreibt die Listen zum Gegenlesen der Übersetzungen. Aufruf aus `app/`:
// dart run tool/l10n_review.dart
//
// Liest die ARB-Dateien aus lib/l10n/ und schreibt je Sprache (en, zh, tr,
// ar, sr, hr, hi) eine Datei nach docs/uebersetzungen/: eine Tabelle "Deutsch |
// Übersetzung | Wo" in der Reihenfolge der deutschen Datei, gegliedert nach
// Bereichen, und am Ende den Abschnitt "Unsicher". Läuft ohne Flutter und
// schreibt bei jedem Lauf dieselben Bytes (ein Test prüft, dass die Dateien
// aktuell sind).

import 'dart:convert';
import 'dart:io';

final arbDir = Directory('lib/l10n');
final reviewDir = Directory('../docs/uebersetzungen');

/// Die Sprachen der Listen, in dieser Reihenfolge, mit ihrem deutschen Namen.
const reviewLanguages = {
  'en': 'Englisch',
  'zh': 'Chinesisch',
  'tr': 'Türkisch',
  'ar': 'Arabisch',
  'sr': 'Serbisch',
  'hr': 'Kroatisch',
  'hi': 'Hindi',
};

/// Bereich der Kassa nach dem Vorsatz des Schlüssels ("closeStillOpen" ->
/// Abschluss).
const _areas = {
  'language': 'Sprache',
  'login': 'Anmeldung',
  'shell': 'Kopfleiste und Reiter',
  'ui': 'Allgemein',
  'date': 'Datum',
  'outage': 'Hinweis zur Signatur',
  'kassa': 'Kassa',
  'card': 'Kartenzahlung',
  'print': 'Meldungen des Druckers',
  'unclear': 'Unklare Kartenzahlung',
  'bons': 'Bons',
  'items': 'Artikel',
  'overview': 'Übersicht',
  'close': 'Abschluss',
  'settings': 'Einstellungen',
  'kitchen': 'Küchenbon',
  'tables': 'Tische',
  'station': 'Stationen',
  'course': 'Gänge',
  'sold': 'Ausverkauft',
  'order': 'Bestellung',
  'room': 'Räume',
  'plan': 'Tischplan',
  'allergen': 'Allergene',
  'hand': 'Tisch übergeben',
  'staff': 'Mitarbeiter',
  'settlement': 'Abrechnung',
  'setup': 'Einrichtung',
  'handheld': 'Handgerät',
  'link': 'Verbindung zur Kassa',
};

/// Stellen, bei denen die Übersetzung unsicher ist, je Sprache: Schlüssel
/// und warum. Der jetzige Text kommt beim Schreiben aus der ARB-Datei.
const _unsure = <String, Map<String, String>>{
  'en': {
    'orderSplitRow':
        'Satz für den Bildschirmleser je Zeile beim Aufteilen (abgeleitet): '
        '"1 times Huhn Bowl, XXL, 11,90 euros, At the table, tap moves to This '
        'bill". Der Betrag steht mit Komma, wie auf dem Bildschirm. Passt '
        '"times" und "tap moves to"?',
    'kassaStillMissing':
        'Neu "Remaining" (vorher "Still due"). Steht, wenn zu wenig Bargeld '
        'gegeben wurde, vor dem fehlenden Betrag.',
    'kassaPaidExact':
        'Neu "Exact amount" (vorher "Paid exact"). Steht bei "Verkauf fertig", '
        'wenn kein Rückgeld bleibt.',
    'shellTabKassa': 'Der Reiter "Kassa" heißt "Register". Passt das?',
    'tablesInstantSale':
        'Taste über den Tischen für einen Verkauf ohne Tisch. "Quick sale" '
        'oder besser "Direct sale"?',
    'orderCancelConfirm':
        'Taste im Blatt "Stornieren" einer Bestellung. "Cancel" (nach der '
        'Wortliste) heißt auch "Abbrechen". Besser "Cancel items" oder '
        '"Void"?',
    'orderSplitBill':
        'Rechte Spalte beim Aufteilen ("Diese Rechnung"). "This bill", '
        'obwohl der Bon sonst "Receipt" heißt. Passt das?',
    'orderPayNextBill':
        'Taste nach dem Bezahlen, wenn am Tisch noch etwas offen ist '
        '("Nächste Rechnung"): "Next bill", wie "This bill" beim Aufteilen. '
        'Passt das?',
    'orderInterimNotRecorded':
        'Im Blatt "Mehr": die Zwischenrechnung ist gedruckt, aber nicht im '
        'Protokoll der Bestellung vermerkt. "not in the log": klar genug?',
    'bonsLogClosed':
        'Eintrag im Protokoll einer Bestellung, wenn sie zu Ende ist ("Zu '
        'Ende"): "Closed". Passt das, oder besser "Finished"?',
    'kitchenCourseHold':
        'Dicke Überschrift am Zettel über den Zeilen eines wartenden Gangs: '
        '"COURSE 2: HOLD". Passt "HOLD" in einer Küche, oder besser "WAIT"?',
    'kitchenCall':
        'Großes Wort auf dem Zettel, wenn ein Gang abgerufen wird: "FIRE". '
        'Verstehen Köche das so?',
    'kitchenStationSchank':
        'Station "Schank" (Ausschank für Getränke): "DRINKS COUNTER". Passt '
        'das?',
    'stationSchank': 'Name der Station "Schank" (Ausschank) in Hinweisen: "Drinks counter". Passt das?',
    'stationCold': 'Name der Station "Kalte Küche" in Hinweisen: "Cold kitchen". Passt das?',
    'stationAdd': 'Taste "Weitere Station": "Another station". Oder lieber "Add station"?',
    'stationPrints': 'Überschrift "Druckt" über "Am Bondrucker" und "Eigener Drucker": "Prints". Passt das?',
    'stationCategories': 'Überschrift der Kategorien mit Stationen: "Station per category". Passt das?',
    'courseNext': 'Taste "Nächster Gang": "Next course". Passt das?',
    'courseCall': 'Große Taste "2. Gang abrufen": "Fire course 2". Verstehen Kellner "fire" so?',
    'courseCalledLog': 'Satz im Protokoll: "Course 2 fired" (nicht in der Wortliste, aus der Wortliste abgeleitet). Passt das?',
    'courseCallFailed': 'Satz unter der Taste, wenn der Abruf nicht gespeichert wurde: "The call was not saved. Please try again." (nicht in der Wortliste). Passt das?',
    'courseWaitingMark': 'Marke an einer bestellten Zeile, deren Gang noch nicht abgerufen ist: "on hold · Course 2". Wie "Course 2 on hold" der Wortliste.',
    'orderCancelAllNew': 'Zweiter Satz der Rückfrage "Alles Offene stornieren", wenn es Zeilen unter "Neu" gibt (nicht in der Wortliste, abgeleitet): "1 line under New is dropped too: 1 × Cola." Bitte jede Form lesen.',
    'soldOutLockToday': 'Schalter im Blatt "Stornieren" unter dem Grund "Ist aus" (sperrt den Artikel für heute): "Block for today" (nicht in der Wortliste, abgeleitet). Passt das?',
    'soldOutCloseHint': 'Satz im Abschluss vor "Jetzt abschließen": "1 item is sold out today and back tomorrow." / "2 items are sold out today and back tomorrow." (nicht in der Wortliste, abgeleitet). Bitte jede Form lesen.',
    'soldOutLockFailed': 'Hinweis nach einem Storno mit "Für heute sperren", wenn das Sperren scheitert: "Cancelled. The item is not blocked." (nicht in der Wortliste, abgeleitet). Passt das?',
    'openOrdersNotice': 'Hinweis im Imbiss über dem Bon: "{count} order is open" / "{count} orders are open" (abgeleitet). Passt das?',
    'openOrdersOpen': 'Taste im Hinweis über dem Bon im Imbiss: "Open" (abgeleitet). Passt das?',
    'openOrdersBack': 'Taste oben in der Übersicht der offenen Bestellungen im Imbiss: "Back to register" (abgeleitet; "Kassa" heißt in der Leiste "Register"). Passt das?',
    'orderDoneToast': 'Satz, wenn eine Bestellung zu Ende ist, ohne dass jemand zahlt: "Table 2 is done." (abgeleitet). Passt das?',
    'roomEmptyHint': 'Satz in der Karte "Räume", solange es keinen Raum gibt (nicht in der Wortliste, abgeleitet). Passt das?',
    'roomRemoveQuestion': 'Rückfrage vor "Raum entfernen" (nicht in der Wortliste, abgeleitet): Name des Raums in der Bediensprache, Passt das?',
    'roomRemoveBlocked': 'Satz statt der Rückfrage, wenn im Raum eine Bestellung offen ist (nicht in der Wortliste, nach "stationRemoveBlocked" abgeleitet). Passt das?',
    'roomTabBusy': 'Satz für Vorlese-Hilfen auf der Taste eines Raums (nicht in der Wortliste, abgeleitet): "Gastgarten, 2 Tische besetzt". Passt "besetzt" und die Mehrzahl?',
    'roomTablesHint': 'Satz in der Karte "Tische", solange es Räume gibt, statt der Zahl der Tische (nicht in der Wortliste, abgeleitet). Passt das?',
    'planArrangeHint': 'Satz oben beim Anordnen des Tischplans (nicht in der Wortliste, abgeleitet): "Tisch antippen, dann den Platz antippen." Passt das?',
    'planNoSpace': 'Kurzer Satz beim Anordnen, wenn der Tisch an der Stelle nicht passt (nicht in der Wortliste, abgeleitet): "Hier ist kein Platz." Passt das?',
    'planShapeSquare': 'Name der Form eines Tischs im Plan, ein Feld, eckig (nicht in der Wortliste): "Quadrat". Passt das?',
    'planShapeRound': 'Name der Form eines Tischs im Plan, ein Feld, rund (nicht in der Wortliste): "Rund". Passt das?',
    'planShapeWide': 'Name der Form eines Tischs im Plan, zwei Felder breit (nicht in der Wortliste): "Quer". Passt das?',
    'planShapeTall': 'Name der Form eines Tischs im Plan, zwei Felder hoch (nicht in der Wortliste): "Hoch". Passt das?',
    'planSelected': 'Wort für Vorlese-Hilfen auf dem gewählten Tisch beim Anordnen (nicht in der Wortliste): "gewählt". Passt das?',
    'planCell': 'Text für Vorlese-Hilfen auf einem freien Feld beim Anordnen (nicht in der Wortliste, abgeleitet): "Spalte 4, Reihe 3". Passt das?',
    'allergenSave': 'Taste unten im Blatt der Allergene (nicht in der Wortliste): "Speichern". Passt das Wort?',
    'allergenSaveNone': 'Taste unten im Blatt der Allergene, wenn kein Schalter an ist (nicht in der Wortliste, abgeleitet): "Speichern: keine Allergene". Passt das?',
    'allergenReset': 'Umrandete Taste im Blatt der Allergene (nicht in der Wortliste, abgeleitet): "Wieder auf nicht erfasst". Passt das?',
    'allergenResetQuestion': 'Rückfrage im Blatt der Allergene nach "Wieder auf nicht erfasst" (nicht in der Wortliste, abgeleitet): "Die erfassten Allergene löschen? Der Artikel steht dann wieder auf Nicht erfasst." Passt das?',
    'allergenPrinted': 'Kurzer Hinweis nach dem Druck der Allergenliste (nicht in der Wortliste, abgeleitet): "Allergenliste gedruckt." Passt das?',
    'allergenNameA': 'Name des Allergens A (Glutenhaltiges Getreide) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameB': 'Name des Allergens B (Krebstiere) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameC': 'Name des Allergens C (Ei) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameD': 'Name des Allergens D (Fisch) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameE': 'Name des Allergens E (Erdnuss) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameF': 'Name des Allergens F (Soja) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameG': 'Name des Allergens G (Milch oder Laktose) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameH': 'Name des Allergens H (Schalenfrüchte) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameL': 'Name des Allergens L (Sellerie) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameM': 'Name des Allergens M (Senf) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameN': 'Name des Allergens N (Sesam) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameO': 'Name des Allergens O (Sulfite) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameP': 'Name des Allergens P (Lupinen) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameR': 'Name des Allergens R (Weichtiere) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenSoldOutNone': 'Satz im Blatt nach einem langen Tipp auf einen Artikel (nicht in der Wortliste, abgeleitet): "Keine der 14 Hauptallergene (laut Speisekarte)". Passt das?',
    'allergenSoldOutUnknown': 'Satz im Blatt nach einem langen Tipp auf einen Artikel (nicht in der Wortliste, abgeleitet aus "Allergene" und "Nicht erfasst"): "Allergene nicht erfasst". Passt das?',
    'staffCardAccessOwn': 'Taste in der Karte "Mitarbeiter" (nicht in der Wortliste, abgeleitet): "Only the person in charge". Passt das?',
    'staffCardTipPayout': 'Schalter in der Karte "Mitarbeiter" (aus "Trinkgeld über Karte" der Wortliste abgeleitet): "Card tips are paid out in cash". Passt das?',
    'stationPrinterSearch': 'Taste "Drucker suchen" in der Auswahl des Druckers einer Station (nicht in der Wortliste, abgeleitet): "Search for printers". Passt das?',
    'settlementTotal': 'Zeile "Zusammen" im Blatt "Abrechnung" (nicht in der Wortliste, abgeleitet): "Total". Passt das?',
    'settlementOpenTables': 'Zahl in der Zeile "Noch offen" (nicht in der Wortliste, abgeleitet): "3 Tische". Bitte jede Form lesen: "{count, plural, one{1 table} other{{count} tables}}". Passt das?',
    'settlementTipOwed': 'Satz unter "Bar abzugeben" (nicht in der Wortliste, abgeleitet): "Du bekommst noch 3,20 € Trinkgeld.": "You still get {amount} in tips.". Passt das?',
    'settlementTipOwedFor': 'Satz unter "Bar abzugeben" beim Chef (nicht in der Wortliste, abgeleitet): "Anna bekommt noch 3,20 € Trinkgeld.": "{name} still gets {amount} in tips.". Passt das?',
    'settlementStaffToday': 'Titel der Karte im Abschluss (nicht in der Wortliste, aus "Mitarbeiter" abgeleitet): "Staff today". Passt das?',
    'settlementPrinted': 'Kurzer Hinweis nach dem Druck der Abrechnung (nicht in der Wortliste, aus "Abrechnung" abgeleitet): "Abrechnung gedruckt.": "Settlement printed.". Passt das?',
    'handOverAllDone': 'Hinweis nach "Alle übergeben" (nicht in der Wortliste, nach "handOverDone" gebaut): "3 Tische gehören jetzt Chef." Bitte jede Form lesen: "{count, plural, one{1 table now belongs} other{{count} tables now belong}} to {to}.". Passt das?',
    'handOverAllSkipped': 'Zusatz nach "Alle übergeben" (nicht in der Wortliste, abgeleitet): "1 nicht: Kartenzahlung offen.": "{n} not handed over: card payment pending.". Passt das?',
    'settingsAccessAll': 'Taste "Alle" in der Karte "Mitarbeiter" (wer darf einen besetzten Tisch öffnen): hier steht der alte Text der Einstellungen "Everyone", die Wortliste nennt für "Alle" aber "All". Soll die Taste "All" heißen? Der alte Schlüssel bleibt, er steht auch an anderen Stellen der Einstellungen.',
    'handheldCameraDenied': 'Satz, wenn die App die Kamera nicht verwenden darf; "Kassa" ist der Name der App: "Kassa is not allowed to use the camera.". Passt das?',
    'handheldScanAgain': 'Taste "Noch einmal scannen" (nicht in der Wortliste; wie "Neu scannen"): "Scan again". Passt das?',
    'handheldCardHelp': 'Satz oben in der Karte "Handgeräte" (nicht in der Wortliste): "Kellner bestellen am Tisch mit einem Telefon. Die Kassa muss an sein.": "Waiters order at the table with a phone. The register must stay on.". Passt das?',
    'handheldPairHint': 'Satz im Blatt mit dem QR-Code; "Kassa" ist der Name der App am Handgerät: "On the handheld, open Kassa, tap “Connect as handheld” and scan this code.". Passt das?',
    'handheldPinPaused': 'Hinweis am Handgerät nach fünf falschen PINs, zählt herunter (nicht in der Wortliste, abgeleitet): "Too many wrong PINs. 60 seconds left." Bitte jede Form lesen. Passt das?',
    'handheldCounterNew': 'Breite Taste mit Plus unter den Tischen am Handgerät, "+ Bestellung an der Theke" (nicht in der Wortliste, abgeleitet): "Order at the counter". Passt das?',
    'handheldTabOrdered': 'Reiter in der Bestellung am Handgerät, "Bestellt (4)" (abgeleitet von "Bestellt"): "Ordered (4)". Passt das als Reiter?',
    'handheldPlaced': 'Kurzer Satz nach "Bestellen" über den Tischen, "Tisch 5: bestellt." (nicht in der Wortliste): "Table 5: ordered.". Passt das?',
    'handheldRefusedMenuChanged': 'Satz, wenn die Kassa "Bestellen" wegen einer geänderten Speisekarte ablehnt (nicht in der Wortliste): "The menu has changed. Please check and send the order again.". Passt das?',
    'handheldRefusedChanged': 'Satz "Der Tisch hat sich geändert." (auch für eine Bestellung an der Theke; nicht in der Wortliste): "The table has changed.". Passt das?',
    'handheldNoAnswer': 'Satz am Handgerät, wenn ein Auftrag ohne Antwort blieb und die Kassa ihn nicht kennt (nicht in der Wortliste): "No answer from the register. The screen shows what applies.". Passt das?',
    'handheldInterimSent': 'Hinweis nach "Zwischenrechnung" am Handgerät (nicht in der Wortliste): "Interim bill for Table 5 is printing at the register.". Passt das?',
    'handheldStaleAt': 'Zeile im roten Balken ohne Verbindung, "Stand von 19:42" (nicht in der Wortliste): "As of 19:42". Passt das?',
    'handheldPlaceWaiting': 'Gesperrte Taste "Bestellen" ohne Verbindung (nicht in der Wortliste): "Not in the kitchen yet. Waiting for the register …". Passt das?',
    'handheldInDoubt': 'Satz, wenn "Bestellen" ohne Antwort blieb (nicht in der Wortliste): "Whether the order arrived will show as soon as the register answers.". Passt das?',
    'handheldNotPlacedYet': 'Hinweis nach dem Klären, "Tisch 5 ist noch nicht bestellt. Bitte noch einmal auf Bestellen tippen." (nicht in der Wortliste; die Taste heißt "Send order"): "Table 5 is not ordered yet. Please tap Send order again.". Passt das?',
    'handheldNotFound': 'Zweiter Satz nach "Register not found." (nicht in der Wortliste): "Is the register on and on the same Wi-Fi?". Passt das?',
    'handheldRemoved': 'Satz, wenn das Handgerät an der Kassa entfernt wurde (nicht in der Wortliste): "This handheld is no longer signed in at the register.". Passt "signed in" für "angemeldet"?',
    'handheldSignInAgain': 'Hinweis an der PIN, wenn die Kassa die Anmeldung beendet hat (nicht in der Wortliste, wie "Log out"): "Please log in again.". Passt das?',
    'handheldCheckIfPlaced': 'Hinweis nach dem Klären eines alten "Bestellen" (älter als sechs Stunden), wenn die Kassa den Auftrag nicht mehr kennt, "Bitte an der Kassa nachsehen, ob Tisch 5 bestellt ist." (nicht in der Wortliste): "Please check at the register whether Table 5 is ordered.". Passt das?',
    'handheldCardListenError': 'Rote Zeile in der Karte "Handgeräte", wenn die Kassa im WLAN nicht lauschen kann (nicht in der Wortliste): "The register cannot listen on the Wi-Fi. Handhelds are not connecting right now.". Passt "listen" für "lauschen"?',
    'handheldPayOpen': 'Zeile über "Zahlen" am Handgerät, "Offen · 61,00 €" (nicht in der Wortliste): "Open". Passt "Open" für den offenen Betrag, oder besser "Due"?',
    'handheldSplitCount': 'Zahl am Ende einer Zeile beim getrennten Zahlen am Handgerät, "2 von 3" (nicht in der Wortliste): "2 of 3". Passt das?',
    'handheldSplitSum': 'Zeile über "Weiter" beim getrennten Zahlen am Handgerät, "Dieser Bon: 2 Stück" (nicht in der Wortliste; "Bon" wie bei "Diese Rechnung" als "bill"): "This bill: 2 items". Passt das?',
    'handheldSplitLess': 'Für den Bildschirmleser an der Zahl "2 von 3" (nicht in der Wortliste): "One item back". Passt das?',
    'handheldPayBooking': 'Haupttaste bei "Bar" am Handgerät, solange die Zahlung unterwegs ist, "Wird gebucht …" (Wortliste): "Booking …". Passt das?',
    'handheldPayWaiting': 'Gesperrte Haupttaste bei "Bar" am Handgerät ohne Verbindung, "Warte auf die Kassa …" (nicht in der Wortliste; wie der zweite Teil von "Noch nicht in der Küche. Warte auf die Kassa …"): "Waiting for the register …". Passt das?',
    'handheldCardAtRegister': 'Kleiner Satz über der Haupttaste bei "Bar" am Handgerät, "Karte bitte an der Kassa." (Wortliste): "Card at the register, please.". Passt das?',
    'handheldPaidPrinting': 'Satz auf "Bezahlt" am Handgerät, "Der Bon wird an der Kassa gedruckt." (Wortliste): "The receipt is printing at the register.". Passt das?',
    'handheldPaidOfflinePrinting': 'Satz auf "Bezahlt" am Handgerät, wenn der Code nach fünf Sekunden nicht kam, "Kein Internet. Der Bon wird an der Kassa gedruckt." (nicht in der Wortliste; zweiter Satz aus der Wortliste): "No internet. The receipt is printing at the register.". Passt das?',
    'handheldPaidScan': 'Satz unter dem QR-Code auf "Bezahlt" am Handgerät, "Der Gast scannt den Code." (nicht in der Wortliste): "The guest scans the code.". Passt das?',
    'handheldPaidTitle': 'Kopf von "Bezahlt" am Handgerät, "Tisch 5 · Bon 1042" (nicht in der Wortliste; "Bon" wie bei den anderen Sätzen zum Beleg am Handgerät): "{name} · Receipt {number}". Passt das?',
    'handheldPaidDone': 'Kurzer Satz über den Tischen am Handgerät nach "Fertig", "Tisch 5: bezahlt." (nicht in der Wortliste; "bezahlt" wie "Bezahlt" der Wortliste): "{name}: paid.". Passt das?',
    'handheldPayInDoubt': 'Satz über dem Balken der Bestellung am Handgerät, wenn "Abschließen" auf "Bar" ohne Antwort blieb, "Ob die Zahlung gebucht ist, zeigt sich, sobald die Kassa antwortet." (nicht in der Wortliste; gebaut wie der Satz zum "Bestellen" ohne Antwort): "Whether the payment was booked will show as soon as the register answers.". Passt das?',
    'handheldPayLineSent': 'Zeile über den Tischen am Handgerät, "Tisch 5: Ob die Zahlung gebucht ist, …" (nicht in der Wortliste; wie der Satz über dem Balken, mit dem Tisch davor): "{name}: Whether the payment was booked will show as soon as the register answers.". Passt das?',
    'handheldPayLinePaid': 'Zeile über den Tischen am Handgerät, "Tisch 5: bezahlt. Rückgeld 1,60 €" (nicht in der Wortliste; "bezahlt" und "Rückgeld" wie an der Kassa): "{name}: paid. Change {change}". Passt das?',
    'handheldPayLineNotPaid': 'Zeile über den Tischen am Handgerät, "Tisch 5 ist noch nicht bezahlt. Bitte noch einmal abschließen." (nicht in der Wortliste; die Taste heißt wie an der Kassa "Abschließen"): "{name} is not paid yet. Please tap Complete again.". Passt das?',
    'handheldPayLineCheck': 'Zeile über den Tischen am Handgerät, wenn eine Zahlung älter als sechs Stunden ist und die Kassa sie nicht mehr kennt, "Bitte an der Kassa nachsehen, ob Tisch 5 bezahlt ist." (nicht in der Wortliste; gebaut wie der Satz zum "Bestellen"): "Please check at the register whether {name} is paid.". Passt das?',
    'handheldPayLineShow': 'Taste in der Zeile "Tisch 5: bezahlt. …", "Beleg zeigen" (Wortliste): "Show receipt". Passt das?',
    'handheldPayLineOk': 'Taste in der Zeile "… ist noch nicht bezahlt." am Handgerät, "Verstanden" (nicht in der Wortliste): "Got it". Passt das?',
    'handheldPayLineMore': 'Taste unter drei Zeilen über den Tischen am Handgerät, "+ 2 weitere" (nicht in der Wortliste; Mehrzahl): "{count, plural, other{+ {count} more}}". Passt das?',
    'handheldSettlementReload': 'Taste unten in "Meine Abrechnung" am Handgerät, "Neu laden" (Wortliste): "Reload". Passt das?',
    'handheldSettlementNoAnswer': 'Satz in "Meine Abrechnung" am Handgerät, wenn die Kassa nicht antwortet, "Keine Antwort von der Kassa." (nicht in der Wortliste; erster Satz von "Keine Antwort von der Kassa. Der Stand zeigt, was gilt."): "No answer from the register.". Passt das?',
    'handheldSettlementPrinting': 'Satz in "Meine Abrechnung" am Handgerät nach "Drucken", "Die Abrechnung wird an der Kassa gedruckt." (nicht in der Wortliste; gebaut wie "Der Bon wird an der Kassa gedruckt.", "Abrechnung" wie "Meine Abrechnung"): "The settlement is printing at the register.". Passt das?',
    'handheldPaidPrintAtRegister': 'Satz auf "Bezahlt" am Handgerät, wenn der Code nicht kam und der Druck nicht verlangt werden konnte (keine Verbindung oder Absage der Kassa), "Bitte den Bon an der Kassa drucken." (nicht in der Wortliste; gebaut wie "Bitte an der Kassa kassieren."): "Please print the receipt at the register.". Passt das?',
    'handheldPayNotStored': 'Satz bei "Bar" am Handgerät, wenn sein eigener Speicher die Zahlung nicht festhalten kann, "Das Handgerät konnte die Zahlung nicht festhalten. Bitte an der Kassa kassieren." (nicht in der Wortliste; zweiter Satz aus der Wortliste): "This handheld could not save the payment. Please take payment at the register.". Passt das?',
    'tablesHandheldReceiptMissing': 'Zeile über den Tischen an der Kassa, "Bon 1042 für Tisch 5 vom Handgerät ist nicht gedruckt." (nicht in der Wortliste; "Bon" wie überall): "Receipt {number} for {name} from a handheld is not printed.". Passt das, auch die Stelle von {name} und {number}?',
    'tablesHandheldReceiptMissingPlain': 'Wie die Zeile davor, ohne Tisch, "Bon 1042 vom Handgerät ist nicht gedruckt." (nicht in der Wortliste): "Receipt {number} from a handheld is not printed.". Passt das?',
  },
  'zh': {
    'orderSplitRow':
        'Satz für den Bildschirmleser je Zeile beim Aufteilen (abgeleitet): '
        '"1份Huhn Bowl，XXL，11,90欧元，桌上，点按移到本张账单". Passt das, '
        'auch "份" als Maß für jedes Gericht und Getränk?',
    'closeStillOpen':
        'Steht bei "Wechselgeld am Morgen" und "Gezählt", solange noch nichts '
        'eingetragen ist. Vorschlag war "未结"; "待定" ist geblieben, weil es '
        'zu beiden Zeilen passt. Bitte entscheiden.',
    'closeSaveCashIn': 'Neu "确认存入" (vorher "保存存入"). Taste.',
    'closeSaveCashOut': 'Neu "确认取出" (vorher "保存取出"). Taste.',
    'bonsNumberShort': 'Bon-Nummer in der Liste, zum Beispiel "128 号".',
    'bonsVoidOf': 'Neu "作废 128 号小票" (vorher "作废小票号 128"). Steht am Storno-Bon.',
    'kitchenVoided':
        'Neu "作废" (vorher "取消", das auch "Abbrechen" heißt). Überschrift '
        'STORNO am Küchenbon, wie "作废" bei "Stornieren".',
    'orderCancelConfirm':
        'Stornieren in der Bestellung heißt nach der Wortliste "取消" (auch '
        'Überschrift "orderCancelTitle"); der Küchenbon sagt "作废". Passt '
        '"取消" hier, oder überall "作废"?',
    'orderSplitTitle':
        'Überschrift beim Aufteilen ist "分开付", wie die Taste "Getrennt" '
        '(Wortliste). Klingt das als Überschrift gut, oder besser "分单结账"?',
    'orderPayDone':
        'Taste "Fertig" nach dem Bezahlen einer Bestellung ist "完成". Die '
        'Taste "Abschließen" im Blatt "Bar" heißt auch "完成" '
        '(kassaFinish). Die beiden stehen nie zugleich da. Stört das?',
    'dateMonthNovember':
        'Monate jetzt mit Ziffern ("11月", "11月17日", "2026年11月") statt '
        '"十一月". Gilt für alle zwölf Monate.',
    'orderNothingOpen':
        'Kurzer Satz unter einer gesperrten Taste im Blatt "Mehr", wenn an '
        'der Bestellung nichts bestellt ist: "没有未结项目", mit "未结" wie '
        'sonst für "offen". Passt das?',
    'bonsTabReceipts':
        'Reiter oben in "Bons" (neben "订单"): kurz "小票", der Titel des '
        'Bereichs heißt sonst "小票记录". Passt das?',
    'kitchenCourseHold':
        'Dicke Überschrift am Zettel über den Zeilen eines wartenden Gangs: '
        '"第2道：等叫". Ist "等叫" in der Küche üblich?',
    'kitchenCall':
        'Großes Wort auf dem Zettel, wenn ein Gang abgerufen wird: "起菜". '
        'Ist das in der Küche üblich?',
    'kitchenStationSchank':
        'Station "Schank" (Ausschank für Getränke): "酒水台". Passt das?',
    'stationSchank':
        'Name der Station "Schank" (Ausschank) in Hinweisen: "酒水台". Passt das?',
    'stationCold':
        'Name der Station "Kalte Küche" in Hinweisen: "冷菜". Passt das?',
    'stationAdd': 'Taste "Weitere Station": "再加一个档口". Passt das?',
    'stationPrints': 'Überschrift "Druckt" über "Am Bondrucker" und "Eigener Drucker": "打印". Passt das?',
    'stationOwnPrinter': 'Taste "Eigener Drucker" (eine Station druckt an einem eigenen Gerät): "独立打印机". Passt das?',
    'stationCategories':
        'Überschrift der Kategorien mit Stationen: "各分类的档口". Passt das?',
    'courseSetting': 'Schalter "Gänge" (Vorspeise, Hauptspeise nacheinander): "分道上菜". Verstehen Kellner das so?',
    'courseNext': 'Taste "Nächster Gang": "下一道". Passt das?',
    'courseCall': 'Große Taste "2. Gang abrufen": "起第2道" (Wortliste). Verstehen Kellner "起" als Abruf?',
    'courseCalledLog': 'Satz im Protokoll: "第2道已起" (nicht in der Wortliste, aus der Wortliste abgeleitet). Passt das?',
    'courseCallFailed': 'Satz unter der Taste, wenn der Abruf nicht gespeichert wurde: "起菜未保存，请再试一次。" (nicht in der Wortliste). Passt das?',
    'courseWaitingMark': 'Marke an einer bestellten Zeile, deren Gang noch nicht abgerufen ist: "等叫 · 第2道" (Wortliste: "第2道等叫").',
    'orderCancelAllNew': 'Zweiter Satz der Rückfrage "Alles Offene stornieren", wenn es Zeilen unter "Neu" gibt (nicht in der Wortliste, abgeleitet): "“新增”下的 1 行也会一并移除：1 × Cola。" Bitte jede Form lesen.',
    'soldOutLockToday': 'Schalter im Blatt "Stornieren" unter dem Grund "Ist aus" (sperrt den Artikel für heute): "今日停售" (nicht in der Wortliste, abgeleitet). Passt das?',
    'soldOutCloseHint': 'Satz im Abschluss vor "Jetzt abschließen": "今天有 2 件商品售罄，明天恢复供应。" (nicht in der Wortliste, abgeleitet). Bitte jede Form lesen.',
    'soldOutLockFailed': 'Hinweis nach einem Storno mit "Für heute sperren", wenn das Sperren scheitert: "已取消，该商品未停售。" (nicht in der Wortliste, abgeleitet). Passt das?',
    'openOrdersNotice': 'Hinweis im Imbiss über dem Bon: "{count} 个订单未结" (abgeleitet). Passt das?',
    'openOrdersOpen': 'Taste im Hinweis über dem Bon im Imbiss: "打开" (abgeleitet). Passt das?',
    'openOrdersBack': 'Taste oben in der Übersicht der offenen Bestellungen im Imbiss: "返回收银" (abgeleitet; "Kassa" heißt in der Leiste "收银"). Passt das?',
    'orderDoneToast': 'Satz, wenn eine Bestellung zu Ende ist, ohne dass jemand zahlt: "桌台 2 已完成。" (abgeleitet). Passt das?',
    'roomEmptyHint': 'Satz in der Karte "Räume", solange es keinen Raum gibt (nicht in der Wortliste, abgeleitet). Passt das?',
    'roomRemoveQuestion': 'Rückfrage vor "Raum entfernen" (nicht in der Wortliste, abgeleitet): Name des Raums in der Bediensprache, Passt das?',
    'roomRemoveBlocked': 'Satz statt der Rückfrage, wenn im Raum eine Bestellung offen ist (nicht in der Wortliste, nach "stationRemoveBlocked" abgeleitet). Passt das?',
    'roomTabBusy': 'Satz für Vorlese-Hilfen auf der Taste eines Raums (nicht in der Wortliste, abgeleitet): "Gastgarten, 2 Tische besetzt". Passt "besetzt" und die Mehrzahl?',
    'roomTablesHint': 'Satz in der Karte "Tische", solange es Räume gibt, statt der Zahl der Tische (nicht in der Wortliste, abgeleitet). Passt das?',
    'planArrangeHint': 'Satz oben beim Anordnen des Tischplans (nicht in der Wortliste, abgeleitet): "Tisch antippen, dann den Platz antippen." Passt das?',
    'planNoSpace': 'Kurzer Satz beim Anordnen, wenn der Tisch an der Stelle nicht passt (nicht in der Wortliste, abgeleitet): "Hier ist kein Platz." Passt das?',
    'planShapeSquare': 'Name der Form eines Tischs im Plan, ein Feld, eckig (nicht in der Wortliste): "Quadrat". Passt das?',
    'planShapeRound': 'Name der Form eines Tischs im Plan, ein Feld, rund (nicht in der Wortliste): "Rund". Passt das?',
    'planShapeWide': 'Name der Form eines Tischs im Plan, zwei Felder breit (nicht in der Wortliste): "Quer". Passt das?',
    'planShapeTall': 'Name der Form eines Tischs im Plan, zwei Felder hoch (nicht in der Wortliste): "Hoch". Passt das?',
    'planSelected': 'Wort für Vorlese-Hilfen auf dem gewählten Tisch beim Anordnen (nicht in der Wortliste): "gewählt". Passt das?',
    'planCell': 'Text für Vorlese-Hilfen auf einem freien Feld beim Anordnen (nicht in der Wortliste, abgeleitet): "Spalte 4, Reihe 3". Passt das?',
    'allergenSave': 'Taste unten im Blatt der Allergene (nicht in der Wortliste): "Speichern". Passt das Wort?',
    'allergenSaveNone': 'Taste unten im Blatt der Allergene, wenn kein Schalter an ist (nicht in der Wortliste, abgeleitet): "Speichern: keine Allergene". Passt das?',
    'allergenReset': 'Umrandete Taste im Blatt der Allergene (nicht in der Wortliste, abgeleitet): "Wieder auf nicht erfasst". Passt das?',
    'allergenResetQuestion': 'Rückfrage im Blatt der Allergene nach "Wieder auf nicht erfasst" (nicht in der Wortliste, abgeleitet): "Die erfassten Allergene löschen? Der Artikel steht dann wieder auf Nicht erfasst." Passt das?',
    'allergenPrinted': 'Kurzer Hinweis nach dem Druck der Allergenliste (nicht in der Wortliste, abgeleitet): "Allergenliste gedruckt." Passt das?',
    'allergenNameA': 'Name des Allergens A (Glutenhaltiges Getreide) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameB': 'Name des Allergens B (Krebstiere) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameC': 'Name des Allergens C (Ei) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameD': 'Name des Allergens D (Fisch) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameE': 'Name des Allergens E (Erdnuss) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameF': 'Name des Allergens F (Soja) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameG': 'Name des Allergens G (Milch oder Laktose) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameH': 'Name des Allergens H (Schalenfrüchte) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameL': 'Name des Allergens L (Sellerie) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameM': 'Name des Allergens M (Senf) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameN': 'Name des Allergens N (Sesam) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameO': 'Name des Allergens O (Sulfite) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameP': 'Name des Allergens P (Lupinen) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameR': 'Name des Allergens R (Weichtiere) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenSoldOutNone': 'Satz im Blatt nach einem langen Tipp auf einen Artikel (nicht in der Wortliste, abgeleitet): "Keine der 14 Hauptallergene (laut Speisekarte)". Passt das?',
    'allergenSoldOutUnknown': 'Satz im Blatt nach einem langen Tipp auf einen Artikel (nicht in der Wortliste, abgeleitet aus "Allergene" und "Nicht erfasst"): "Allergene nicht erfasst". Passt das?',
    'handOverDone': 'Hinweis nach "Tisch übergeben" ("Tisch 5 gehört jetzt Anna."): "{name}现在归 {to} 负责。". Passt das?',
    'handOverCounter': 'Taste "Bestellung übergeben" an der Theke (aus der Wortliste): "转交订单". Passt das?',
    'staffCardAccessOwn': 'Taste in der Karte "Mitarbeiter" (nicht in der Wortliste, abgeleitet): "仅限负责人". Passt das?',
    'tablesNotYours': 'Kurzer Hinweis "Tisch 5 gehört Anna." in der Übersicht, wie "handOverDone" gebaut: "{name}由 {owner} 负责。". Passt das?',
    'stationPrinterSearch': 'Taste "Drucker suchen" in der Auswahl des Druckers einer Station (nicht in der Wortliste, abgeleitet): "搜索打印机". Passt das?',
    'settlementTotal': 'Zeile "Zusammen" im Blatt "Abrechnung" (nicht in der Wortliste, abgeleitet): "合计". Passt das?',
    'settlementOpenTables': 'Zahl in der Zeile "Noch offen" (nicht in der Wortliste, abgeleitet): "3 Tische". Bitte jede Form lesen: "{count, plural, other{{count} 张桌}}". Passt das?',
    'settlementTipOwed': 'Satz unter "Bar abzugeben" (nicht in der Wortliste, abgeleitet): "Du bekommst noch 3,20 € Trinkgeld.": "你还可拿到 {amount} 小费。". Passt das?',
    'settlementTipOwedFor': 'Satz unter "Bar abzugeben" beim Chef (nicht in der Wortliste, abgeleitet): "Anna bekommt noch 3,20 € Trinkgeld.": "{name}还可拿到 {amount} 小费。". Passt das?',
    'settlementStaffToday': 'Titel der Karte im Abschluss (nicht in der Wortliste, aus "Mitarbeiter" abgeleitet): "今日员工". Passt das?',
    'settlementPrinted': 'Kurzer Hinweis nach dem Druck der Abrechnung (nicht in der Wortliste, aus "Abrechnung" abgeleitet): "Abrechnung gedruckt.": "结算已打印。". Passt das?',
    'handOverAllDone': 'Hinweis nach "Alle übergeben" (nicht in der Wortliste, nach "handOverDone" gebaut): "3 Tische gehören jetzt Chef." Bitte jede Form lesen: "{count, plural, other{{count} 张桌现在归 {to} 负责。}}". Passt das?',
    'handOverAllSkipped': 'Zusatz nach "Alle übergeben" (nicht in der Wortliste, abgeleitet): "1 nicht: Kartenzahlung offen.": "{n} 张未转交：刷卡付款未完成。". Passt das?',
    'settingsAccessAll': 'Taste "Alle" in der Karte "Mitarbeiter" (wer darf einen besetzten Tisch öffnen): hier steht der alte Text der Einstellungen "所有人", die Wortliste nennt für "Alle" aber "全部". Soll die Taste "全部" heißen? Der alte Schlüssel bleibt, er steht auch an anderen Stellen der Einstellungen.',
    'setupHandheldHint': 'Kleine Zeile unter "Als Handgerät verbinden" (nicht in der Wortliste, abgeleitet): "使用收银机上的二维码". Passt das?',
    'handheldUnreachable': 'Satz "Die Kassa ist in diesem WLAN nicht erreichbar." (abgeleitet): "在此 Wi-Fi 网络中无法连接到收银机。". Passt das?',
    'handheldScanAgain': 'Taste "Noch einmal scannen" (nicht in der Wortliste): "再扫描一次". Passt das?',
    'handheldCameraDenied': 'Satz, wenn die App die Kamera nicht verwenden darf ("Kassa" ist der Name der App): "Kassa 无权使用相机。". Passt das?',
    'handheldCardHelp': 'Satz oben in der Karte "Handgeräte" (nicht in der Wortliste): "服务员用手机在桌边点单。收银机必须保持开启。". Passt das?',
    'handheldCardLastSeen': 'Graue Zeile bei einem getrennten Handgerät, "zuletzt gesehen um 19:42": "最后在线时间 {time}". Passt das?',
    'handheldPairHint': 'Satz im Blatt mit dem QR-Code; "Kassa" ist der Name der App: "在手持设备上打开 Kassa，点击“作为手持设备连接”，然后扫描此二维码。". Passt das?',
    'handheldPinPaused': 'Hinweis am Handgerät nach fünf falschen PINs, zählt herunter (nicht in der Wortliste, abgeleitet): "错误的 PIN 次数过多。还需等待 60 秒。". Passt das?',
    'handheldCounterNew': 'Breite Taste mit Plus unter den Tischen am Handgerät, "+ Bestellung an der Theke" (nicht in der Wortliste, abgeleitet): "柜台点单". Passt das?',
    'handheldNewCount': 'Für den Bildschirmleser, Punkt mit Zahl an einer Kachel ("2 Artikel unter Neu", nicht in der Wortliste): "新增中有 2 件商品". Passt das?',
    'handheldTabOrdered': 'Reiter in der Bestellung am Handgerät, "Bestellt (4)" (abgeleitet von "Bestellt", Klammern in voller Breite): "已下单（4）". Passt das?',
    'handheldPlaced': 'Kurzer Satz nach "Bestellen" über den Tischen, "Tisch 5: bestellt." (nicht in der Wortliste): "桌 5：已下单。". Passt das?',
    'handheldRefusedMenuChanged': 'Satz, wenn die Kassa "Bestellen" wegen einer geänderten Speisekarte ablehnt (nicht in der Wortliste): "菜单已更改。请查看后重新下单。". Passt das?',
    'handheldRefusedLocked': 'Satz "An Tisch 5 läuft eine Kartenzahlung." (nicht in der Wortliste): "桌 5正在进行刷卡支付。". Passt das?',
    'handheldRefusedChanged': 'Satz "Der Tisch hat sich geändert." (nicht in der Wortliste): "该桌已有变动。". Passt das?',
    'handheldNoAnswer': 'Satz am Handgerät, wenn ein Auftrag ohne Antwort blieb und die Kassa ihn nicht kennt (nicht in der Wortliste): "收银机没有回应。以屏幕显示的状态为准。". Passt das?',
    'handheldRefusedTableTaken': 'Satz "Tisch 7 ist besetzt." nach "Tisch wechseln" (nicht in der Wortliste): "桌 7已被占用。". Passt das?',
    'handheldStaleAt': 'Zeile im roten Balken ohne Verbindung, "Stand von 19:42" (nicht in der Wortliste): "19:42 时的状态". Passt das?',
    'handheldPlaceWaiting': 'Gesperrte Taste "Bestellen" ohne Verbindung (nicht in der Wortliste): "尚未送到厨房。正在等待收银机…". Passt das?',
    'handheldInDoubt': 'Satz, wenn "Bestellen" ohne Antwort blieb (nicht in der Wortliste): "订单是否已送达，将在收银机回应后显示。". Passt das?',
    'handheldNotPlacedYet': 'Hinweis nach dem Klären, "Tisch 5 ist noch nicht bestellt. …" (nicht in der Wortliste; die Taste heißt "下单"): "桌 5 尚未下单。请再次点击“下单”。". Passt das?',
    'handheldNotFound': 'Zweiter Satz nach "未找到收银机。" (nicht in der Wortliste): "收银机是否已开启并连接在同一 Wi-Fi？". Passt das?',
    'handheldRemoved': 'Satz, wenn das Handgerät an der Kassa entfernt wurde (nicht in der Wortliste): "此手持设备已不再登记在收银机上。". Passt das?',
    'handheldSignInAgain': 'Hinweis an der PIN, wenn die Kassa die Anmeldung beendet hat (nicht in der Wortliste): "请重新登录。". Passt das?',
    'handheldCheckIfPlaced': 'Hinweis nach dem Klären eines alten "Bestellen" (älter als sechs Stunden), wenn die Kassa den Auftrag nicht mehr kennt, "Bitte an der Kassa nachsehen, ob Tisch 5 bestellt ist." (nicht in der Wortliste): "请在收银机上查看 桌 5 是否已下单。". Passt das?',
    'handheldCardListenError': 'Rote Zeile in der Karte "Handgeräte", wenn die Kassa im WLAN nicht lauschen kann (nicht in der Wortliste): "收银机无法在 Wi-Fi 中监听。手持设备目前无法连接。". Passt "监听" für "lauschen"?',
    'handheldRefusedCounting': 'Satz am Handgerät, wenn die Kassa gerade die Lade zählt (nicht in der Wortliste, neu): "Die Kassa macht gerade den Tagesabschluss. Bitte kurz warten.": "收银机正在日结。请稍等。". Passt das?',
    'handheldPayTooLittle': 'Satz am Handgerät, wenn Gegeben unter der Summe liegt (nicht in der Wortliste, neu): "Gegeben ist weniger als der Betrag.": "收款金额少于应付金额。". Passt das?',
    'handheldPayOpen': 'Zeile über "Zahlen" am Handgerät, "Offen · 61,00 €" (nicht in der Wortliste, neu): "未付". Passt das für den offenen Betrag?',
    'handheldSplitCount': 'Zahl am Ende einer Zeile beim getrennten Zahlen am Handgerät, "2 von 3" (nicht in der Wortliste, neu): "2 / 3". Passt das?',
    'handheldSplitSum': 'Zeile über "Weiter" beim getrennten Zahlen am Handgerät, "Dieser Bon: 2 Stück" (nicht in der Wortliste, neu; "Bon" wie bei "Diese Rechnung"): "本张账单：2 件". Passt das?',
    'handheldSplitLess': 'Für den Bildschirmleser an der Zahl "2 von 3" (nicht in der Wortliste, neu): "退回一件". Passt das?',
    'handheldPayBooking': 'Haupttaste bei "Bar" am Handgerät, solange die Zahlung unterwegs ist, "Wird gebucht …" (Wortliste): "正在入账…". Passt das?',
    'handheldPayWaiting': 'Gesperrte Haupttaste bei "Bar" am Handgerät ohne Verbindung, "Warte auf die Kassa …" (nicht in der Wortliste; wie der zweite Teil von "Noch nicht in der Küche. Warte auf die Kassa …"): "正在等待收银机…". Passt das?',
    'handheldCardAtRegister': 'Kleiner Satz über der Haupttaste bei "Bar" am Handgerät, "Karte bitte an der Kassa." (Wortliste): "刷卡请到收银机。". Passt das?',
    'handheldPaidPrinting': 'Satz auf "Bezahlt" am Handgerät, "Der Bon wird an der Kassa gedruckt." (Wortliste): "小票正在收银机打印。". Passt das?',
    'handheldPaidOfflinePrinting': 'Satz auf "Bezahlt" am Handgerät, wenn der Code nach fünf Sekunden nicht kam, "Kein Internet. Der Bon wird an der Kassa gedruckt." (nicht in der Wortliste; zweiter Satz aus der Wortliste): "无网络。小票正在收银机打印。". Passt das?',
    'handheldPaidScan': 'Satz unter dem QR-Code auf "Bezahlt" am Handgerät, "Der Gast scannt den Code." (nicht in der Wortliste): "请客人扫描二维码。". Passt das?',
    'handheldPaidTitle': 'Kopf von "Bezahlt" am Handgerät, "Tisch 5 · Bon 1042" (nicht in der Wortliste; "Bon" wie bei den anderen Sätzen zum Beleg am Handgerät): "{name} · 小票 {number}". Passt das?',
    'handheldPaidDone': 'Kurzer Satz über den Tischen am Handgerät nach "Fertig", "Tisch 5: bezahlt." (nicht in der Wortliste; "bezahlt" wie "Bezahlt" der Wortliste): "{name}：已付款。". Passt das?',
    'handheldPayInDoubt': 'Satz über dem Balken der Bestellung am Handgerät, wenn "Abschließen" auf "Bar" ohne Antwort blieb, "Ob die Zahlung gebucht ist, zeigt sich, sobald die Kassa antwortet." (nicht in der Wortliste; gebaut wie der Satz zum "Bestellen" ohne Antwort): "付款是否已入账，将在收银机回应后显示。". Passt das?',
    'handheldPayLineSent': 'Zeile über den Tischen am Handgerät, "Tisch 5: Ob die Zahlung gebucht ist, …" (nicht in der Wortliste; wie der Satz über dem Balken, mit dem Tisch davor): "{name}：付款是否已入账，将在收银机回应后显示。". Passt das?',
    'handheldPayLinePaid': 'Zeile über den Tischen am Handgerät, "Tisch 5: bezahlt. Rückgeld 1,60 €" (nicht in der Wortliste; "bezahlt" und "Rückgeld" wie an der Kassa): "{name}：已付款。找零 {change}". Passt das?',
    'handheldPayLineNotPaid': 'Zeile über den Tischen am Handgerät, "Tisch 5 ist noch nicht bezahlt. Bitte noch einmal abschließen." (nicht in der Wortliste; die Taste heißt wie an der Kassa "Abschließen"): "{name} 尚未付款。请再次点击“完成”。". Passt das?',
    'handheldPayLineCheck': 'Zeile über den Tischen am Handgerät, wenn eine Zahlung älter als sechs Stunden ist und die Kassa sie nicht mehr kennt, "Bitte an der Kassa nachsehen, ob Tisch 5 bezahlt ist." (nicht in der Wortliste; gebaut wie der Satz zum "Bestellen"): "请在收银机上查看 {name} 是否已付款。". Passt das?',
    'handheldPayLineShow': 'Taste in der Zeile "Tisch 5: bezahlt. …", "Beleg zeigen" (Wortliste): "显示小票". Passt das?',
    'handheldPayLineOk': 'Taste in der Zeile "… ist noch nicht bezahlt." am Handgerät, "Verstanden" (nicht in der Wortliste): "知道了". Passt das?',
    'handheldPayLineMore': 'Taste unter drei Zeilen über den Tischen am Handgerät, "+ 2 weitere" (nicht in der Wortliste; Mehrzahl): "{count, plural, other{还有 {count} 条}}". Passt das?',
    'handheldSettlementReload': 'Taste unten in "Meine Abrechnung" am Handgerät, "Neu laden" (Wortliste): "重新加载". Passt das?',
    'handheldSettlementNoAnswer': 'Satz in "Meine Abrechnung" am Handgerät, wenn die Kassa nicht antwortet, "Keine Antwort von der Kassa." (nicht in der Wortliste; erster Satz von "Keine Antwort von der Kassa. Der Stand zeigt, was gilt."): "收银机没有回应。". Passt das?',
    'handheldSettlementPrinting': 'Satz in "Meine Abrechnung" am Handgerät nach "Drucken", "Die Abrechnung wird an der Kassa gedruckt." (nicht in der Wortliste; gebaut wie "Der Bon wird an der Kassa gedruckt.", "Abrechnung" wie "Meine Abrechnung"): "结算单正在收银机打印。". Passt das?',
    'handheldPaidPrintAtRegister': 'Satz auf "Bezahlt" am Handgerät, wenn der Code nicht kam und der Druck nicht verlangt werden konnte (keine Verbindung oder Absage der Kassa), "Bitte den Bon an der Kassa drucken." (nicht in der Wortliste; gebaut wie "Bitte an der Kassa kassieren."): "请在收银机打印小票。". Passt das?',
    'handheldPayNotStored': 'Satz bei "Bar" am Handgerät, wenn sein eigener Speicher die Zahlung nicht festhalten kann, "Das Handgerät konnte die Zahlung nicht festhalten. Bitte an der Kassa kassieren." (nicht in der Wortliste; zweiter Satz aus der Wortliste): "此手持设备无法保存付款。请在收银机收款。". Passt das?',
    'tablesHandheldReceiptMissing': 'Zeile über den Tischen an der Kassa, "Bon 1042 für Tisch 5 vom Handgerät ist nicht gedruckt." (nicht in der Wortliste; "Bon" wie überall): "手持设备收款的{name}小票 {number} 未打印。". Passt das, auch die Stelle von {name} und {number}?',
    'tablesHandheldReceiptMissingPlain': 'Wie die Zeile davor, ohne Tisch, "Bon 1042 vom Handgerät ist nicht gedruckt." (nicht in der Wortliste): "手持设备收款的小票 {number} 未打印。". Passt das?',
  },
  'tr': {
    'orderSplitRow':
        'Satz für den Bildschirmleser je Zeile beim Aufteilen (abgeleitet): '
        '"1 adet Huhn Bowl, XXL, 11,90 euro, Masada. Dokununca gideceği yer: '
        'Bu hesap". Ein Satz ohne Fall-Endung, weil die Spaltennamen so '
        'bleiben. Klingt das natürlich?',
    'outageRepin':
        'Anrede: Tasten stehen in der kurzen Befehlsform ("Kaydet", "PIN\'i '
        'yeniden gir"), ganze Sätze höflich ("Lütfen tekrar deneyin"). Ist '
        'das so üblich?',
    'settingsDeviceTestHelp':
        'Neu "Test baskısı, çekmeceyi açma." (vorher '
        '"…, çekmeceyi aç.").',
    'closeFloatTitle':
        'Wechselgeld (das Geld, das morgens in der Lade liegt) heißt überall '
        '"Bozuk para". Passt das, oder besser "Kasa avansı"?',
    'kassaChange': 'Rückgeld heißt überall "Para üstü".',
    'kitchenVoided': 'Überschrift STORNO am Küchenbon.',
    'orderCancelAllQuestion':
        'Rückfrage vor "Alles Offene stornieren", zum Beispiel "Açık 4 '
        'ürünün hepsi iptal edilsin mi? Bu geri alınamaz." Klingt das '
        'natürlich?',
    'orderSplitBill':
        'Rechte Spalte beim Aufteilen ("Diese Rechnung"): "Bu hesap". Der '
        'Bon heißt sonst "Fiş". Passt "hesap" hier?',
    'orderPayNextBill':
        'Taste nach dem Bezahlen, wenn am Tisch noch etwas offen ist: '
        '"Sonraki hesap", wie "Bu hesap" beim Aufteilen. Passt das?',
    'unclearOrderEffectOpen':
        'Bei "Nein" im Blatt zur unklaren Kartenzahlung: "Kassa ödemeyi '
        'iptal eder. Masa 5 açık kalır ve yeniden tahsil edilebilir". '
        '"açık" (offen) heißt hier: noch nicht bezahlt. Passt das?',
    'tablesSince':
        'Auf der Kachel eines Tischs: seit wann er besetzt ist. "Açılış '
        '18:42" (Öffnung 18:42), weil "18:42\'den beri" die Endung je nach '
        'Uhrzeit ändert. Passt das?',
    'orderInterimNotRecorded':
        'Im Blatt "Mehr": die Zwischenrechnung ist gedruckt, aber nicht im '
        'Protokoll der Bestellung vermerkt. "kayda geçmedi" für "steht nicht '
        'im Protokoll": verständlich?',
    'bonsVoidReopensAt':
        'Rückfrage vor dem Storno eines Bons aus einer Bestellung: "Ürünler '
        'bundan sonra yeniden açık olur: Masa 5." Mit Doppelpunkt, weil die '
        'Endung nach dem Namen sonst wechselt. Klingt das natürlich?',
    'kitchenCourseHold':
        'Dicke Überschrift am Zettel über den Zeilen eines wartenden Gangs: '
        '"2. SERVİS: BEKLET". Ist "BEKLET" in der Küche üblich?',
    'kitchenCall':
        'Großes Wort auf dem Zettel, wenn ein Gang abgerufen wird: '
        '"HAZIRLA". Ist das in der Küche üblich?',
    'kitchenStationSchank':
        'Station "Schank" (Ausschank für Getränke): "İÇECEK TEZGÂHI". Passt '
        'das?',
    'stationSchank': 'Name der Station "Schank" (Ausschank) in Hinweisen: "İçecek tezgâhı". Passt das?',
    'stationCold': 'Name der Station "Kalte Küche" in Hinweisen: "Soğuk mutfak". Passt das?',
    'stationAdd': 'Taste "Weitere Station": "Başka istasyon". Passt das?',
    'stationPrints': 'Überschrift "Druckt" über "Am Bondrucker" und "Eigener Drucker": "Yazdırır". Passt das?',
    'stationCategories': 'Überschrift der Kategorien mit Stationen: "Kategori başına istasyon". Passt das?',
    'courseSetting': 'Schalter "Gänge": "Servisler" (Wortliste: Gang = Servis). Passt das für Vorspeise und Hauptspeise?',
    'courseCall': 'Große Taste "2. Gang abrufen": "2. servisi başlat" (Wortliste). Passt "başlat" für den Abruf?',
    'courseCalledLog': 'Satz im Protokoll: "2. servis başlatıldı" (nicht in der Wortliste, aus der Wortliste abgeleitet). Passt das?',
    'courseCallFailed': 'Satz unter der Taste, wenn der Abruf nicht gespeichert wurde: "Başlatma kaydedilmedi. Lütfen tekrar deneyin." (nicht in der Wortliste). Passt das?',
    'courseWaitingMark': 'Marke an einer bestellten Zeile, deren Gang noch nicht abgerufen ist: "bekliyor · 2. servis" (Wortliste: "2. servis bekliyor").',
    'orderCancelAllNew': 'Zweiter Satz der Rückfrage "Alles Offene stornieren", wenn es Zeilen unter "Neu" gibt (nicht in der Wortliste, abgeleitet): "“Yeni” altındaki 1 satır da kalkar: 1 × Cola." Bitte jede Form lesen.',
    'soldOutLockToday': 'Schalter im Blatt "Stornieren" unter dem Grund "Ist aus" (sperrt den Artikel für heute): "Bugün için kapat" (nicht in der Wortliste, abgeleitet). Passt das?',
    'soldOutCloseHint': 'Satz im Abschluss vor "Jetzt abschließen": "2 ürün bugün tükendi, yarın yeniden var." (nicht in der Wortliste, abgeleitet). Bitte jede Form lesen.',
    'soldOutLockFailed': 'Hinweis nach einem Storno mit "Für heute sperren", wenn das Sperren scheitert: "İptal edildi. Ürün kapatılmadı." (nicht in der Wortliste, abgeleitet). Passt das?',
    'openOrdersNotice': 'Hinweis im Imbiss über dem Bon: "{count} sipariş açık" (abgeleitet). Passt das?',
    'openOrdersOpen': 'Taste im Hinweis über dem Bon im Imbiss: "Aç" (abgeleitet). Passt das?',
    'openOrdersBack': 'Taste oben in der Übersicht der offenen Bestellungen im Imbiss: "Kasaya dön" (abgeleitet; "Kassa" heißt in der Leiste "Kasa"). Passt das?',
    'orderDoneToast': 'Satz, wenn eine Bestellung zu Ende ist, ohne dass jemand zahlt: "Masa 2 tamamlandı." (abgeleitet). Passt das?',
    'roomEmptyHint': 'Satz in der Karte "Räume", solange es keinen Raum gibt (nicht in der Wortliste, abgeleitet). Passt das?',
    'roomRemoveQuestion': 'Rückfrage vor "Raum entfernen" (nicht in der Wortliste, abgeleitet): Name des Raums in der Bediensprache, Passt das?',
    'roomRemoveBlocked': 'Satz statt der Rückfrage, wenn im Raum eine Bestellung offen ist (nicht in der Wortliste, nach "stationRemoveBlocked" abgeleitet). Passt das?',
    'roomTabBusy': 'Satz für Vorlese-Hilfen auf der Taste eines Raums (nicht in der Wortliste, abgeleitet): "Gastgarten, 2 Tische besetzt". Passt "besetzt" und die Mehrzahl?',
    'roomTablesHint': 'Satz in der Karte "Tische", solange es Räume gibt, statt der Zahl der Tische (nicht in der Wortliste, abgeleitet). Passt das?',
    'planArrangeHint': 'Satz oben beim Anordnen des Tischplans (nicht in der Wortliste, abgeleitet): "Tisch antippen, dann den Platz antippen." Passt das?',
    'planNoSpace': 'Kurzer Satz beim Anordnen, wenn der Tisch an der Stelle nicht passt (nicht in der Wortliste, abgeleitet): "Hier ist kein Platz." Passt das?',
    'planShapeSquare': 'Name der Form eines Tischs im Plan, ein Feld, eckig (nicht in der Wortliste): "Quadrat". Passt das?',
    'planShapeRound': 'Name der Form eines Tischs im Plan, ein Feld, rund (nicht in der Wortliste): "Rund". Passt das?',
    'planShapeWide': 'Name der Form eines Tischs im Plan, zwei Felder breit (nicht in der Wortliste): "Quer". Passt das?',
    'planShapeTall': 'Name der Form eines Tischs im Plan, zwei Felder hoch (nicht in der Wortliste): "Hoch". Passt das?',
    'planSelected': 'Wort für Vorlese-Hilfen auf dem gewählten Tisch beim Anordnen (nicht in der Wortliste): "gewählt". Passt das?',
    'planCell': 'Text für Vorlese-Hilfen auf einem freien Feld beim Anordnen (nicht in der Wortliste, abgeleitet): "Spalte 4, Reihe 3". Passt das?',
    'allergenSave': 'Taste unten im Blatt der Allergene (nicht in der Wortliste): "Speichern". Passt das Wort?',
    'allergenSaveNone': 'Taste unten im Blatt der Allergene, wenn kein Schalter an ist (nicht in der Wortliste, abgeleitet): "Speichern: keine Allergene". Passt das?',
    'allergenReset': 'Umrandete Taste im Blatt der Allergene (nicht in der Wortliste, abgeleitet): "Wieder auf nicht erfasst". Passt das?',
    'allergenResetQuestion': 'Rückfrage im Blatt der Allergene nach "Wieder auf nicht erfasst" (nicht in der Wortliste, abgeleitet): "Die erfassten Allergene löschen? Der Artikel steht dann wieder auf Nicht erfasst." Passt das?',
    'allergenPrinted': 'Kurzer Hinweis nach dem Druck der Allergenliste (nicht in der Wortliste, abgeleitet): "Allergenliste gedruckt." Passt das?',
    'allergenNameA': 'Name des Allergens A (Glutenhaltiges Getreide) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameB': 'Name des Allergens B (Krebstiere) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameC': 'Name des Allergens C (Ei) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameD': 'Name des Allergens D (Fisch) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameE': 'Name des Allergens E (Erdnuss) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameF': 'Name des Allergens F (Soja) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameG': 'Name des Allergens G (Milch oder Laktose) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameH': 'Name des Allergens H (Schalenfrüchte) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameL': 'Name des Allergens L (Sellerie) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameM': 'Name des Allergens M (Senf) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameN': 'Name des Allergens N (Sesam) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameO': 'Name des Allergens O (Sulfite) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameP': 'Name des Allergens P (Lupinen) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameR': 'Name des Allergens R (Weichtiere) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenSoldOutNone': 'Satz im Blatt nach einem langen Tipp auf einen Artikel (nicht in der Wortliste, abgeleitet): "Keine der 14 Hauptallergene (laut Speisekarte)". Passt das?',
    'allergenSoldOutUnknown': 'Satz im Blatt nach einem langen Tipp auf einen Artikel (nicht in der Wortliste, abgeleitet aus "Allergene" und "Nicht erfasst"): "Allergene nicht erfasst". Passt das?',
    'handOverDone': 'Hinweis nach "Tisch übergeben" ("Tisch 5 gehört jetzt Anna."): "{name} artık {to} sorumluluğunda." (der Name steht ohne Endung). Passt das?',
    'orderLogHandedOver': 'Protokoll: "{from} kişisinden {to} kişisine devredildi" (Übergeben von A an B). Passt das?',
    'handOverChef': 'Kleine Zeile "Chef-Rechte" unter dem Namen: "Yönetici yetkisi". Passt das?',
    'tablesNotYours': 'Kurzer Hinweis "Tisch 5 gehört Anna." in der Übersicht, wie "handOverDone" gebaut: "{name}, {owner} sorumluluğunda." (der Name steht ohne Endung). Passt das?',
    'staffCardTipPayoutHelp': 'Kleine Zeile unter "Trinkgeld über Karte wird bar ausbezahlt": "Hesap özeti bunu “Teslim edilecek nakit” tutarından düşer." Passt das?',
    'stationPrinterSearch': 'Taste "Drucker suchen" in der Auswahl des Druckers einer Station (nicht in der Wortliste, abgeleitet): "Yazıcı ara". Passt das?',
    'settlementTotal': 'Zeile "Zusammen" im Blatt "Abrechnung" (nicht in der Wortliste, abgeleitet): "Toplam". Passt das?',
    'settlementOpenTables': 'Zahl in der Zeile "Noch offen" (nicht in der Wortliste, abgeleitet): "3 Tische". Bitte jede Form lesen: "{count, plural, one{1 masa} other{{count} masa}}". Passt das?',
    'settlementTipOwed': 'Satz unter "Bar abzugeben" (nicht in der Wortliste, abgeleitet): "Du bekommst noch 3,20 € Trinkgeld.": "Hâlâ {amount} bahşiş alacaksınız.". Passt das?',
    'settlementTipOwedFor': 'Satz unter "Bar abzugeben" beim Chef (nicht in der Wortliste, abgeleitet): "Anna bekommt noch 3,20 € Trinkgeld.": "{name} hâlâ {amount} bahşiş alacak.". Passt das?',
    'settlementStaffToday': 'Titel der Karte im Abschluss (nicht in der Wortliste, aus "Mitarbeiter" abgeleitet): "Bugün personel". Passt das?',
    'settlementPrinted': 'Kurzer Hinweis nach dem Druck der Abrechnung (nicht in der Wortliste, aus "Abrechnung" abgeleitet): "Abrechnung gedruckt.": "Hesap özeti yazdırıldı.". Passt das?',
    'handOverAllDone': 'Hinweis nach "Alle übergeben" (nicht in der Wortliste, nach "handOverDone" gebaut): "3 Tische gehören jetzt Chef." Bitte jede Form lesen: "{count, plural, one{1 masa} other{{count} masa}} artık {to} sorumluluğunda.". Passt das?',
    'handOverAllSkipped': 'Zusatz nach "Alle übergeben" (nicht in der Wortliste, abgeleitet): "1 nicht: Kartenzahlung offen.": "{n} tane değil: Kartla ödeme açık.". Passt das?',
    'settingsAccessAll': 'Taste "Alle" in der Karte "Mitarbeiter" (wer darf einen besetzten Tisch öffnen): hier steht der alte Text der Einstellungen "Herkes", die Wortliste nennt für "Alle" aber "Tümü". Soll die Taste "Tümü" heißen? Der alte Schlüssel bleibt, er steht auch an anderen Stellen der Einstellungen.',
    'setupHandheldHint': 'Kleine Zeile unter "Als Handgerät verbinden" (nicht in der Wortliste, abgeleitet): "Kasadaki kodla". Passt das?',
    'handheldNeedsVersion': 'Satz "Dieses Handgerät braucht Version {version}.": "Bu el terminali {version} sürümüne ihtiyaç duyuyor." (Endung nach der Versionsnummer). Passt das?',
    'handheldCameraDenied': 'Satz, wenn die App die Kamera nicht verwenden darf ("Kassa" ist der Name der App): "Kassa\'nın kamerayı kullanma izni yok.". Passt das?',
    'handheldScanAgain': 'Taste "Noch einmal scannen" (nicht in der Wortliste): "Tekrar tara". Passt das?',
    'handheldCardHelp': 'Satz oben in der Karte "Handgeräte" (nicht in der Wortliste): "Garsonlar masada telefonla sipariş alır. Kasa açık kalmalıdır.". Passt das?',
    'handheldCardLastSeen': 'Graue Zeile bei einem getrennten Handgerät, "zuletzt gesehen um 19:42": "son görülme {time}". Passt das?',
    'handheldPairHint': 'Satz im Blatt mit dem QR-Code; "Kassa" ist der Name der App (Endung nach dem Namen der Taste): "El terminalinde Kassa\'yı açın, “El terminali olarak bağla”ya dokunun ve bu kodu tarayın.". Passt das?',
    'handheldPinPaused': 'Hinweis am Handgerät nach fünf falschen PINs, zählt herunter (nicht in der Wortliste, abgeleitet): "Çok fazla yanlış PIN. 60 saniye kaldı." Bitte jede Form lesen. Passt das?',
    'handheldCounterNew': 'Breite Taste mit Plus unter den Tischen am Handgerät, "+ Bestellung an der Theke" (nicht in der Wortliste, abgeleitet): "Tezgâhta sipariş". Passt das?',
    'handheldNewCount': 'Für den Bildschirmleser, Punkt mit Zahl an einer Kachel ("2 Artikel unter Neu", nicht in der Wortliste): "Yeni altında 2 ürün". Passt das?',
    'handheldPlaced': 'Kurzer Satz nach "Bestellen" über den Tischen, "Tisch 5: bestellt." (nicht in der Wortliste): "Masa 5: sipariş verildi.". Passt das?',
    'handheldRefusedMenuChanged': 'Satz, wenn die Kassa "Bestellen" wegen einer geänderten Speisekarte ablehnt (nicht in der Wortliste): "Menü değişti. Lütfen kontrol edip yeniden sipariş verin.". Passt das?',
    'handheldRefusedLocked': 'Satz "An Tisch 5 läuft eine Kartenzahlung." (nicht in der Wortliste): "Masa 5 için kartla ödeme sürüyor.". Passt das?',
    'handheldRefusedChanged': 'Satz "Der Tisch hat sich geändert." (nicht in der Wortliste): "Masa değişti.". Passt das?',
    'handheldNoAnswer': 'Satz am Handgerät, wenn ein Auftrag ohne Antwort blieb und die Kassa ihn nicht kennt (nicht in der Wortliste): "Kasadan yanıt yok. Geçerli olan ekrandaki durumdur.". Passt das?',
    'handheldInterimFailed': 'Hinweis am Handgerät, wenn die Zwischenrechnung an der Kassa nicht gedruckt wurde (nicht in der Wortliste): "Masa 5 için ara hesap yazdırılamadı.". Passt das?',
    'handheldStaleAt': 'Zeile im roten Balken ohne Verbindung, "Stand von 19:42" (nicht in der Wortliste): "19:42 itibarıyla durum". Passt das?',
    'handheldPlaceWaiting': 'Gesperrte Taste "Bestellen" ohne Verbindung (nicht in der Wortliste): "Henüz mutfakta değil. Kasa bekleniyor …". Passt das?',
    'handheldInDoubt': 'Satz, wenn "Bestellen" ohne Antwort blieb (nicht in der Wortliste): "Siparişin ulaşıp ulaşmadığı, kasa yanıt verir vermez görünecek.". Passt das?',
    'handheldNotPlacedYet': 'Hinweis nach dem Klären, "Tisch 5 ist noch nicht bestellt. …" (nicht in der Wortliste; die Taste heißt "Sipariş ver", mit Endung -e): "Masa 5 henüz sipariş edilmedi. Lütfen tekrar “Sipariş ver”e dokunun.". Passt das?',
    'handheldNotFound': 'Zweiter Satz nach "Kasa bulunamadı." (nicht in der Wortliste): "Kasa açık ve aynı Wi-Fi ağında mı?". Passt das?',
    'handheldRemoved': 'Satz, wenn das Handgerät an der Kassa entfernt wurde (nicht in der Wortliste): "Bu el terminali artık kasada kayıtlı değil.". Passt das?',
    'handheldSignInAgain': 'Hinweis an der PIN, wenn die Kassa die Anmeldung beendet hat (nicht in der Wortliste): "Lütfen yeniden giriş yapın.". Passt das?',
    'handheldCheckIfPlaced': 'Hinweis nach dem Klären eines alten "Bestellen" (älter als sechs Stunden), wenn die Kassa den Auftrag nicht mehr kennt, "Bitte an der Kassa nachsehen, ob Tisch 5 bestellt ist." (nicht in der Wortliste): "Lütfen kasada kontrol edin: Masa 5 sipariş edildi mi?". Als Frage gebaut, damit "Masa 5" keine Endung braucht. Passt das?',
    'handheldCardListenError': 'Rote Zeile in der Karte "Handgeräte", wenn die Kassa im WLAN nicht lauschen kann (nicht in der Wortliste): "Kasa Wi-Fi ağında dinleyemiyor. El terminalleri şu anda bağlanamıyor.". Passt "dinlemek" für "lauschen"?',
    'handheldRefusedCounting': 'Satz am Handgerät, wenn die Kassa gerade die Lade zählt (nicht in der Wortliste, neu): "Die Kassa macht gerade den Tagesabschluss. Bitte kurz warten.": "Kasa şu anda gün sonu kapanışı yapıyor. Lütfen kısa süre bekleyin.". Passt das?',
    'handheldPayTooLittle': 'Satz am Handgerät, wenn Gegeben unter der Summe liegt (nicht in der Wortliste, neu): "Gegeben ist weniger als der Betrag.": "Verilen tutar ödenecek tutardan az.". Passt das?',
    'handheldPayOpen': 'Zeile über "Zahlen" am Handgerät, "Offen · 61,00 €" (nicht in der Wortliste, neu): "Açık". Passt das für den offenen Betrag, oder besser "Kalan"?',
    'handheldSplitCount': 'Zahl am Ende einer Zeile beim getrennten Zahlen am Handgerät, "2 von 3" (nicht in der Wortliste, neu): "2 / 3". Passt das?',
    'handheldSplitSum': 'Zeile über "Weiter" beim getrennten Zahlen am Handgerät, "Dieser Bon: 2 Stück" (nicht in der Wortliste, neu; "Bon" wie bei "Diese Rechnung"): "Bu hesap: 2 adet". Passt das?',
    'handheldSplitLess': 'Für den Bildschirmleser an der Zahl "2 von 3" (nicht in der Wortliste, neu): "Bir adet geri". Passt das?',
    'handheldPayBooking': 'Haupttaste bei "Bar" am Handgerät, solange die Zahlung unterwegs ist, "Wird gebucht …" (Wortliste): "Kaydediliyor …". Passt das?',
    'handheldPayWaiting': 'Gesperrte Haupttaste bei "Bar" am Handgerät ohne Verbindung, "Warte auf die Kassa …" (nicht in der Wortliste; wie der zweite Teil von "Noch nicht in der Küche. Warte auf die Kassa …"): "Kasa bekleniyor …". Passt das?',
    'handheldCardAtRegister': 'Kleiner Satz über der Haupttaste bei "Bar" am Handgerät, "Karte bitte an der Kassa." (Wortliste): "Kart lütfen kasada.". Passt das?',
    'handheldPaidPrinting': 'Satz auf "Bezahlt" am Handgerät, "Der Bon wird an der Kassa gedruckt." (Wortliste): "Fiş kasada yazdırılıyor.". Passt das?',
    'handheldPaidOfflinePrinting': 'Satz auf "Bezahlt" am Handgerät, wenn der Code nach fünf Sekunden nicht kam, "Kein Internet. Der Bon wird an der Kassa gedruckt." (nicht in der Wortliste; zweiter Satz aus der Wortliste): "İnternet yok. Fiş kasada yazdırılıyor.". Passt das?',
    'handheldPaidScan': 'Satz unter dem QR-Code auf "Bezahlt" am Handgerät, "Der Gast scannt den Code." (nicht in der Wortliste): "Misafir kodu okutur.". Passt das?',
    'handheldPaidTitle': 'Kopf von "Bezahlt" am Handgerät, "Tisch 5 · Bon 1042" (nicht in der Wortliste; "Bon" wie bei den anderen Sätzen zum Beleg am Handgerät): "{name} · Fiş {number}". Passt das?',
    'handheldPaidDone': 'Kurzer Satz über den Tischen am Handgerät nach "Fertig", "Tisch 5: bezahlt." (nicht in der Wortliste; "bezahlt" wie "Bezahlt" der Wortliste): "{name}: ödendi.". Passt das?',
    'handheldPayInDoubt': 'Satz über dem Balken der Bestellung am Handgerät, wenn "Abschließen" auf "Bar" ohne Antwort blieb, "Ob die Zahlung gebucht ist, zeigt sich, sobald die Kassa antwortet." (nicht in der Wortliste; gebaut wie der Satz zum "Bestellen" ohne Antwort): "Ödemenin kaydedilip kaydedilmediği, kasa yanıt verir vermez görünecek.". Passt das?',
    'handheldPayLineSent': 'Zeile über den Tischen am Handgerät, "Tisch 5: Ob die Zahlung gebucht ist, …" (nicht in der Wortliste; wie der Satz über dem Balken, mit dem Tisch davor): "{name}: Ödemenin kaydedilip kaydedilmediği, kasa yanıt verir vermez görünecek.". Passt das?',
    'handheldPayLinePaid': 'Zeile über den Tischen am Handgerät, "Tisch 5: bezahlt. Rückgeld 1,60 €" (nicht in der Wortliste; "bezahlt" und "Rückgeld" wie an der Kassa): "{name}: ödendi. Para üstü {change}". Passt das?',
    'handheldPayLineNotPaid': 'Zeile über den Tischen am Handgerät, "Tisch 5 ist noch nicht bezahlt. Bitte noch einmal abschließen." (nicht in der Wortliste; die Taste heißt wie an der Kassa "Abschließen"): "{name} henüz ödenmedi. Lütfen tekrar “Tamamla”ya dokunun.". Passt das?',
    'handheldPayLineCheck': 'Zeile über den Tischen am Handgerät, wenn eine Zahlung älter als sechs Stunden ist und die Kassa sie nicht mehr kennt, "Bitte an der Kassa nachsehen, ob Tisch 5 bezahlt ist." (nicht in der Wortliste; gebaut wie der Satz zum "Bestellen"): "Lütfen kasada kontrol edin: {name} ödendi mi?". Passt das?',
    'handheldPayLineShow': 'Taste in der Zeile "Tisch 5: bezahlt. …", "Beleg zeigen" (Wortliste): "Fişi göster". Passt das?',
    'handheldPayLineOk': 'Taste in der Zeile "… ist noch nicht bezahlt." am Handgerät, "Verstanden" (nicht in der Wortliste): "Anladım". Passt das?',
    'handheldPayLineMore': 'Taste unter drei Zeilen über den Tischen am Handgerät, "+ 2 weitere" (nicht in der Wortliste; Mehrzahl): "{count, plural, other{+ {count} tane daha}}". Passt das?',
    'handheldSettlementReload': 'Taste unten in "Meine Abrechnung" am Handgerät, "Neu laden" (Wortliste): "Yenile". Passt das?',
    'handheldSettlementNoAnswer': 'Satz in "Meine Abrechnung" am Handgerät, wenn die Kassa nicht antwortet, "Keine Antwort von der Kassa." (nicht in der Wortliste; erster Satz von "Keine Antwort von der Kassa. Der Stand zeigt, was gilt."): "Kasadan yanıt yok.". Passt das?',
    'handheldSettlementPrinting': 'Satz in "Meine Abrechnung" am Handgerät nach "Drucken", "Die Abrechnung wird an der Kassa gedruckt." (nicht in der Wortliste; gebaut wie "Der Bon wird an der Kassa gedruckt.", "Abrechnung" wie "Meine Abrechnung"): "Hesap özeti kasada yazdırılıyor.". Passt das?',
    'handheldPaidPrintAtRegister': 'Satz auf "Bezahlt" am Handgerät, wenn der Code nicht kam und der Druck nicht verlangt werden konnte (keine Verbindung oder Absage der Kassa), "Bitte den Bon an der Kassa drucken." (nicht in der Wortliste; gebaut wie "Bitte an der Kassa kassieren."): "Lütfen fişi kasada yazdırın.". Passt das?',
    'handheldPayNotStored': 'Satz bei "Bar" am Handgerät, wenn sein eigener Speicher die Zahlung nicht festhalten kann, "Das Handgerät konnte die Zahlung nicht festhalten. Bitte an der Kassa kassieren." (nicht in der Wortliste; zweiter Satz aus der Wortliste): "El cihazı ödemeyi kaydedemedi. Lütfen kasada tahsil edin.". Passt das?',
    'tablesHandheldReceiptMissing': 'Zeile über den Tischen an der Kassa, "Bon 1042 für Tisch 5 vom Handgerät ist nicht gedruckt." (nicht in der Wortliste; "Bon" wie überall): "El cihazından {name} için {number} numaralı fiş yazdırılmadı.". Passt das, auch die Stelle von {name} und {number}?',
    'tablesHandheldReceiptMissingPlain': 'Wie die Zeile davor, ohne Tisch, "Bon 1042 vom Handgerät ist nicht gedruckt." (nicht in der Wortliste): "El cihazından {number} numaralı fiş yazdırılmadı.". Passt das?',
  },
  'ar': {
    'orderSplitRow':
        'Satz für den Bildschirmleser je Zeile beim Aufteilen (abgeleitet): '
        '"1 × Huhn Bowl، XXL، 11,90 يورو، على الطاولة، اللمس ينقل إلى هذه '
        'الفاتورة". Bitte lesen, auch die Reihenfolge mit dem Betrag.',
    'bonsDeposit':
        'Pfand (für Flaschen) heißt überall "تأمين". Passt das für '
        'Flaschenpfand? "رهن" wäre falsch (heißt Pfand im Sinn von '
        'Verpfändung).',
    'kassaItemCount':
        'Neu: eigene Form für 0 Artikel ("لا أصناف") statt "0 صنف". Bitte '
        'alle Formen ansehen.',
    'kitchenVoided':
        'Überschrift STORNO am Küchenbon. "إلغاء" heißt auch "Abbrechen" '
        '(Taste).',
    'closeFloatTitle':
        'Wechselgeld heißt überall "الفكة", Rückgeld überall "الباقي".',
    'shellTabKassa': 'Der Reiter "Kassa" heißt "البيع" (Verkauf). Passt das?',
    'orderCancelAllQuestion':
        'Rückfrage vor "Alles Offene stornieren" mit der Zahl der Stück: '
        'eigene Formen für 1 und 2, sonst "إلغاء كل القطع المفتوحة (4)؟". '
        'Bitte alle Formen ansehen.',
    'orderSplitBill':
        'Bon und Rechnung heißen beide "فاتورة"; die rechte Spalte beim '
        'Aufteilen ist "هذه الفاتورة". Ist das klar genug?',
    'orderPayDone':
        'Taste "Fertig" nach dem Bezahlen einer Bestellung: nur "تم". Ist '
        'das als Taste klar, oder besser "إنهاء"?',
    'unclearOrderEffectOpen':
        'Bei "Nein": "يبقى {name} مفتوحًا ويمكن تحصيله من جديد" (bleibt '
        'offen, lässt sich neu kassieren). Heißt "مفتوح" hier klar "noch '
        'nicht bezahlt"?',
    'orderMoveNoFreeTable':
        'Im Blatt "Tisch wechseln", wenn alle Tische besetzt sind: "لا توجد '
        'طاولة فارغة" (leer). Besser "متاحة" (verfügbar)?',
    'bonsLogMoved':
        'Protokoll: "طاولة 5 أصبحت الآن طاولة 8" (weiblich wie "طاولة"). Bei '
        'der Theke ("الكاونتر", männlich) wäre es "أصبح". Stört das?',
    'bonsOrderOpen':
        'Zustand einer Bestellung in der Liste: "مفتوح" (männlich, zu '
        '"طلب"). Passt das neben "مدفوع" und "ملغى"?',
    'kitchenCourseHold':
        'Dicke Überschrift am Zettel über den Zeilen eines wartenden Gangs: '
        '"الطبق 2: انتظار". Ist "انتظار" in der Küche üblich?',
    'kitchenCall':
        'Großes Wort auf dem Zettel, wenn ein Gang abgerufen wird: "ابدأ". '
        'Ist das in der Küche üblich?',
    'kitchenStationSchank':
        'Station "Schank" (Ausschank für Getränke): "ركن المشروبات". Passt '
        'das?',
    'stationSchank': 'Name der Station "Schank" (Ausschank) in Hinweisen: "ركن المشروبات". Passt das?',
    'stationCold': 'Name der Station "Kalte Küche" in Hinweisen: "المطبخ البارد". Passt das?',
    'stationAdd': 'Taste "Weitere Station": "محطة أخرى". Passt das?',
    'stationPrints': 'Überschrift "Druckt" über "Am Bondrucker" und "Eigener Drucker": "تطبع". Passt das?',
    'stationOwnPrinter': 'Taste "Eigener Drucker" (eine Station druckt an einem eigenen Gerät): "طابعة خاصة". Passt das?',
    'stationCategories': 'Überschrift der Kategorien mit Stationen: "المحطة لكل فئة". Passt das?',
    'courseSetting': 'Schalter "Gänge": "الأطباق" (Wortliste: Gang = طبق). Passt das als Name eines Schalters?',
    'courseBlocked': 'Satz unter dem Schalter "Gänge" mit allen sechs Mehrzahlformen. Bitte jede Form lesen.',
    'courseCall': 'Große Taste "2. Gang abrufen": "ابدأ الطبق 2" (Wortliste). Passt "ابدأ" für den Abruf?',
    'courseCalledLog': 'Satz im Protokoll: "تم بدء الطبق 2" (nicht in der Wortliste, aus der Wortliste abgeleitet). Passt das?',
    'courseCallFailed': 'Satz unter der Taste, wenn der Abruf nicht gespeichert wurde: "لم يتم حفظ بدء الطبق. حاول مرة أخرى." (nicht in der Wortliste). Passt das?',
    'courseWaitingMark': 'Marke an einer bestellten Zeile, deren Gang noch nicht abgerufen ist: "ينتظر · الطبق 2" (Wortliste: "الطبق 2 ينتظر").',
    'orderCancelAllNew': 'Zweiter Satz der Rückfrage "Alles Offene stornieren", wenn es Zeilen unter "Neu" gibt (nicht in der Wortliste, abgeleitet): "يسقط معها سطر واحد تحت «جديد»: 1 × Cola." Bitte jede Form lesen.',
    'soldOutLockToday': 'Schalter im Blatt "Stornieren" unter dem Grund "Ist aus" (sperrt den Artikel für heute): "إيقاف البيع لهذا اليوم" (nicht in der Wortliste, abgeleitet). Passt das?',
    'soldOutCloseHint': 'Satz im Abschluss vor "Jetzt abschließen": "صنفان نفدا اليوم ويعودان غدًا." (mit allen sechs Mehrzahlformen) (nicht in der Wortliste, abgeleitet). Bitte jede Form lesen.',
    'soldOutLockFailed': 'Hinweis nach einem Storno mit "Für heute sperren", wenn das Sperren scheitert: "تم الإلغاء. لم يتم إيقاف بيع الصنف." (nicht in der Wortliste, abgeleitet). Passt das?',
    'openOrdersNotice': 'Hinweis im Imbiss über dem Bon: "طلب واحد مفتوح", "طلبان مفتوحان", "{count} طلبات مفتوحة" usw. (abgeleitet, alle sechs Formen). Passt das?',
    'openOrdersOpen': 'Taste im Hinweis über dem Bon im Imbiss: "فتح" (abgeleitet). Passt das?',
    'openOrdersBack': 'Taste oben in der Übersicht der offenen Bestellungen im Imbiss: "العودة إلى البيع" (abgeleitet; "Kassa" heißt in der Leiste "البيع"). Passt das?',
    'orderDoneToast': 'Satz, wenn eine Bestellung zu Ende ist, ohne dass jemand zahlt: "تم إنهاء الطاولة 2." (abgeleitet; Passiv, damit das Verb nicht zum Geschlecht von "الطاولة" und "الكاونتر" passen muss). Passt das?',
    'roomEmptyHint': 'Satz in der Karte "Räume", solange es keinen Raum gibt (nicht in der Wortliste, abgeleitet). Passt das?',
    'roomRemoveQuestion': 'Rückfrage vor "Raum entfernen" (nicht in der Wortliste, abgeleitet): Name des Raums in der Bediensprache, Passt das?',
    'roomRemoveBlocked': 'Satz statt der Rückfrage, wenn im Raum eine Bestellung offen ist (nicht in der Wortliste, nach "stationRemoveBlocked" abgeleitet). Passt das?',
    'roomTabBusy': 'Satz für Vorlese-Hilfen auf der Taste eines Raums (nicht in der Wortliste, abgeleitet): "Gastgarten, 2 Tische besetzt". Passt "besetzt" und die Mehrzahl?',
    'roomTablesHint': 'Satz in der Karte "Tische", solange es Räume gibt, statt der Zahl der Tische (nicht in der Wortliste, abgeleitet). Passt das?',
    'planArrangeHint': 'Satz oben beim Anordnen des Tischplans (nicht in der Wortliste, abgeleitet): "Tisch antippen, dann den Platz antippen." Passt das?',
    'planNoSpace': 'Kurzer Satz beim Anordnen, wenn der Tisch an der Stelle nicht passt (nicht in der Wortliste, abgeleitet): "Hier ist kein Platz." Passt das?',
    'planShapeSquare': 'Name der Form eines Tischs im Plan, ein Feld, eckig (nicht in der Wortliste): "Quadrat". Passt das?',
    'planShapeRound': 'Name der Form eines Tischs im Plan, ein Feld, rund (nicht in der Wortliste): "Rund". Passt das?',
    'planShapeWide': 'Name der Form eines Tischs im Plan, zwei Felder breit (nicht in der Wortliste): "Quer". Passt das?',
    'planShapeTall': 'Name der Form eines Tischs im Plan, zwei Felder hoch (nicht in der Wortliste): "Hoch". Passt das?',
    'planSelected': 'Wort für Vorlese-Hilfen auf dem gewählten Tisch beim Anordnen (nicht in der Wortliste): "gewählt". Passt das?',
    'planCell': 'Text für Vorlese-Hilfen auf einem freien Feld beim Anordnen (nicht in der Wortliste, abgeleitet): "Spalte 4, Reihe 3". Passt das?',
    'allergenSave': 'Taste unten im Blatt der Allergene (nicht in der Wortliste): "Speichern". Passt das Wort?',
    'allergenSaveNone': 'Taste unten im Blatt der Allergene, wenn kein Schalter an ist (nicht in der Wortliste, abgeleitet): "Speichern: keine Allergene". Passt das?',
    'allergenReset': 'Umrandete Taste im Blatt der Allergene (nicht in der Wortliste, abgeleitet): "Wieder auf nicht erfasst". Passt das?',
    'allergenResetQuestion': 'Rückfrage im Blatt der Allergene nach "Wieder auf nicht erfasst" (nicht in der Wortliste, abgeleitet): "Die erfassten Allergene löschen? Der Artikel steht dann wieder auf Nicht erfasst." Passt das?',
    'allergenPrinted': 'Kurzer Hinweis nach dem Druck der Allergenliste (nicht in der Wortliste, abgeleitet): "Allergenliste gedruckt." Passt das?',
    'allergenNameA': 'Name des Allergens A (Glutenhaltiges Getreide) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameB': 'Name des Allergens B (Krebstiere) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameC': 'Name des Allergens C (Ei) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameD': 'Name des Allergens D (Fisch) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameE': 'Name des Allergens E (Erdnuss) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameF': 'Name des Allergens F (Soja) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameG': 'Name des Allergens G (Milch oder Laktose) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameH': 'Name des Allergens H (Schalenfrüchte) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameL': 'Name des Allergens L (Sellerie) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameM': 'Name des Allergens M (Senf) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameN': 'Name des Allergens N (Sesam) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameO': 'Name des Allergens O (Sulfite) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameP': 'Name des Allergens P (Lupinen) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenNameR': 'Name des Allergens R (Weichtiere) in der Bediensprache, aus der Wortliste der Aufgabe; Fachwort, bitte prüfen. Passt das?',
    'allergenSoldOutNone': 'Satz im Blatt nach einem langen Tipp auf einen Artikel (nicht in der Wortliste, abgeleitet): "Keine der 14 Hauptallergene (laut Speisekarte)". Passt das?',
    'allergenSoldOutUnknown': 'Satz im Blatt nach einem langen Tipp auf einen Artikel (nicht in der Wortliste, abgeleitet aus "Allergene" und "Nicht erfasst"): "Allergene nicht erfasst". Passt das?',
    'handOverDone': 'Hinweis nach "Tisch übergeben" ("Tisch 5 gehört jetzt Anna."): "{name} أصبحت الآن مع {to}." Bitte lesen, auch ob "طاولة" und "الكاونتر" in dieser Form passen.',
    'orderLogHandedOver': 'Protokoll "Übergeben von A an B": "تم التسليم من {from} إلى {to}". Bitte lesen, auch mit Namen in lateinischer Schrift.',
    'staffCardAccessOwn': 'Taste in der Karte "Mitarbeiter" (nicht in der Wortliste, abgeleitet): "المسؤول فقط". Passt das?',
    'tablesNotYours': 'Kurzer Hinweis "Tisch 5 gehört Anna." in der Übersicht: "{name} من مسؤولية {owner}." Bitte lesen, auch mit Namen in lateinischer Schrift.',
    'stationPrinterSearch': 'Taste "Drucker suchen" in der Auswahl des Druckers einer Station (nicht in der Wortliste, abgeleitet): "البحث عن طابعة". Passt das?',
    'settlementTotal': 'Zeile "Zusammen" im Blatt "Abrechnung" (nicht in der Wortliste, abgeleitet): "المجموع". Passt das?',
    'settlementOpenTables': 'Zahl in der Zeile "Noch offen" (nicht in der Wortliste, abgeleitet): "3 Tische". Bitte jede Form lesen: "{count, plural, zero{لا طاولات} one{طاولة واحدة} two{طاولتان} few{{count} طاولات} many{{count} طاولة} other{{count} طاولة}}". Passt das?',
    'settlementTipOwed': 'Satz unter "Bar abzugeben" (nicht in der Wortliste, abgeleitet): "Du bekommst noch 3,20 € Trinkgeld.": "ما زال لك {amount} من البقشيش.". Passt das?',
    'settlementTipOwedFor': 'Satz unter "Bar abzugeben" beim Chef (nicht in der Wortliste, abgeleitet): "Anna bekommt noch 3,20 € Trinkgeld.": "ما زال لـ{name} مبلغ {amount} من البقشيش.". Passt das?',
    'settlementStaffToday': 'Titel der Karte im Abschluss (nicht in der Wortliste, aus "Mitarbeiter" abgeleitet): "الموظفون اليوم". Passt das?',
    'settlementPrinted': 'Kurzer Hinweis nach dem Druck der Abrechnung (nicht in der Wortliste, aus "Abrechnung" abgeleitet): "Abrechnung gedruckt.": "تمت طباعة التسوية.". Passt das?',
    'handOverAllDone': 'Hinweis nach "Alle übergeben" (nicht in der Wortliste, nach "handOverDone" gebaut): "3 Tische gehören jetzt Chef." Bitte jede Form lesen: "{count, plural, one{أصبحت طاولة واحدة الآن مع {to}.} two{أصبحت طاولتان الآن مع {to}.} few{أصبحت {count} طاولات الآن مع {to}.} many{أصبحت {count} طاولة الآن مع {to}.} other{أصبحت {count} طاولة الآن مع {to}.}}". Passt das?',
    'handOverAllSkipped': 'Zusatz nach "Alle übergeben" (nicht in der Wortliste, abgeleitet): "1 nicht: Kartenzahlung offen.": "{n} لم تُسلَّم: دفع البطاقة مفتوح.". Passt das?',
    'settingsAccessAll': 'Taste "Alle" in der Karte "Mitarbeiter" (wer darf einen besetzten Tisch öffnen): hier steht der alte Text der Einstellungen "الجميع", die Wortliste nennt für "Alle" aber "الكل". Soll die Taste "الكل" heißen? Der alte Schlüssel bleibt, er steht auch an anderen Stellen der Einstellungen.',
    'setupHandheldHint': 'Kleine Zeile unter "Als Handgerät verbinden" (nicht in der Wortliste, abgeleitet): "باستخدام الرمز من الكاشير". Passt das?',
    'handheldPaired': 'Satz nach dem Scannen mit Namen in lateinischer Schrift und Zahl: "تم الاتصال بـ {name}. هذا الجهاز هو الجهاز المحمول {number}." Bitte lesen.',
    'handheldCameraDenied': 'Satz, wenn die App die Kamera nicht verwenden darf ("Kassa" ist der Name der App): "لا يُسمح لتطبيق Kassa باستخدام الكاميرا.". Passt das?',
    'handheldScanAgain': 'Taste "Noch einmal scannen" (nicht in der Wortliste): "امسح مرة أخرى". Passt das?',
    'handheldCardHelp': 'Satz oben in der Karte "Handgeräte" (nicht in der Wortliste): "يأخذ النُّدُل الطلبات عند الطاولة بالهاتف. يجب أن يبقى الكاشير قيد التشغيل.". Passt das?',
    'handheldCardLastSeen': 'Graue Zeile bei einem getrennten Handgerät mit Uhrzeit in lateinischen Ziffern: "آخر ظهور الساعة {time}". Bitte lesen.',
    'handheldPairHint': 'Satz im Blatt mit dem QR-Code; "Kassa" ist der Name der App in lateinischer Schrift: "على الجهاز المحمول افتح Kassa، واضغط على «الاتصال كجهاز محمول» ثم امسح هذا الرمز.". Passt das?',
    'handheldPinPaused': 'Hinweis am Handgerät nach fünf falschen PINs, zählt herunter, Zahl in lateinischen Ziffern (nicht in der Wortliste, abgeleitet): "رموز PIN خاطئة كثيرة. تبقّت 60 ثانية." Bitte jede Form lesen.',
    'handheldCounterNew': 'Breite Taste mit Plus unter den Tischen am Handgerät, "+ Bestellung an der Theke" (nicht in der Wortliste, abgeleitet): "طلب عند الكاونتر". Passt das?',
    'handheldNewCount': 'Für den Bildschirmleser, Punkt mit Zahl an einer Kachel ("2 Artikel unter Neu", nicht in der Wortliste): Bitte jede Form lesen.',
    'handheldTabOrdered': 'Reiter in der Bestellung am Handgerät, "Bestellt (4)" mit Zahl in lateinischen Ziffern (abgeleitet von "Bestellt"): "تم الطلب (4)". Bitte lesen.',
    'handheldPlaced': 'Kurzer Satz nach "Bestellen" über den Tischen, "Tisch 5: bestellt." (nicht in der Wortliste): "طاولة 5: تم الطلب.". Passt das?',
    'handheldRefusedMenuChanged': 'Satz, wenn die Kassa "Bestellen" wegen einer geänderten Speisekarte ablehnt (nicht in der Wortliste): "تغيّرت القائمة. يرجى المراجعة وإرسال الطلب مرة أخرى.". Passt das?',
    'handheldRefusedLocked': 'Satz "An Tisch 5 läuft eine Kartenzahlung." (nicht in der Wortliste): "يجري دفع بالبطاقة عند طاولة 5.". Passt das?',
    'handheldRefusedChanged': 'Satz "Der Tisch hat sich geändert." (auch für die Theke; nicht in der Wortliste): "تغيّرت الطاولة.". Passt das?',
    'handheldNoAnswer': 'Satz am Handgerät, wenn ein Auftrag ohne Antwort blieb und die Kassa ihn nicht kennt (nicht in der Wortliste): "لا رد من الكاشير. الحالة المعروضة هي المعتمدة.". Passt das?',
    'handheldInterimSent': 'Hinweis nach "Zwischenrechnung" am Handgerät (nicht in der Wortliste, mit "لـ" vor dem Namen des Tischs): "تُطبع الفاتورة المؤقتة لـطاولة 5 عند الكاشير.". Passt das?',
    'handheldRefusedTableTaken': 'Satz "Tisch 7 ist besetzt." (weiblich wie طاولة; für eine Theke passt es nicht, kommt aber nur bei Tischen): "طاولة 7 مشغولة.". Passt das?',
    'handheldStaleAt': 'Zeile im roten Balken ohne Verbindung, "Stand von 19:42" (nicht in der Wortliste, Uhrzeit in lateinischen Ziffern): "الحالة حتى 19:42". Passt das?',
    'handheldPlaceWaiting': 'Gesperrte Taste "Bestellen" ohne Verbindung (nicht in der Wortliste): "لم يصل إلى المطبخ بعد. بانتظار الكاشير …". Passt das?',
    'handheldInDoubt': 'Satz, wenn "Bestellen" ohne Antwort blieb (nicht in der Wortliste): "سيتبيّن ما إذا كان الطلب قد وصل فور رد الكاشير.". Passt das?',
    'handheldNotPlacedYet': 'Hinweis nach dem Klären, "Tisch 5 ist noch nicht bestellt. …" (nicht in der Wortliste; die Taste heißt "إرسال الطلب"): "طاولة 5 لم يُطلب بعد. يرجى النقر على «إرسال الطلب» مرة أخرى.". Passt das, auch für die Theke?',
    'handheldNotFound': 'Zweiter Satz nach "لم يُعثر على الكاشير." (nicht in der Wortliste): "هل الكاشير يعمل وعلى نفس شبكة Wi-Fi؟". Passt das?',
    'handheldRemoved': 'Satz, wenn das Handgerät an der Kassa entfernt wurde (nicht in der Wortliste): "لم يعد هذا الجهاز المحمول مسجّلًا لدى الكاشير.". Passt das?',
    'handheldSignInAgain': 'Hinweis an der PIN, wenn die Kassa die Anmeldung beendet hat (nicht in der Wortliste): "يرجى تسجيل الدخول من جديد.". Passt das?',
    'handheldCheckIfPlaced': 'Hinweis nach dem Klären eines alten "Bestellen" (älter als sechs Stunden), wenn die Kassa den Auftrag nicht mehr kennt, "Bitte an der Kassa nachsehen, ob Tisch 5 bestellt ist." (nicht in der Wortliste): "يرجى التحقق لدى الكاشير مما إذا كان طاولة 5 قد طُلب.". Auch für die Theke? Passt das?',
    'handheldCardListenError': 'Rote Zeile in der Karte "Handgeräte", wenn die Kassa im WLAN nicht lauschen kann (nicht in der Wortliste): "لا يستطيع الكاشير الاستماع في شبكة Wi-Fi. الأجهزة المحمولة لا تتصل حاليًا.". Passt "الاستماع" für "lauschen"?',
    'handheldRefusedCounting': 'Satz am Handgerät, wenn die Kassa gerade die Lade zählt (nicht in der Wortliste, neu): "Die Kassa macht gerade den Tagesabschluss. Bitte kurz warten.": "الكاشير يقوم الآن بإغلاق اليوم. يرجى الانتظار قليلاً.". Passt das?',
    'handheldPayTooLittle': 'Satz am Handgerät, wenn Gegeben unter der Summe liegt (nicht in der Wortliste, neu): "Gegeben ist weniger als der Betrag.": "المبلغ المدفوع أقل من المستحق.". Passt das?',
    'handheldPayOpen': 'Zeile über "Zahlen" am Handgerät, "Offen · 61,00 €" (nicht in der Wortliste, neu): "المتبقي" (das Verbleibende). Passt das für den offenen Betrag?',
    'handheldSplitCount': 'Zahl am Ende einer Zeile beim getrennten Zahlen am Handgerät, "2 von 3" (nicht in der Wortliste, neu): "2 من 3". Passt das?',
    'handheldSplitSum': 'Zeile über "Weiter" beim getrennten Zahlen am Handgerät, "Dieser Bon: 2 Stück" (nicht in der Wortliste, neu; "Bon" wie bei "Diese Rechnung"; Mehrzahl nach den arabischen Formen): "هذه الفاتورة: قطعتان". Passt das?',
    'handheldSplitLess': 'Für den Bildschirmleser an der Zahl "2 von 3" (nicht in der Wortliste, neu): "إرجاع قطعة واحدة". Passt das?',
    'handheldPayBooking': 'Haupttaste bei "Bar" am Handgerät, solange die Zahlung unterwegs ist, "Wird gebucht …" (Wortliste): "جارٍ التسجيل …". Passt das?',
    'handheldPayWaiting': 'Gesperrte Haupttaste bei "Bar" am Handgerät ohne Verbindung, "Warte auf die Kassa …" (nicht in der Wortliste; wie der zweite Teil von "Noch nicht in der Küche. Warte auf die Kassa …"): "بانتظار الكاشير …". Passt das?',
    'handheldCardAtRegister': 'Kleiner Satz über der Haupttaste bei "Bar" am Handgerät, "Karte bitte an der Kassa." (Wortliste): "البطاقة عند الكاشير من فضلك.". Passt das?',
    'handheldPaidPrinting': 'Satz auf "Bezahlt" am Handgerät, "Der Bon wird an der Kassa gedruckt." (Wortliste): "تتم طباعة الإيصال عند الكاشير.". Passt das?',
    'handheldPaidOfflinePrinting': 'Satz auf "Bezahlt" am Handgerät, wenn der Code nach fünf Sekunden nicht kam, "Kein Internet. Der Bon wird an der Kassa gedruckt." (nicht in der Wortliste; zweiter Satz aus der Wortliste): "لا يوجد إنترنت. تتم طباعة الإيصال عند الكاشير.". Passt das?',
    'handheldPaidScan': 'Satz unter dem QR-Code auf "Bezahlt" am Handgerät, "Der Gast scannt den Code." (nicht in der Wortliste): "يمسح الضيف الرمز.". Passt das?',
    'handheldPaidTitle': 'Kopf von "Bezahlt" am Handgerät, "Tisch 5 · Bon 1042" (nicht in der Wortliste; "Bon" wie bei den anderen Sätzen zum Beleg am Handgerät): "{name} · الإيصال {number}". Passt das?',
    'handheldPaidDone': 'Kurzer Satz über den Tischen am Handgerät nach "Fertig", "Tisch 5: bezahlt." (nicht in der Wortliste; "bezahlt" wie "Bezahlt" der Wortliste): "{name}: تم الدفع.". Passt das?',
    'handheldPayInDoubt': 'Satz über dem Balken der Bestellung am Handgerät, wenn "Abschließen" auf "Bar" ohne Antwort blieb, "Ob die Zahlung gebucht ist, zeigt sich, sobald die Kassa antwortet." (nicht in der Wortliste; gebaut wie der Satz zum "Bestellen" ohne Antwort): "سيتبيّن ما إذا كانت الدفعة قد سُجّلت فور رد الكاشير.". Passt das?',
    'handheldPayLineSent': 'Zeile über den Tischen am Handgerät, "Tisch 5: Ob die Zahlung gebucht ist, …" (nicht in der Wortliste; wie der Satz über dem Balken, mit dem Tisch davor): "{name}: سيتبيّن ما إذا كانت الدفعة قد سُجّلت فور رد الكاشير.". Passt das?',
    'handheldPayLinePaid': 'Zeile über den Tischen am Handgerät, "Tisch 5: bezahlt. Rückgeld 1,60 €" (nicht in der Wortliste; "bezahlt" und "Rückgeld" wie an der Kassa): "{name}: تم الدفع. الباقي {change}". Passt das?',
    'handheldPayLineNotPaid': 'Zeile über den Tischen am Handgerät, "Tisch 5 ist noch nicht bezahlt. Bitte noch einmal abschließen." (nicht in der Wortliste; die Taste heißt wie an der Kassa "Abschließen"): "{name} لم يُدفع بعد. يرجى النقر على «إتمام» مرة أخرى.". Passt das?',
    'handheldPayLineCheck': 'Zeile über den Tischen am Handgerät, wenn eine Zahlung älter als sechs Stunden ist und die Kassa sie nicht mehr kennt, "Bitte an der Kassa nachsehen, ob Tisch 5 bezahlt ist." (nicht in der Wortliste; gebaut wie der Satz zum "Bestellen"): "يرجى التحقق لدى الكاشير مما إذا كان {name} قد دُفع.". Passt das?',
    'handheldPayLineShow': 'Taste in der Zeile "Tisch 5: bezahlt. …", "Beleg zeigen" (Wortliste): "عرض الإيصال". Passt das?',
    'handheldPayLineOk': 'Taste in der Zeile "… ist noch nicht bezahlt." am Handgerät, "Verstanden" (nicht in der Wortliste): "حسنًا". Passt das?',
    'handheldPayLineMore': 'Taste unter drei Zeilen über den Tischen am Handgerät, "+ 2 weitere" (nicht in der Wortliste; Mehrzahl): "{count, plural, zero{+ {count} أسطر أخرى}one{+ سطر آخر}two{+ سطران آخران}few{+ {count} أسطر أخرى}many{+ {count} سطرًا آخر}other{+ {count} سطر آخر}}". Passt das?',
    'handheldSettlementReload': 'Taste unten in "Meine Abrechnung" am Handgerät, "Neu laden" (Wortliste): "إعادة التحميل". Passt das?',
    'handheldSettlementNoAnswer': 'Satz in "Meine Abrechnung" am Handgerät, wenn die Kassa nicht antwortet, "Keine Antwort von der Kassa." (nicht in der Wortliste; erster Satz von "Keine Antwort von der Kassa. Der Stand zeigt, was gilt."): "لا رد من الكاشير.". Passt das?',
    'handheldSettlementPrinting': 'Satz in "Meine Abrechnung" am Handgerät nach "Drucken", "Die Abrechnung wird an der Kassa gedruckt." (nicht in der Wortliste; gebaut wie "Der Bon wird an der Kassa gedruckt.", "Abrechnung" wie "Meine Abrechnung"): "تتم طباعة التسوية عند الكاشير.". Passt das?',
    'handheldPaidPrintAtRegister': 'Satz auf "Bezahlt" am Handgerät, wenn der Code nicht kam und der Druck nicht verlangt werden konnte (keine Verbindung oder Absage der Kassa), "Bitte den Bon an der Kassa drucken." (nicht in der Wortliste; gebaut wie "Bitte an der Kassa kassieren."): "الرجاء طباعة الإيصال عند الكاشير.". Passt das?',
    'handheldPayNotStored': 'Satz bei "Bar" am Handgerät, wenn sein eigener Speicher die Zahlung nicht festhalten kann, "Das Handgerät konnte die Zahlung nicht festhalten. Bitte an der Kassa kassieren." (nicht in der Wortliste; zweiter Satz aus der Wortliste): "تعذّر على الجهاز المحمول حفظ الدفع. الرجاء التحصيل عند الكاشير.". Passt das?',
    'tablesHandheldReceiptMissing': 'Zeile über den Tischen an der Kassa, "Bon 1042 für Tisch 5 vom Handgerät ist nicht gedruckt." (nicht in der Wortliste; "Bon" wie überall): "الإيصال {number} لـ{name} من الجهاز المحمول لم يُطبع.". Passt das, auch die Stelle von {name} und {number}?',
    'tablesHandheldReceiptMissingPlain': 'Wie die Zeile davor, ohne Tisch, "Bon 1042 vom Handgerät ist nicht gedruckt." (nicht in der Wortliste): "الإيصال {number} من الجهاز المحمول لم يُطبع.". Passt das?',
  },
  'sr': {
    'kitchenCall': 'Großes Wort am Küchenbon, wenn ein Gang abgerufen wird: "KRENI" (= los, fang an). Verstehen Köche das so, oder sagt man in der Küche anders?',
    'kitchenCourseHold': '"2. JELO: ČEKAJ" für "2. GANG: WARTEN". Ist "jelo" für "Gang" klar (nicht verwechselt mit einem einzelnen Gericht)?',
    'courseSetting': 'Schalter "Gänge" heißt "Redosled jela" (Reihenfolge der Speisen). Passt das, oder lieber "Sledovi"?',
    'courseCall': 'Taste "2. Gang abrufen" = "Pokreni 2. jelo" (starte). Natürlich für Kellner?',
    'orderRound': '"Runde" = "Tura". Üblich in Serbien für eine Bestellrunde?',
    'closeFloatTitle': '"Wechselgeld" (Geld am Morgen in der Lade) = "Sitniš". Sagt man an der Kasse eher "depozit" oder "početno stanje"?',
    'closeCashIn': 'Bargeld einlegen = "Polog gotovine", entnehmen = "Podizanje gotovine". Übliche Wörter an der Kasse?',
    'kassaPlusDeposit': '"Pfand" = "kaucija" (Flaschenpfand). Richtig oder "povratna ambalaža"?',
    'tipTip': '"Trinkgeld" = "bakšiš" (umgangssprachlich, sehr üblich). Lieber das schönere "napojnica"?',
    'settingsKindImbiss': '"Imbiss" = "Brza hrana" (Fast Food). Passt das als Art der Kassa, oder lieber "Bife" / "Snek bar"?',
    'kitchenCounter': '"Theke" = "Pult" (auch "Pult 3" am Küchenbon). Oder sagt man "Šank"? ("Šank" ist schon die Station Schank.)',
    'tablesInterim': '"Zwischenrechnung" = "Predračun" (Vor-Rechnung, keine echte Rechnung). Richtig verstanden?',
    'invoiceButton': '"Rechnung an Firma" = "Faktura za firmu". Der normale Bon heißt überall "račun"; die Rechnung für Firmen "faktura". Ok?',
    'customerVatId': 'Österreichische UID = "UID broj". Serben kennen eher "PIB". Ist "UID broj" verständlich?',
    'outageTitle': '"Signatur" (RKSV) = "potpis". "Potpis ne radi od 13:05". Verständlich für Personal?',
    'bonsDeviceFailed': '"Sicherheitseinrichtung ausgefallen" = "Sigurnosni uređaj ne radi". Richtiges Wort für RKSV-Sicherheitseinrichtung?',
    'closeSignatureYear': '"Jahresbeleg der Signatur" = "Godišnji račun potpisa". Klingt etwas holprig; bessere Formulierung?',
    'closeCardAccount': '"Am Kartenkonto" = "Na kartični račun". "račun" heißt hier Bankkonto, sonst überall Bon. Verwechslung?',
    'bonsCreatedBy': '"Erstellt von Anna" = "Kreirano: Anna" (ohne Geschlecht). Natürlich genug? Gleich bei "Stornirano: {name}" und "Kasir: {name}".',
    'tablesNotYours': '"Tisch 5 gehört Anna" = "Anna vodi Sto 5" (Anna betreut Tisch 5). Passt?',
    'handOverDone':
        '"Tisch 5 gehört jetzt Anna" = "Anna sada vodi Sto 5". Passt?',
    'overviewSameAsWeekday': '"Gleich wie letzten Dienstag" = "Isto kao utorak prošle sedmice" (Wochentag im Nominativ, wegen Platzhalter). Klingt das natürlich?',
    'dateWeekdayDayMonth': 'Wochentag und Monat klein ("utorak, 17. novembar"), wie in Serbien üblich – auch am Anfang einer Überschrift. Ok?',
    'closeMonthAvailableHint': '"November geht ab 1. Dezember" umformuliert zu "Obračun za novembar biće dostupan kad se mesec završi (1. decembar)", weil sonst der Fall nicht passt. Ok?',
    'closeFirstMonthlyReport': 'Umformuliert: "Prvi mesečni obračun biće dostupan: 1. decembar." (wegen Fall des Datums). Natürlich genug?',
    'roomNameStueberl': '"Stüberl" = "Separe" (kleiner Nebenraum). Passt das?',
    'unclearNoAnswer': 'Der Menüpunkt der SumUp-App heißt hier "Prodaja". Gibt es die SumUp-App auf Serbisch? Sonst muss das englische/deutsche Wort stehen.',
    'kassaCardLoggedOut': 'Kleine Zeile unter "Kartica": "nema prijave" (keine Anmeldung bei SumUp). Klar genug?',
    'voucherStateEmpty': 'Gutschein "aufgebraucht" = "Potrošen", "eingelöst" = "Iskorišćen". Gutschein = "vaučer". Üblich?',
    'staffCardAccessOwn':
        '"Nur wer zuständig ist" = "Samo zaduženi". Klar für Kellner?',
  },
  'hr': {
    'dateMonthNovember': 'Alle 12 Monatsnamen stehen im Genitiv („studenoga“), weil sie meist in Datumsangaben stehen („17. studenoga“). Ein Schlüssel muss aber beides können. Bitte prüfen, ob das so passt.',
    'closeMonthYear': 'Wegen des Genitivs steht allein „studenoga 2026.“ statt richtig „studeni 2026.“. Sauber geht das nur mit eigenen Schlüsseln für den Monatsnamen allein (Nominativ). Ist das so lesbar?',
    'closePeriodSameYear': '„Od siječnja do listopada 2026.“ – mit Genitiv-Monaten. Passt der Satz als Überschrift?',
    'closeMonthAvailableHint': 'Umgebaut zu „Obračun studenoga moguć je od 1. prosinca, kad mjesec završi.“, damit der Genitiv passt. Klingt das natürlich?',
    'dateWeekdayMonday': 'Wochentage groß geschrieben („Ponedjeljak“), weil sie meist am Anfang einer Zeile stehen. Im Kroatischen schreibt man sie sonst klein. In Ordnung?',
    'bonsToday': '„Danas · Utorak, 17. studenoga“ – Punkt in der Mitte statt Komma, damit der große Wochentag nicht falsch wirkt. Passt das?',
    'overviewSameAsWeekday': '„Isto kao prošli tjedan (Utorak)“ – Wochentag in Klammern, weil „prošlu srijedu“ (4. Fall) mit einem Platzhalter nicht geht. Verständlich?',
    'kitchenCall': 'Großes Wort am Küchenbon, wenn ein Gang abgerufen wird: „KRENI“ (= los, anfangen). Verstehen Köche das so? Andere Idee: „POZIV“.',
    'kitchenCourseHold': '„2. SLIJED: ČEKAJ“ für einen Gang, der warten soll. Sagt man in der Küche „slijed“ für Gang, oder lieber „jelo“ (z. B. „2. JELO“)?',
    'courseSetting':
        'Schalter „Gänge“ als „Sljedovi“. Ist das für Kellner klar?',
    'settingsKitchenMode': '„Küchenbon“ heißt überall „kuhinjski listić“. Sagt man in Restaurants eher „bon za kuhinju“ oder „narudžbenica“?',
    'kassaPlusDeposit': 'Pfand auf kleinen Tasten als „ambalaža“ („+ ambalaža“), in Sätzen und am Bon als „povratna naknada“. Ist die Mischung in Ordnung?',
    'settingsDepositReturn': '„Pfand zurück“ als „Povrat ambalaže“. Passt das?',
    'kassaChange': 'Rückgeld als „Ostatak“. „Ostatak“ heißt an anderer Stelle auch „Rest“ (z. B. „Ostatak karticom“). Verwechselt man das?',
    'closeFloatTitle': 'Wechselgeld als „Polog“ (wie in kroatischen Kassen). Verstehen das Mitarbeiter in Österreich?',
    'settingsKindImbiss': 'Kassa-Art „Imbiss“ als „Zalogajnica“. Passt das, oder besser „Brza hrana“ / „Snack bar“?',
    'kassaVoucher': 'Gutschein überall als „vaučer“. Oder besser „poklon bon“?',
    'kitchenCounter': 'Theke als „Pult“ („Pult 3“). Oder lieber „Šank“? („Šank“ ist schon die Station Schank.)',
    'kitchenStationSchank': '„SCHANK“ als „ŠANK“ und „BAR“ als „BAR“. Sind die zwei Stationen so gut zu unterscheiden?',
    'stationSheetTitle': 'Station (Küche, Bar …) als „stanica“. Ist das in der Gastronomie üblich, oder besser „odjel“?',
    'bonsVoidedBy': 'Geschlecht unbekannt, darum „Stornirao/la: {name}“ (auch „Izradio/la“, „Unio/la“, „Zaključio/la“). Ist die Schreibweise mit Schrägstrich in Ordnung?',
    'tablesNotYours': '„{name} vodi {owner}.“ = „Stol 5 vodi Ana.“ (gehört). Klingt das natürlich?',
    'unclearNoAnswer': '„pod Prodaja“ – der Menüpunkt „Verkäufe“ der SumUp-App. Wie heißt er in der kroatischen SumUp-App wirklich?',
    'closeSignatureYear': '„Jahresbeleg der Signatur“ (RKSV) als „Godišnji račun potpisa“. Gibt es dafür ein besseres Wort?',
    'bonsKindZero': 'RKSV-Sonderbelege: „Nulti račun“, „Početni račun“, „Zbirni račun“, „Završni račun“. Passen die Namen?',
    'roomNameNebenraum': 'Raumnamen: Nebenraum = „Separe“, Stüberl = „Sobica“, Gastgarten = „Vrt“, Oben = „Gore“. Passt das?',
    'kassaReceiptQrCaption': 'Satz für den Gast unter dem QR-Code in der Sie-Form („Ponesite račun na mobitelu“), sonst überall Du-Form für Mitarbeiter. Richtig so?',
    'orderPlace': 'Große Taste „Bestellen“ als „Naruči“ (schickt an die Küche). Klar genug, oder besser „Pošalji“?',
    'customerVatId': 'UID als „PDV ID“. Verstehen Kunden das?',
    'discountHeight': 'Überschrift „Höhe“ (wie viel Rabatt) als „Visina“. Oder besser „Iznos popusta“ / „Koliko“?',
  },
  'hi': {
    'shellTabKassa': 'Reiter "Kassa" heißt "बिलिंग" (Billing). "काउंटर" habe ich nicht genommen, weil "काउंटर" schon "Theke" ist. Passt das?',
    'settingsRegister': 'Karte "Kassa" in den Einstellungen = "बिलिंग". Gleich wie der Reiter. Passt das?',
    'outageKeepsWorking': '"Kassa" (die App/das Gerät) steht in lateinischer Schrift und ist weiblich behandelt ("चालू रहेगी"). Klingt das natürlich?',
    'kassaCancel': '"Abbrechen" = "कैंसल", damit es sich von Storno = "रद्द" unterscheidet. Ist das gut?',
    'kassaGiven': '"Gegeben" = "मिले" (erhalten). Kurz genug und klar?',
    'kassaChange': '"Rückgeld" = "वापसी". Oder lieber "बाकी पैसे" / "चेंज"?',
    'kassaExact':
        '"Passend" = "सही रकम". Versteht man das als "genau passend bezahlt"?',
    'closeFloatTitle': '"Wechselgeld" = "खुले पैसे". Passt das für das Geld in der Lade am Morgen?',
    'closeExpectedDrawer': '"Soll in der Lade" = "हिसाब से ड्रॉअर में" (laut Rechnung). Verständlich?',
    'kassaPlusDeposit': '"Pfand" = "डिपॉज़िट". Flaschenpfand gibt es in Indien kaum. Verständlich?',
    'kassaTaxIncluded':
        '"MwSt" überall nur "टैक्स" (nicht GST/VAT). Passt das?',
    'settingsKitchenMode': '"Küchenbon" = "रसोई पर्ची". In indischen Restaurants sagt man oft "KOT". Lieber "KOT"?',
    'kitchenTitle':
        'Überschrift am Küchenzettel "KÜCHE" = "रसोई". Oder lieber "किचन"?',
    'kitchenCall': '"ABRUF" am Küchenzettel = "अब बनाएँ" (jetzt kochen). Verstehen Köche das sofort?',
    'kitchenCourseHold': '"2. GANG: WARTEN" = "कोर्स 2: रुकें". Klar genug?',
    'courseCall': '"Gang abrufen" = "कोर्स शुरू कराएँ". Passt das für Kellner?',
    'kitchenStationCold':
        '"Kalte Küche" = "कोल्ड किचन" (Hotel-Wort). Oder "ठंडी रसोई"?',
    'kitchenStationSchank': '"Schank" = "ड्रिंक्स" (kurz). Passt das?',
    'tablesInterim': '"Zwischenrechnung" = "अस्थायी बिल". In Indien sagt man manchmal "कच्चा बिल". Was ist besser?',
    'invoiceButton': '"Rechnung" an eine Firma = "इनवॉइस" (anders als Bon = "बिल"). Passt das?',
    'customerVatId': '"UID" = "VAT नंबर". Verständlich?',
    'settingsOpenAmount':
        '"Freier Betrag" = "कोई भी रकम". Verständlich als Betrag ohne Artikel?',
    'openAmountLine': '"Diverses 20 %" = "अन्य 20 %". Passt das?',
    'discountReasonInvitation': 'Rabatt-Grund "Einladung" (aufs Haus) = "मुफ़्त". Oder "कॉम्प्लिमेंट्री"?',
    'unclearNoAnswer': 'Menüpunkt der SumUp-App steht als "Sales (बिक्री)", weil die SumUp-App wohl kein Hindi hat. Passt das?',
    'roomNameStueberl': '"Stüberl" = "छोटा कमरा" (kleiner Raum). Passt das?',
    'roomNameWintergarten': '"Wintergarten" = "ग्लास रूम". Passt das?',
    'settingsKindImbiss': '"Imbiss" = "स्नैक बार". Passt das?',
    'voucherStateOverdrawn': '"Überzogen" = "माइनस में". Verständlich?',
    'allergenNameB':
        'Allergen "Krebstiere" = "झींगा, केकड़ा आदि". Richtig und klar?',
  },
};

/// Dateiname (`en.md` usw.) und Inhalt jeder Liste.
Map<String, String> buildReviewLists(Directory arbs) {
  final german = _readArb(File('${arbs.path}/app_de.arb'));
  return {
    for (final MapEntry(key: code, value: name) in reviewLanguages.entries)
      '$code.md': _list(
        code,
        name,
        german,
        _readArb(File('${arbs.path}/app_$code.arb')),
      ),
  };
}

/// Die Texte einer ARB-Datei in ihrer Reihenfolge, ohne die "@"-Einträge.
Map<String, String> _readArb(File file) {
  final raw = jsonDecode(utf8.decode(file.readAsBytesSync())) as Map;
  return {
    for (final MapEntry(:key, :value) in raw.entries)
      if (!(key as String).startsWith('@')) key: value as String,
  };
}

String _area(String key) {
  final prefix = RegExp('^[a-z]+').firstMatch(key)!.group(0)!;
  return _areas[prefix] ?? 'Sonstiges';
}

/// Text für eine Zelle einer Markdown-Tabelle.
String reviewCell(String text) =>
    text.replaceAll('|', r'\|').replaceAll('\n', '<br>');

String _row(List<String> cells) => '| ${cells.join(' | ')} |';

String _list(
  String code,
  String name,
  Map<String, String> german,
  Map<String, String> translated,
) {
  final out = StringBuffer()
    ..writeln('# Gegenlesen: $name')
    ..writeln()
    ..writeln(
      '<!-- Erzeugt von app/tool/l10n_review.dart aus den ARB-Dateien. '
      'Nicht von Hand ändern. -->',
    )
    ..writeln()
    ..writeln(
      'Hier stehen alle ${german.length} Texte, die die Kassa auf $name '
      'zeigt: links Deutsch, in der Mitte die Übersetzung, rechts, wo der '
      'Text steht. Ist etwas falsch, schreib den Eintrag aus "Wo" und den '
      'richtigen Text dazu. Besonders wichtig ist der Abschnitt "Unsicher" '
      'am Ende.',
    )
    ..writeln()
    ..writeln(
      'Wörter in geschweiften Klammern wie {amount} setzt die Kassa selbst '
      'ein; sie bleiben genau so stehen. Manche Texte haben mehrere Formen, '
      'je nach Anzahl: bitte jede Form ansehen.',
    );
  // Je Bereich eine Tabelle, in der Reihenfolge, in der die Bereiche in der
  // deutschen Datei zuerst vorkommen (später ergänzte Texte stehen dort
  // am Ende).
  final byArea = <String, List<String>>{};
  for (final key in german.keys) {
    byArea.putIfAbsent(_area(key), () => []).add(key);
  }
  for (final MapEntry(key: area, value: keys) in byArea.entries) {
    out
      ..writeln()
      ..writeln('## $area')
      ..writeln()
      ..writeln(_row(['Deutsch', 'Übersetzung', 'Wo']))
      ..writeln(_row(['---', '---', '---']));
    for (final key in keys) {
      final text = translated[key];
      out.writeln(
        _row([
          reviewCell(german[key]!),
          text == null ? '(fehlt)' : reviewCell(text),
          '$area: `$key`',
        ]),
      );
    }
  }

  out
    ..writeln()
    ..writeln('## Unsicher')
    ..writeln();
  final notes = _unsure[code] ?? const {};
  if (notes.isEmpty) {
    out.writeln('Keine Stellen.');
  } else {
    out
      ..writeln(_row(['Wo', 'Deutsch', 'Übersetzung', 'Warum']))
      ..writeln(_row(['---', '---', '---', '---']));
    for (final MapEntry(:key, value: why) in notes.entries) {
      final de = german[key];
      if (de == null) throw StateError('Unbekannter Schlüssel: $key');
      out.writeln(
        _row([
          '${_area(key)}: `$key`',
          reviewCell(de),
          reviewCell(translated[key] ?? '(fehlt)'),
          reviewCell(why),
        ]),
      );
    }
  }
  // Was gleich wie Deutsch ist (ohne Platzhalter und Satzzeichen), kann
  // richtig sein ("Vegan", "April") oder vergessen.
  final same = [
    for (final MapEntry(:key, value: de) in german.entries)
      if (translated[key] == de &&
          RegExp(
            r'\p{L}',
            unicode: true,
          ).hasMatch(de.replaceAll(RegExp(r'\{[^{}]*\}'), '')))
        key,
  ];
  if (same.isNotEmpty) {
    out
      ..writeln()
      ..writeln(
        'Gleich wie Deutsch (bitte kurz prüfen, ob das so passt): '
        '${same.map((k) => '`$k` (${reviewCell(german[k]!)})').join(', ')}.',
      );
  }
  return out.toString();
}

void main() {
  reviewDir.createSync(recursive: true);
  for (final MapEntry(:key, :value) in buildReviewLists(arbDir).entries) {
    File('${reviewDir.path}/$key').writeAsStringSync(value);
    stdout.writeln('${reviewDir.path}/$key');
  }
}
