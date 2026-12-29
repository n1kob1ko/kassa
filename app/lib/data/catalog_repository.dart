// Speichert den Katalog (Speisekarte) in der Datenbank.

import 'dart:convert' show jsonEncode;

import 'package:drift/drift.dart';

import '../core/clock.dart';
import '../domain/allergen.dart';
import '../domain/catalog.dart';
import '../domain/wire_file.dart';
import 'database.dart';
import 'outbox_repository.dart';
import 'translation_repository.dart';

class CatalogRepository {
  CatalogRepository(this._db, {this._clock = const SystemClock()});

  final KassaDatabase _db;
  final Clock _clock;

  /// Spielt [c] ein. Läuft in einer Transaktion: scheitert etwas, bleibt der
  /// alte Stand. Favorit und Im-Verkauf bestehender Artikel bleiben erhalten,
  /// alles andere kommt aus der Datei. Die Allergene schreibt es nur für die
  /// Artikel in `c.allergensGiven`; die anderen behalten ihren Wert (ein
  /// neuer Artikel ist nicht erfasst). Artikel, die in der Datei fehlen,
  /// werden stillgelegt, nicht gelöscht; was am Tablet angelegt wurde, nie.
  /// Mitarbeiter legt der Import nicht an.
  /// Übersetzungen aus der Datei ersetzen die gespeicherten je Name und
  /// Sprache; was nicht in der Datei steht, bleibt.
  Future<void> importCatalog(Catalog c) async {
    final categoryIds = {for (final k in c.categories) k.id};
    for (final item in c.items) {
      if (!categoryIds.contains(item.categoryId)) {
        throw StateError(
          'Artikel "${item.id}": Kategorie "${item.categoryId}" gibt es nicht.',
        );
      }
    }
    await _db.transaction(() async {
      // Die Betriebsdaten kommen alle aus der Datei und ersetzen den alten Stand.
      await _db
          .into(_db.businessRows)
          .insertOnConflictUpdate(
            BusinessRowsCompanion.insert(
              id: const Value(1),
              name: c.business.name,
              addressLines: Value(c.business.addressLines.join('\n')),
              vatId: Value(c.business.vatId),
              receiptFooter: Value(c.business.receiptFooter),
            ),
          );

      // Kategorien
      for (final k in c.categories) {
        await _db
            .into(_db.categoryRows)
            .insertOnConflictUpdate(
              CategoryRowsCompanion.insert(
                id: k.id,
                name: k.name,
                position: k.position,
                archived: const Value(false),
              ),
            );
      }
      // Was am Tablet angelegt wurde, und Kategorien mit einem aktiven
      // Artikel von dort, legt die Datei nie still (1.22.0).
      await (_db.update(_db.categoryRows)..where(
            (t) =>
                t.id.isNotIn(categoryIds) &
                t.origin.equals('menu') &
                notExistsQuery(
                  _db.select(_db.itemRows)..where(
                    (i) =>
                        i.categoryId.equalsExp(t.id) &
                        i.origin.equals('kassa') &
                        i.archived.equals(false),
                  ),
                ),
          ))
          .write(const CategoryRowsCompanion(archived: Value(true)));

      // Vorlagen werden ersetzt.
      await _db.delete(_db.modifierOptionRows).go();
      await _db.delete(_db.modifierGroupRows).go();
      await _db.delete(_db.modifierTemplateRows).go();
      for (var t = 0; t < c.templates.length; t++) {
        final template = c.templates[t];
        await _db
            .into(_db.modifierTemplateRows)
            .insert(
              ModifierTemplateRowsCompanion.insert(
                id: template.id,
                name: template.name,
                position: t,
              ),
            );
        for (var g = 0; g < template.groups.length; g++) {
          final group = template.groups[g];
          await _db
              .into(_db.modifierGroupRows)
              .insert(
                ModifierGroupRowsCompanion.insert(
                  id: group.id,
                  templateId: template.id,
                  name: group.name,
                  minCount: group.min,
                  maxCount: Value(group.max),
                  position: g,
                ),
              );
          for (var o = 0; o < group.options.length; o++) {
            final option = group.options[o];
            await _db
                .into(_db.modifierOptionRows)
                .insert(
                  ModifierOptionRowsCompanion.insert(
                    id: option.id,
                    groupId: group.id,
                    name: option.name,
                    surchargeCents: Value(option.surchargeCents),
                    isDefault: Value(option.isDefault),
                    taxPercent: Value(option.taxRate?.percent),
                    depositCents: Value(option.depositCents),
                    position: o,
                  ),
                );
          }
        }
      }

      // Artikel
      final existing = {
        for (final r in await _db.select(_db.itemRows).get()) r.id: r,
      };
      final itemIds = <String>{};
      for (final i in c.items) {
        itemIds.add(i.id);
        final old = existing[i.id];
        await _db
            .into(_db.itemRows)
            .insertOnConflictUpdate(
              ItemRowsCompanion.insert(
                id: i.id,
                name: i.name,
                priceCents: i.priceCents,
                categoryId: i.categoryId,
                taxPercent: i.taxRate.percent,
                depositCents: Value(i.depositCents),
                tags: Value(encodeItemTags(i.tags)),
                info: Value(i.info),
                templateId: Value(i.templateId),
                favorite: Value(old?.favorite ?? i.favorite),
                inSale: Value(old?.inSale ?? i.inSale),
                photoPath: Value(i.photoPath),
                position: i.position,
                archived: const Value(false),
                allergens: c.allergensGiven.contains(i.id)
                    ? Value(encodeAllergens(i.allergens))
                    : const Value.absent(),
              ),
            );
      }
      await (_db.update(_db.itemRows)
            ..where((t) => t.id.isNotIn(itemIds) & t.origin.equals('menu')))
          .write(const ItemRowsCompanion(archived: Value(true)));

      await _mergeTranslations(c.translations);
    });
  }

