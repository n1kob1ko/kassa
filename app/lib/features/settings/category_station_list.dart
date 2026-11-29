import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import '../../data/station_settings.dart';
import '../../domain/station.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/menu_text.dart';
import '../../ui/segmented.dart';
import '../../ui/station_texts.dart';
import '../../ui/tokens.dart';
import 'kitchen_section.dart' show SettingsTitle;

/// Der Wert von "Kein Zettel" in der Auswahl.
const _none = '';

/// Die Kategorien der Speisekarte, je eine mit einer Reihe Tasten: die Küche,
/// jede weitere Station und "Kein Zettel". Sie steht in der Karte "Küche",
/// sobald es eine weitere Station gibt, auch bei Küche "Aus".
///
/// Jede Kategorie hat genau ein Ziel: Eine weitere Station steht in
/// `categoryStations`, "Kein Zettel" in `kitchenSkipCategories`, die Küche in
/// keinem von beiden. Ein Tipp ändert beide Sammlungen zusammen.
class CategoryStationList extends ConsumerWidget {
  const CategoryStationList({
    super.key,
    required this.settings,
    required this.onChange,
  });

  final RegisterSettings settings;
  final Future<void> Function(
    RegisterSettings Function(RegisterSettings s) change,
  )
  onChange;

  /// Wohin die Kategorie jetzt gehört: Schlüssel der Station, [kitchenStation]
  /// oder [_none].
  String _targetOf(String categoryId) {
    final station = settings.categoryStations[categoryId];
    if (station != null && settings.station(station) != null) return station;
    return settings.kitchenSkipCategories.contains(categoryId)
        ? _none
        : kitchenStation;
  }

  RegisterSettings _assign(RegisterSettings s, String id, String target) {
    final skip = {...s.kitchenSkipCategories};
    final stations = {...s.categoryStations};
    if (target == _none) {
      skip.add(id);
      stations.remove(id);
    } else if (target == kitchenStation) {
      skip.remove(id);
      stations.remove(id);
    } else {
      skip.remove(id);
      stations[id] = target;
    }
    return s.copyWith(kitchenSkipCategories: skip, categoryStations: stations);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final name = ref.watch(menuTextProvider);
    final categories =
        ref.watch(catalogStreamProvider).value?.categories ?? const [];
    final segments = <(String, String)>[
      (kitchenStation, stationName(l, kitchenStation)),
      for (final s in settings.stations) (s.key, stationName(l, s.key)),
      (_none, l.stationNone),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: KassaTokens.spaceLg),
      child: Column(
        key: const Key('category-station-list'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsTitle(l.stationCategories),
          for (final k in categories)
            Padding(
              padding: const EdgeInsets.only(top: KassaTokens.spaceXl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    name(k.name),
                    style: text.bodyMedium!.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: KassaTokens.spaceMd),
                  Segmented<String>(
                    expand: true,
                    segments: segments,
                    selected: _targetOf(k.id),
                    keyFor: (v) => Key(
                      'category-station-${k.id}-${v == _none ? 'none' : v}',
                    ),
                    onSelected: (v) => onChange((s) => _assign(s, k.id, v)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
