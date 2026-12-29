// Sprachen der Kassa, Art des Küchenbons und des Kundenbons.

import 'dart:ui';

/// Sprachen der Oberfläche und des Küchenbons. Der Name in der Auswahl steht
/// immer in der Sprache selbst.
enum AppLanguage {
  de('Deutsch'),
  en('English'),
  zh('中文'),
  tr('Türkçe'),
  ar('العربية'),
  // Serbisch in lateinischer Schrift (latinica), wie es die meisten in
  // Österreich am Telefon schreiben.
  sr('Srpski'),
  hr('Hrvatski'),
  hi('हिन्दी');

  const AppLanguage(this.nativeName);

  final String nativeName;

  /// Nur Arabisch wird von rechts nach links gelesen.
  bool get isRtl => this == AppLanguage.ar;

  Locale get locale => Locale(name);

  /// Unbekannter oder fehlender Kürzel: Deutsch.
  static AppLanguage byCode(String? code) {
    for (final v in values) {
      if (v.name == code) return v;
    }
    return AppLanguage.de;
  }
}

/// Wohin der Küchenbon geht.
enum KitchenMode { off, receiptPrinter, kitchenPrinter }

/// Wie der Kunde seinen Beleg bekommt: immer gedruckt, gedruckt und digital,
/// oder digital und gedruckt nur auf Wunsch.
enum ReceiptMode { alwaysPrint, printAndDigital, digitalOnRequest }

/// Art der Kassa: Imbiss (nur Sofort-Bon) oder Restaurant (offene
/// Bestellungen an Tischen und an der Theke).
enum RegisterKind { imbiss, restaurant }