  Future<void> _mergeTranslations(
    Map<String, Map<String, String>> fromFile,
  ) async {
    if (fromFile.isEmpty) return;
    final old = await TranslationRepository(_db).current();
    await upsertIn(_db, {
      for (final e in fromFile.entries)
        e.key: {...?old.entries[e.key], ...e.value},
    });
  }

  Stream<Catalog?> watch() {
    final Set<TableInfo> tables = {
      _db.businessRows,
      _db.categoryRows,
      _db.itemRows,
      _db.modifierTemplateRows,
      _db.modifierGroupRows,
      _db.modifierOptionRows,
    };
    return _watch(tables);
  }

  /// Stufe 4b-1: meldet jede Änderung an der Speisekarte (dieselben
  /// Tabellen wie [watch]), ohne sie zu lesen.
  Stream<void> changes() => _db
      .tableUpdates(
        TableUpdateQuery.onAllTables({
          _db.businessRows,
          _db.categoryRows,
          _db.itemRows,
          _db.modifierTemplateRows,
          _db.modifierGroupRows,
          _db.modifierOptionRows,
        }),
      )
      .map((_) {});

  Stream<Catalog?> _watch(Set<TableInfo> tables) async* {
    yield await current();
    await for (final _ in _db.tableUpdates(
      TableUpdateQuery.onAllTables(tables),
    )) {
      yield await current();
    }
  }

  Future<Catalog?> current() async {
    final business = await (_db.select(
      _db.businessRows,
    )..where((t) => t.id.equals(1))).getSingleOrNull();
    if (business == null) return null;

    final categories =
        await (_db.select(_db.categoryRows)
              ..where((t) => t.archived.equals(false))
              ..orderBy([(t) => OrderingTerm.asc(t.position)]))
            .get();
    final items =
        await (_db.select(_db.itemRows)
              ..where((t) => t.archived.equals(false))
              ..orderBy([(t) => OrderingTerm.asc(t.position)]))
            .get();
    final templates = await (_db.select(
      _db.modifierTemplateRows,
    )..orderBy([(t) => OrderingTerm.asc(t.position)])).get();
    final groups = await (_db.select(
      _db.modifierGroupRows,
    )..orderBy([(t) => OrderingTerm.asc(t.position)])).get();
    final options = await (_db.select(
      _db.modifierOptionRows,
    )..orderBy([(t) => OrderingTerm.asc(t.position)])).get();

    return Catalog(
      business: BusinessInfo(
        name: business.name,
        addressLines: [
          for (final l in business.addressLines.split('\n'))
            if (l.isNotEmpty) l,
        ],
        vatId: business.vatId,
        receiptFooter: business.receiptFooter,
        logo: business.logoFileId == null
            ? null
            : WireFile(
                id: business.logoFileId!,
                color: business.logoColor ?? '',
              ),
        logoPath: business.logoPath,
      ),
      categories: [
        for (final k in categories)
          Category(id: k.id, name: k.name, position: k.position),
      ],
      items: [
        for (final r in items)
          Item(
            id: r.id,
            name: r.name,
            priceCents: r.priceCents,
            categoryId: r.categoryId,
            taxRate: TaxRate.fromPercent(r.taxPercent),
            depositCents: r.depositCents,
            tags: _decodeTags(r.tags),
            info: r.info,
            templateId: r.templateId,
            favorite: r.favorite,
            inSale: r.inSale,
            photoPath: r.photoPath,
            photoColor: r.photoColor,
            position: r.position,
            allergens: decodeAllergens(r.allergens),
          ),
      ],
      templates: [
        for (final t in templates)
          ModifierTemplate(
            id: t.id,
            name: t.name,
            groups: [
              for (final g in groups.where((g) => g.templateId == t.id))
                ModifierGroup(
                  id: g.id,
                  name: g.name,
                  min: g.minCount,
                  max: g.maxCount,
                  options: [
                    for (final o in options.where((o) => o.groupId == g.id))
                      ModifierOption(
                        id: o.id,
                        name: o.name,
                        surchargeCents: o.surchargeCents,
                        isDefault: o.isDefault,
                        taxRate: o.taxPercent == null
                            ? null
                            : TaxRate.fromPercent(o.taxPercent!),
                        depositCents: o.depositCents,
                      ),
                  ],
                ),
            ],
          ),
      ],
    );
  }

