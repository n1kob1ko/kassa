// Weitere Stationen in den Einstellungen (Stufe 3a): Bar, Grill, Sushi und so
// weiter, jede mit eigenem Drucker oder am Bondrucker. Die Küche ist keine
// Station in dieser Liste, ihre Felder stehen wie bisher in den Einstellungen.

import 'dart:convert';

import '../core/app_language.dart';
import '../domain/station.dart';
import 'settings_repository.dart';

/// Eine weitere Station.
class Station {
  const Station({
    required this.key,
    this.ownPrinter = false,
    this.printerKind = PrinterKind.none,
    this.printerAddress,
    this.printerName,
    this.printerColumns = 48,
    this.language = AppLanguage.de,
  });

  /// Einer aus [stationKeys].
  final String key;

  /// Mit eigenem Drucker; sonst druckt die Station am Bondrucker.
  final bool ownPrinter;
  final PrinterKind printerKind;
  final String? printerAddress;
  final String? printerName;
  final int printerColumns;

  /// Die Sprache des Zettels dieser Station.
  final AppLanguage language;

  Station copyWith({
    String? key,
    bool? ownPrinter,
    PrinterKind? printerKind,
    String? printerAddress,
    String? printerName,
    int? printerColumns,
    AppLanguage? language,
  }) => Station(
    key: key ?? this.key,
    ownPrinter: ownPrinter ?? this.ownPrinter,
    printerKind: printerKind ?? this.printerKind,
    printerAddress: printerAddress ?? this.printerAddress,
    printerName: printerName ?? this.printerName,
    printerColumns: printerColumns ?? this.printerColumns,
    language: language ?? this.language,
  );

  Map<String, dynamic> toJson() => {
    'key': key,
    'ownPrinter': ownPrinter,
    'printerKind': printerKind.name,
    'printerAddress': printerAddress,
    'printerName': printerName,
    'printerColumns': printerColumns,
    'language': language.name,
  };

  /// Liest eine Station; `null` bei Unlesbarem oder unbekanntem Schlüssel
  /// (auch der der Küche). Wirft nie. Fehlende oder falsche Nebenfelder
  /// fallen auf die Vorgaben.
  static Station? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final key = raw['key'];
    if (key is! String || !stationKeys.contains(key)) return null;
    final ownPrinter = raw['ownPrinter'];
    final kind = raw['printerKind'];
    final address = raw['printerAddress'];
    final name = raw['printerName'];
    final columns = raw['printerColumns'];
    final language = raw['language'];
    return Station(
      key: key,
      ownPrinter: ownPrinter is bool && ownPrinter,
      printerKind: kind is String
          ? PrinterKind.values.firstWhere(
              (k) => k.name == kind,
              orElse: () => PrinterKind.none,
            )
          : PrinterKind.none,
      printerAddress: address is String ? address : null,
      printerName: name is String ? name : null,
      printerColumns: columns is int ? columns : 48,
      language: AppLanguage.byCode(language is String ? language : null),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Station &&
      other.key == key &&
      other.ownPrinter == ownPrinter &&
      other.printerKind == printerKind &&
      other.printerAddress == printerAddress &&
      other.printerName == printerName &&
      other.printerColumns == printerColumns &&
      other.language == language;

  @override
  int get hashCode => Object.hash(
    key,
    ownPrinter,
    printerKind,
    printerAddress,
    printerName,
    printerColumns,
    language,
  );
}

extension StationSettings on RegisterSettings {
  /// Die Küche, dann die weiteren Stationen in ihrer Reihenfolge.
  List<String> get stationOrder => [
    kitchenStation,
    for (final s in stations) s.key,
  ];

  /// Die Stationen, die drucken: die Küche nur, wenn der Küchenbon an ist,
  /// jede weitere Station immer.
  Set<String> get printingStations => {
    if (kitchenMode != KitchenMode.off) kitchenStation,
    for (final s in stations) s.key,
  };

  /// Die Zuordnung der Kategorien, mit Einträgen nur für Stationen, die es
  /// gibt.
  StationRouting get routing {
    final keys = {for (final s in stations) s.key};
    return StationRouting(
      printing: printingStations,
      categoryStations: {
        for (final e in categoryStations.entries)
          if (keys.contains(e.value)) e.key: e.value,
      },
      skipCategories: kitchenSkipCategories,
    );
  }

  /// Die weitere Station [key]; `null` für die Küche und Unbekanntes.
  Station? station(String key) {
    for (final s in stations) {
      if (s.key == key) return s;
    }
    return null;
  }

  /// Die Sprache des Zettels der Station [key]; die Küche folgt
  /// `kitchenLanguage`, Unbekanntes bekommt Deutsch.
  AppLanguage stationLanguage(String key) => key == kitchenStation
      ? kitchenLanguage
      : station(key)?.language ?? AppLanguage.de;

  bool get hasExtraStations => stations.isNotEmpty;

  /// Diese Einstellungen mit [change] an der weiteren Station [key]; ohne
  /// diese Station ändert sich nichts.
  RegisterSettings changeStation(
    String key,
    Station Function(Station station) change,
  ) => copyWith(
    stations: [
      for (final s in stations)
        if (s.key == key) change(s) else s,
    ],
  );
}

/// Die Liste der weiteren Stationen, wie sie gespeichert wird: höchstens
/// [maxStations] - 1, doppelte Schlüssel (der erste gilt) und unbekannte fallen
/// weg, die Reihenfolge bleibt.
List<Station> cleanStations(Iterable<Station> stations) {
  final seen = <String>{};
  final out = <Station>[];
  for (final s in stations) {
    if (!stationKeys.contains(s.key) || !seen.add(s.key)) continue;
    out.add(s);
    if (out.length == maxStations - 1) break;
  }
  return out;
}

/// Kategorie → Station, nur für Stationen aus [stations].
Map<String, String> cleanCategoryStations(
  Map<String, String> categoryStations,
  Iterable<Station> stations,
) {
  final keys = {for (final s in stations) s.key};
  return {
    for (final e in categoryStations.entries)
      if (keys.contains(e.value)) e.key: e.value,
  };
}

/// Die Liste als Text für die Datenbank.
String encodeStations(Iterable<Station> stations) =>
    jsonEncode([for (final s in cleanStations(stations)) s.toJson()]);

/// Das Objekt als Text für die Datenbank, mit sortierten Schlüsseln.
String encodeCategoryStations(
  Map<String, String> categoryStations,
  Iterable<Station> stations,
) {
  final clean = cleanCategoryStations(categoryStations, stations);
  return jsonEncode({for (final k in clean.keys.toList()..sort()) k: clean[k]});
}

/// Liest die Liste aus der Datenbank. Wirft nie: Unlesbares ergibt die leere
/// Liste, ein unlesbarer Eintrag fällt weg.
List<Station> decodeStations(String json) {
  try {
    final decoded = jsonDecode(json);
    if (decoded is List) {
      return cleanStations([for (final raw in decoded) ?Station.fromJson(raw)]);
    }
  } on FormatException {
    // fällt auf die Vorgabe zurück
  }
  return const [];
}

/// Liest das Objekt aus der Datenbank. Wirft nie: Unlesbares ergibt das leere
/// Objekt, ein Eintrag ohne Text fällt weg.
Map<String, String> decodeCategoryStations(String json) {
  try {
    final decoded = jsonDecode(json);
    if (decoded is Map) {
      return {
        for (final e in decoded.entries)
          if (e.key is String && e.value is String)
            e.key as String: e.value as String,
      };
    }
  } on FormatException {
    // fällt auf die Vorgabe zurück
  }
  return const {};
}
