// "Tisch übergeben" in der Bestellung (Stufe 4a, Spec 5.2): die Personen als
// große Tasten, als Blatt in der rechten Spalte.

import 'package:material_ui/material_ui.dart';

import '../../domain/staff.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/ltr.dart' show nameIsolateIn;
import '../../ui/pressable.dart';
import '../../ui/tokens.dart';
import '../kassa/cash_sheet.dart' show PayColumnFrame;
import '../kassa/more_sheet.dart' show SheetHeader;

/// Die Liste der Personen, an die übergeben werden kann: je Person eine Taste
/// `hand-over-to-<id>` (mindestens 56 dp hoch) mit einem Kreis mit dem ersten
/// Buchstaben (wie im Kopf der App), dem Namen und bei einem Chef klein darunter
/// "Chef-Rechte". Nach Namen geordnet (ohne auf Groß- und Kleinschreibung zu
/// achten), ohne die Person [leaveOut] (die zuständige). Ein Tipp ruft
/// [onChoose]. Die Liste rollt selbst; auch das Blatt in "Alle übergeben"
/// nutzt sie.
class HandOverList extends StatelessWidget {
  const HandOverList({
    super.key,
    required this.persons,
    this.leaveOut,
    required this.onChoose,
  });

  final List<Staff> persons;

  /// Die Kennung der Person, die fehlt (die jetzt zuständige).
  final String? leaveOut;
  final ValueChanged<Staff> onChoose;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final p in persons)
        if (p.id != leaveOut) p,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      itemCount: shown.length,
      separatorBuilder: (_, _) => const SizedBox(height: KassaTokens.spaceMd),
      itemBuilder: (context, i) =>
          _PersonTile(person: shown[i], onTap: () => onChoose(shown[i])),
    );
  }
}

/// Eine Person: Kreis mit dem ersten Buchstaben, Name, bei Chefs "Chef-Rechte".
class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.person, required this.onTap});

  final Staff person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    final name = person.name;
    final initial = name.isEmpty ? '' : name.characters.first.toUpperCase();
    return Pressable(
      key: Key('hand-over-to-${person.id}'),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: KassaTokens.smallActionHeight,
        ),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: KassaTokens.spaceLg,
          vertical: KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(color: c.line, width: KassaTokens.borderButton),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Text(
                initial,
                style: text.bodyMedium!.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: c.accentInk,
                ),
              ),
            ),
            const SizedBox(width: KassaTokens.spaceLg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nameIsolateIn(context, name),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (person.isChef)
                    Text(
                      l.handOverChef,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall!.copyWith(
                        fontWeight: FontWeight.w600,
                        color: c.ink2,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Das Blatt "Tisch übergeben" (`hand-over-sheet`): oben der Kopf mit
/// [title] und "Zurück" (`hand-over-back`, [onBack]), darunter die
/// [HandOverList]. Mit [failed] steht darüber der Hinweis `hand-over-failed`
/// ("Das ging nicht. Bitte noch einmal ansehen."). Solange [busy] (es wird
/// übergeben), nimmt das Blatt keinen Tipp.
class HandOverSheet extends StatelessWidget {
  const HandOverSheet({
    super.key,
    required this.title,
    required this.persons,
    required this.leaveOut,
    required this.onChoose,
    required this.onBack,
    this.failed = false,
    this.busy = false,
  });

  final String title;
  final List<Staff> persons;
  final String leaveOut;
  final ValueChanged<Staff> onChoose;
  final VoidCallback onBack;
  final bool failed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final l = L10n.of(context);
    return PayColumnFrame(
      child: Column(
        key: const Key('hand-over-sheet'),
        children: [
          SheetHeader(
            title: title,
            backKey: const Key('hand-over-back'),
            onBack: onBack,
          ),
          if (failed)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.warnBg,
                  borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
                ),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    l.handOverFailed,
                    key: const Key('hand-over-failed'),
                    style: text.bodyLarge!.copyWith(
                      fontWeight: FontWeight.w700,
                      color: c.warnInk,
                    ),
                  ),
                ),
              ),
            ),
          Expanded(
            child: AbsorbPointer(
              absorbing: busy,
              child: HandOverList(
                persons: persons,
                leaveOut: leaveOut,
                onChoose: onChoose,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