  /// Die Kategorie je Artikel-Id, auch der stillgelegten Artikel: ein
  /// gespeicherter Bon kann einen Artikel nennen, den es nicht mehr gibt.
  Future<Map<String, String>> categoryOfItems() async => {
    for (final r in await _db.select(_db.itemRows).get()) r.id: r.categoryId,
  };

  /// Ändert nur die angegebenen Felder. Wirft [StateError], wenn es den
  /// Artikel nicht gibt.
  ///
  /// An einem gekoppelten Tablet (die Kassa hat einen Platz beim Server)
  /// entsteht in derselben Transaktion pro Feld, dessen Wert sich wirklich
  /// ändert, ein Eintrag "noch zu senden" mit Wert und Zeitpunkt. Ein Wert,
  /// der schon gilt, schreibt nichts. Das Pfand ist immer eine Zahl (ohne
  /// Pfand 0), die Kennzeichen gehen als Liste in der gespeicherten
  /// Reihenfolge (nach Namen sortiert).
  ///
  /// Seit 1.22.0 auch [name] (wird gekürzt, siehe [cleanCatalogName]),
  /// [taxRate], [categoryId] (muss es aktiv geben) und [archived] (entfernen
  /// und zurückholen). Ungültiges wirft [ArgumentError].
  Future<void> updateItem(
    String itemId, {
    int? priceCents,
    bool? inSale,
    bool? favorite,
    int? depositCents,
    Set<ItemTag>? tags,
    String? name,
    TaxRate? taxRate,
    String? categoryId,
    bool? archived,
  }) => _db.transaction(() async {
    final old = await (_db.select(
      _db.itemRows,
    )..where((t) => t.id.equals(itemId))).getSingleOrNull();
    if (old == null) throw StateError('Artikel "$itemId" gibt es nicht.');
    final newTags = tags == null ? null : encodeItemTags(tags);
    final newName = name == null ? null : cleanCatalogName(name);
    if (name != null && newName == null) {
      throw ArgumentError.value(name, 'name', 'Name leer oder zu lang');
    }
    if (priceCents != null &&
        (priceCents < 0 || priceCents > maxItemPriceCents)) {
      throw ArgumentError.value(priceCents, 'priceCents');
    }
    if (categoryId != null && !await _activeCategory(categoryId)) {
      throw ArgumentError.value(categoryId, 'categoryId', 'unbekannt');
    }
    // Ein zurückgeholter Artikel kommt in eine aktive Kategorie.
    if (archived == false && categoryId == null) {
      if (!await _activeCategory(old.categoryId)) {
        throw StateError('Die Kategorie des Artikels ist entfernt.');
      }
    }

    await (_db.update(_db.itemRows)..where((t) => t.id.equals(itemId))).write(
      ItemRowsCompanion(
        priceCents: Value.absentIfNull(priceCents),
        inSale: Value.absentIfNull(inSale),
        favorite: Value.absentIfNull(favorite),
        depositCents: Value.absentIfNull(depositCents),
        tags: Value.absentIfNull(newTags),
        name: Value.absentIfNull(newName),
        taxPercent: Value.absentIfNull(taxRate?.percent),
        categoryId: Value.absentIfNull(categoryId),
        archived: Value.absentIfNull(archived),
      ),
    );

    final state = await (_db.select(
      _db.syncStateRows,
    )..where((t) => t.id.equals(1))).getSingleOrNull();
    if (state?.registerId == null) return;

    final changes = <String, Object>{
      if (priceCents != null && priceCents != old.priceCents)
        'priceCents': priceCents,
      if (inSale != null && inSale != old.inSale) 'inSale': inSale,
      if (favorite != null && favorite != old.favorite) 'favorite': favorite,
      if (depositCents != null && depositCents != old.depositCents)
        'depositCents': depositCents,
      if (newTags != null && newTags != old.tags)
        'tags': [
          for (final n in newTags.split(','))
            if (n.isNotEmpty) n,
        ],
      if (newName != null && newName != old.name) 'name': newName,
      if (taxRate != null && taxRate.percent != old.taxPercent)
        'taxPercent': taxRate.percent,
      if (categoryId != null && categoryId != old.categoryId)
        'categoryId': categoryId,
      if (archived != null && archived != old.archived) 'archived': archived,
    };
    final outbox = OutboxRepository(_db);
    final at = _clock.now();
    for (final e in changes.entries) {
      await outbox.addItemChange(
        itemId: itemId,
        field: e.key,
        value: e.value,
        changedAt: at,
      );
    }
  });

