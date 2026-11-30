import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_language.dart';
import '../../data/providers.dart';
import '../../data/room_settings.dart';
import '../../data/settings_repository.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/pressable.dart';
import '../../ui/segmented.dart';
import '../../ui/tokens.dart';
import '../../ui/ltr.dart';
import '../login/session.dart';
import 'room_section.dart';
import 'settings_rows.dart';

/// Die Karte "Art der Kassa" (Imbiss oder Restaurant) ganz oben in den
/// Einstellungen und, beim Restaurant, darunter die Karte "Tische" mit der
/// Zahl der Tische und der Wahl, wer Bestelltes stornieren darf.
///
/// Nur der Chef stellt um; für andere ist alles zu sehen, aber gesperrt. Zurück
/// auf Imbiss geht nicht, solange Bestellungen offen sind; die Zahl der Tische
/// sinkt nie unter die höchste Nummer eines Tischs mit offener Bestellung.
/// Beide Werte liest die Karte beim Öffnen, bei jeder Änderung der offenen
/// Bestellungen und vor jedem Tipp, der von ihnen abhängt.
class RegisterKindSection extends ConsumerStatefulWidget {
  const RegisterKindSection({
    super.key,
    required this.settings,
    required this.onChange,
  });

  final RegisterSettings settings;
  final ValueChanged<RegisterSettings> onChange;

  @override
  ConsumerState<RegisterKindSection> createState() =>
      _RegisterKindSectionState();
}

class _RegisterKindSectionState extends ConsumerState<RegisterKindSection> {
  /// Höchste Nummer eines Tischs mit offener Bestellung (0 ohne).
  int _highestOpen = 0;

  /// So viele Bestellungen waren offen, als "Imbiss" abgelehnt wurde; `null`
  /// ohne Hinweis.
  int? _blocked;

  /// So viele Bestellungen mit wartendem Gang gab es, als "Gänge" nicht
  /// ausgeschaltet werden durfte; `null` ohne Hinweis.
  int? _coursesBlocked;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  /// Liest beide Werte neu und nimmt den Hinweis weg, sobald die Wahl wieder
  /// möglich ist.
  Future<int> _refresh() async {
    final orders = ref.read(orderRepositoryProvider);
    final open = await orders.openCount();
    final highest = await orders.highestOpenTable();
    final waiting = _coursesBlocked == null
        ? 0
        : await orders.waitingOrderCount();
    if (mounted) {
      setState(() {
        _highestOpen = highest;
        if (open == 0) _blocked = null;
        if (_blocked != null) _blocked = open;
        if (waiting == 0) _coursesBlocked = null;
        if (_coursesBlocked != null) _coursesBlocked = waiting;
      });
    }
    return open;
  }

  /// "Gänge" ein- oder ausschalten. Ausschalten geht nur, wenn an keiner
  /// Bestellung ein Gang wartet; sonst bleibt der Schalter an und der Satz
  /// sagt, wie viele Bestellungen es sind.
  Future<void> _setCourses(bool on) async {
    if (!on) {
      final waiting = await ref
          .read(orderRepositoryProvider)
          .waitingOrderCount();
      if (!mounted) return;
      if (waiting > 0) {
        setState(() => _coursesBlocked = waiting);
        return;
      }
    }
    setState(() => _coursesBlocked = null);
    widget.onChange(widget.settings.copyWith(coursesEnabled: on));
  }

  Future<void> _chooseKind(RegisterKind kind) async {
    if (kind == widget.settings.registerKind) return;
    if (kind == RegisterKind.imbiss) {
      final open = await _refresh();
      if (!mounted) return;
      if (open > 0) {
        setState(() => _blocked = open);
        return;
      }
    }
    setState(() => _blocked = null);
    widget.onChange(widget.settings.copyWith(registerKind: kind));
  }

  Future<void> _step(int delta) async {
    await _refresh();
    if (!mounted) return;
    final floor = _highestOpen > tableCountMin ? _highestOpen : tableCountMin;
    final next = (widget.settings.tableCount + delta).clamp(
      floor,
      tableCountMax,
    );
    if (next == widget.settings.tableCount) return;
    widget.onChange(widget.settings.copyWith(tableCount: next));
  }