  Future<bool> _activeCategory(String id) async =>
      await (_db.select(_db.categoryRows)
            ..where((t) => t.id.equals(id) & t.archived.equals(false)))
          .getSingleOrNull() !=
      null;

  Future<bool> _paired() async =>
      (await (_db.select(
        _db.syncStateRows,
      )..where((t) => t.id.equals(1))).getSingleOrNull())?.registerId !=
      null;

  /// Legt einen Artikel am Ende von [categoryId] an (1.22.0): im Verkauf,
  /// kein Favorit, kein Pfand, Allergene nicht erfasst, `origin` kassa.
  /// Gekoppelt entsteht in derselben Transaktion ein Eintrag `item_create`.
  /// Antwort: die neue Kennung. Ungültiges wirft [ArgumentError].
  Future<String> createItem({
    required String name,
    required int priceCents,
    required String categoryId,
    required TaxRate taxRate,
  }) => _db.transaction(() async {
    final clean = cleanCatalogName(name);
    if (clean == null) {
      throw ArgumentError.value(name, 'name', 'Name leer oder zu lang');
    }
    if (priceCents < 0 || priceCents > maxItemPriceCents) {
      throw ArgumentError.value(priceCents, 'priceCents');
    }
    if (!await _activeCategory(categoryId)) {
      throw ArgumentError.value(categoryId, 'categoryId', 'unbekannt');
    }
    final id = newCatalogId();
    final position = await _nextPosition(_db.itemRows, _db.itemRows.position);
    await _db
        .into(_db.itemRows)
        .insert(
          ItemRowsCompanion.insert(
            id: id,
            name: clean,
            priceCents: priceCents,
            categoryId: categoryId,
            taxPercent: taxRate.percent,
            position: position,
            origin: const Value('kassa'),
          ),
        );
    if (await _paired()) {
      await OutboxRepository(_db)
          .addItemCreate(id, _clock.now(), categoryId: categoryId);
    }
    return id;
  });

  /// Legt eine Kategorie am Ende an (1.22.0), `origin` kassa. Gekoppelt
  /// entsteht ein Eintrag `category_create`. Antwort: die neue Kennung.
  Future<String> createCategory(String name) => _db.transaction(() async {
    final clean = cleanCatalogName(name);
    if (clean == null) {
      throw ArgumentError.value(name, 'name', 'Name leer oder zu lang');
    }
    final id = newCatalogId();
    final position = await _nextPosition(
      _db.categoryRows,
      _db.categoryRows.position,
    );
    await _db
        .into(_db.categoryRows)
        .insert(
          CategoryRowsCompanion.insert(
            id: id,
            name: clean,
            position: position,
            origin: const Value('kassa'),
          ),
        );
    if (await _paired()) {
      await OutboxRepository(_db).addCategoryCreate(id, _clock.now());
    }
    return id;
  });