  @override
  Widget build(BuildContext context) {
    // Eine Änderung der offenen Bestellungen verändert die Sperren.
    ref.listen(openOrdersProvider, (_, _) => _refresh());
    final l = L10n.of(context);
    final s = widget.settings;
    final isChef = ref.watch(sessionProvider)?.isChef ?? false;
    final restaurant = s.registerKind == RegisterKind.restaurant;
    final minusOn =
        isChef &&
        s.tableCount >
            (_highestOpen > tableCountMin ? _highestOpen : tableCountMin);
    final plusOn = isChef && s.tableCount < tableCountMax;

    final kind = SettingsCard(
      key: const Key('register-kind-section'),
      title: l.settingsKind,
      rows: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: KassaTokens.spaceXxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChoiceTile(
                key: const Key('register-kind-imbiss'),
                icon: LucideIcons.store,
                title: l.settingsKindImbiss,
                help: l.settingsKindImbissHelp,
                selected: !restaurant,
                onTap: isChef ? () => _chooseKind(RegisterKind.imbiss) : null,
              ),
              const SizedBox(height: KassaTokens.spaceLg),
              ChoiceTile(
                key: const Key('register-kind-restaurant'),
                icon: LucideIcons.utensils,
                title: l.settingsKindRestaurant,
                help: l.settingsKindRestaurantHelp,
                selected: restaurant,
                onTap: isChef
                    ? () => _chooseKind(RegisterKind.restaurant)
                    : null,
              ),
              if (_blocked case final open?) ...[
                const SizedBox(height: KassaTokens.spaceXl),
                _BlockedNote(
                  key: const Key('register-kind-blocked'),
                  text: l.settingsKindBlocked(open),
                ),
              ],
            ],
          ),
        ),
      ],
    );
    if (!restaurant) return kind;

    final countRow = SettingsRow(
      title: l.settingsTableCount,
      control: Ltr(
        // Minus links, Plus rechts, auch auf Arabisch (wie Zahlen).
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            StepButton(
              key: const Key('table-count-minus'),
              icon: LucideIcons.minus,
              label: '−',
              onTap: minusOn ? () => _step(-1) : null,
            ),
            SizedBox(
              width: 56,
              child: Text(
                '${s.tableCount}',
                key: const Key('table-count-value'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium!
                    .copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            StepButton(
              key: const Key('table-count-plus'),
              icon: LucideIcons.plus,
              label: '+',
              onTap: plusOn ? () => _step(1) : null,
            ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        kind,
        const SizedBox(height: KassaTokens.spaceXxl),
        SettingsCard(
          key: const Key('tables-section'),
          title: l.settingsTables,
          rows: [
            if (s.tableLayout.hasRooms)
              // Mit Räumen gehören die Tische zu den Räumen; `tableCount`
              // bleibt gespeichert (ohne Raum gilt er wieder).
              SettingsRow(
                key: const Key('room-tables-hint'),
                title: l.roomTablesHint,
              )
            else
              countRow,
            SettingsRow(
              title: l.settingsOrderCancel,
              below: IgnorePointer(
                ignoring: !isChef,
                child: Opacity(
                  opacity: isChef ? 1 : 0.4,
                  child: Segmented<bool>(
                    expand: true,
                    segments: [
                      (false, l.settingsAccessAll),
                      (true, l.settingsAccessChef),
                    ],
                    selected: s.orderCancelChefOnly,
                    keyFor: (chefOnly) => Key(
                      chefOnly ? 'order-cancel-chef' : 'order-cancel-all',
                    ),
                    onSelected: (chefOnly) => widget.onChange(
                      s.copyWith(orderCancelChefOnly: chefOnly),
                    ),
                  ),
                ),
              ),
            ),
            SettingsRow(
              title: l.courseSetting,
              help: l.courseSettingHelp,
              control: IgnorePointer(
                ignoring: !isChef,
                child: Opacity(
                  opacity: isChef ? 1 : 0.4,
                  child: RowToggle(
                    key: const Key('courses-toggle'),
                    label: l.courseSetting,
                    value: s.coursesEnabled,
                    onChanged: _setCourses,
                  ),
                ),
              ),
              below: switch (_coursesBlocked) {
                final waiting? => _BlockedNote(
                  key: const Key('courses-blocked'),
                  text: l.courseBlocked(waiting),
                ),
                null => null,
              },
            ),
          ],
        ),
        const SizedBox(height: KassaTokens.spaceXxl),
        RoomSection(settings: s),
      ],
    );
  }
}

/// Ein Hinweis in der Farbe der Warnung, mit Zeichen und Text: warum eine
/// Wahl nicht geht. Wird vorgelesen, sobald er erscheint.
class _BlockedNote extends StatelessWidget {
  const _BlockedNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 1),
            child: Icon(LucideIcons.triangleAlert, size: 18, color: c.warnInk),
          ),
          const SizedBox(width: KassaTokens.spaceMd),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.3,
                color: c.warnInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Eine große Wahl-Taste: Zeichen, Name und (wahlfrei) eine Zeile Hilfe. Die
/// gewählte trägt den Rahmen der Akzentfarbe und ein Häkchen, nicht nur die
/// Farbe. Auch für die Karte "Mitarbeiter".
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.icon,
    required this.title,
    this.help,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? help;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final instant = MediaQuery.disableAnimationsOf(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: help == null ? title : '$title, $help',
      selected: selected,
      minTapSize: const Size(0, KassaTokens.minTap),
      child: AnimatedContainer(
        duration: instant ? Duration.zero : KassaTokens.motionFast,
        constraints: const BoxConstraints(minHeight: 76),
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXxl,
          vertical: KassaTokens.spaceXl,
        ),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
          border: Border.all(
            color: selected ? c.accent : c.line,
            width: selected ? 2 : KassaTokens.borderThin,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 24, color: selected ? c.accentInk : c.ink2),
            const SizedBox(width: KassaTokens.spaceXxl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: text.bodyMedium!.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (help case final help?) ...[
                    const SizedBox(height: KassaTokens.spaceXxs),
                    Text(
                      help,
                      style: text.bodyMedium!.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        height: 1.3,
                        color: c.ink2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: KassaTokens.spaceXl),
            // Der Platz bleibt, damit nichts springt.
            SizedBox(
              width: 24,
              child: selected
                  ? Icon(LucideIcons.check, size: 24, color: c.accentInk)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Minus oder Plus eines Zählers (Zahl der Tische, Bereich eines Raums): 56 dp,
/// ausgeschaltet mit Deckkraft 0,4 (wie jede Taste ohne Antwort).
class StepButton extends StatelessWidget {
  const StepButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      minTapSize: const Size(KassaTokens.minTap, KassaTokens.minTap),
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: c.fill2,
          borderRadius: BorderRadius.circular(KassaTokens.radiusLg),
        ),
        child: Icon(icon, size: 24, color: c.ink),
      ),
    );
  }
}