  /// Ändert Name oder entfernt eine Kategorie (zurückholen gibt es am Tablet
  /// nicht). Entfernen geht nur ohne aktive Artikel, sonst [StateError].
  /// Gekoppelt entsteht je geändertem Feld ein Eintrag `category_change`.
  Future<void> updateCategory(String id, {String? name, bool? archived}) =>
      _db.transaction(() async {
        final old = await (_db.select(
          _db.categoryRows,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
        if (old == null) throw StateError('Kategorie "$id" gibt es nicht.');
        final newName = name == null ? null : cleanCatalogName(name);
        if (name != null && newName == null) {
          throw ArgumentError.value(name, 'name', 'Name leer oder zu lang');
        }
        if (archived == true && await activeItemCount(id) > 0) {
          throw StateError('In der Kategorie stehen noch Artikel.');
        }
        await (_db.update(
          _db.categoryRows,
        )..where((t) => t.id.equals(id))).write(
          CategoryRowsCompanion(
            name: Value.absentIfNull(newName),
            archived: Value.absentIfNull(archived),
          ),
        );
        if (!await _paired()) return;
        final at = _clock.now();
        final outbox = OutboxRepository(_db);
        if (newName != null && newName != old.name) {
          await outbox.addCategoryChange(
            categoryId: id,
            field: 'name',
            value: newName,
            changedAt: at,
          );
        }
        if (archived != null && archived != old.archived) {
          await outbox.addCategoryChange(
            categoryId: id,
            field: 'archived',
            value: archived,
            changedAt: at,
          );
        }
      });

  /// Wie viele aktive Artikel in [categoryId] stehen.
  Future<int> activeItemCount(String categoryId) async {
    final count = _db.itemRows.id.count();
    final row =
        await (_db.selectOnly(_db.itemRows)
              ..addColumns([count])
              ..where(
                _db.itemRows.categoryId.equals(categoryId) &
                    _db.itemRows.archived.equals(false),
              ))
            .getSingle();
    return row.read(count) ?? 0;
  }

  /// Die entfernten Artikel von [categoryId], nach Name.
  Stream<List<ArchivedItem>> watchArchivedItems(String categoryId) =>
      (_db.select(_db.itemRows)
            ..where(
              (t) => t.categoryId.equals(categoryId) & t.archived.equals(true),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.name)]))
          .watch()
          .map(
            (rows) => [
              for (final r in rows)
                ArchivedItem(id: r.id, name: r.name, priceCents: r.priceCents),
            ],
          );

  Future<int> _nextPosition(TableInfo table, IntColumn position) async {
    final max = position.max();
    final row = await (_db.selectOnly(table)..addColumns([max])).getSingle();
    return (row.read(max) ?? -1) + 1;
  }

  /// Setzt die Allergene von [itemId]: `null` heißt nicht erfasst, die leere
  /// Menge heißt keine. Wirft [StateError], wenn es den Artikel nicht gibt.
  ///
  /// Schreibt nur, wenn sich der Wert ändert. Dann entsteht an einem
  /// gekoppelten Tablet in derselben Transaktion ein Eintrag "noch zu senden"
  /// mit dem Feld `allergens` und dem Wert als JSON: `null`, `[]` oder
  /// `["A","C","G"]` (sortiert wie [allergenLetters]).
  Future<void> setItemAllergens(String itemId, Set<String>? allergens) =>
      _db.transaction(() async {
        final old = await (_db.select(
          _db.itemRows,
        )..where((t) => t.id.equals(itemId))).getSingleOrNull();
        if (old == null) throw StateError('Artikel "$itemId" gibt es nicht.');
        final stored = encodeAllergens(allergens);
        if (stored == old.allergens) return;

        await (_db.update(_db.itemRows)..where((t) => t.id.equals(itemId)))
            .write(ItemRowsCompanion(allergens: Value(stored)));

        final state = await (_db.select(
          _db.syncStateRows,
        )..where((t) => t.id.equals(1))).getSingleOrNull();
        if (state?.registerId == null) return;
        await OutboxRepository(_db).addItemChangeJson(
          itemId: itemId,
          field: 'allergens',
          valueJson: allergens == null
              ? 'null'
              : jsonEncode(sortedAllergens(allergens)),
          changedAt: _clock.now(),
        );
      });
}

/// Die Kennzeichen eines Artikels, wie die Spalte `tags` sie hält.
String encodeItemTags(Set<ItemTag> tags) =>
    (tags.map((t) => t.name).toList()..sort()).join(',');

Set<ItemTag> _decodeTags(String s) => {
  for (final n in s.split(','))
    if (n.isNotEmpty) ItemTag.values.byName(n),
};

/// Ein entfernter Artikel, wie ihn die Liste "Entfernte Artikel" zeigt.
class ArchivedItem {
  const ArchivedItem({
    required this.id,
    required this.name,
    required this.priceCents,
  });

  final String id;
  final String name;
  final int priceCents;
}
