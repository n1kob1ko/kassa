// Stufe 4b-2a (Spec 5.1): "Bar" am Handgerät, hochkant. Oben "Zu zahlen",
// "Gegeben" und das Rückgeld, darunter die Vorschläge wie an der Kassa
// ("Passend" und die nächsten runden Beträge) und das Zahlenfeld, unten
// klein "Karte bitte an der Kassa." und die Haupttaste. Gebucht wird nur an
// der Kassa: die Haupttaste ruft HandheldPayments.payCash (festhalten, einmal
// senden, nie von selbst noch einmal).

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../domain/cash.dart';
import '../../domain/order.dart';
import '../../l10n/generated/l10n.dart';
import '../../remote/client.dart' show LinkPhase;
import '../../remote/command.dart' show Refusal;
import '../../remote/remote_providers.dart';
import '../../ui/ltr.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import 'handheld_commands.dart';
import 'handheld_pay_choice.dart';
import 'handheld_payments.dart';

/// So viele Vorschläge stehen in einer Reihe: "Passend" und die nächsten
/// drei runden Beträge aus [cashSuggestions].
const handheldCashSuggestions = 4;

/// Absagen, nach denen "Bar" nicht mehr stimmt: zurück zur Bestellung.
const _leaveOn = {
  Refusal.changed,
  Refusal.closed,
  Refusal.notYours,
  Refusal.locked,
};

/// "Bar" (`hh-cash`) für die Stück [units] von [order] mit der Summe
/// [dueCents] (über 0, gerechnet wie an der Kassa).
///
/// "Zu zahlen" (`hh-cash-due`), "Gegeben" (`hh-cash-given`) und darunter das
/// Rückgeld (`hh-cash-change`, "Fehlt noch", solange Gegeben unter dem Betrag
/// liegt). Die Vorschläge: "Passend" (`hh-cash-exact`, zu Beginn gewählt)
/// und `hh-cash-suggest-<Cent>`; das Zahlenfeld `hh-key-0` bis `hh-key-9`,
/// `hh-key-comma`, `hh-key-back` (der erste Tipp beginnt einen neuen Betrag).
/// Die Haupttaste `hh-cash-done` ("Abschließen") ist gesperrt, solange
/// Gegeben unter dem Betrag liegt, und ohne Verbindung ("Warte auf die Kassa
/// …"). Vom ersten Tipp an zeigt sie "Wird gebucht …" und nimmt keinen
/// Tipp mehr, auch "Zurück" (`hh-cash-back`, [onBack]) nicht.
///
/// Die Antwort der Kassa: gebucht → [onPaid]; abgesagt, weil sich der Tisch
/// geändert hat, er zu ist, jemand anderem gehört oder gesperrt ist →
/// [onRefused] mit dem Satz (zur Bestellung); jede andere Absage und "nicht
/// gesendet" bleiben mit dem Satz (`hh-cash-message`); keine Antwort →
/// [onNoAnswer] (zu den Tischen; die Zahlung ist im Zweifel).
class HandheldCashScreen extends ConsumerStatefulWidget {
  const HandheldCashScreen({
    super.key = const Key('hh-cash'),
    required this.order,
    required this.units,
    required this.dueCents,
    required this.onBack,
    required this.onPaid,
    required this.onRefused,
    required this.onNoAnswer,
  });

  final Order order;
  final HandheldPayUnits units;
  final int dueCents;
  final VoidCallback onBack;
  final ValueChanged<HandheldPayment> onPaid;
  final ValueChanged<String> onRefused;
  final VoidCallback onNoAnswer;

  @override
  ConsumerState<HandheldCashScreen> createState() => _HandheldCashScreenState();
}

class _HandheldCashScreenState extends ConsumerState<HandheldCashScreen> {
  /// Der getippte Betrag; null, solange ein Vorschlag gilt.
  KeypadInput? _typing;
  late int _given = widget.dueCents;

  /// Die Zahlung ist unterwegs: nichts nimmt einen Tipp.
  bool _busy = false;

  /// Der Satz zur letzten Absage.
  String? _message;

  void _suggest(int cents) {
    if (_busy) return;
    setState(() {
      _typing = null;
      _given = cents;
      _message = null;
    });
  }

  void _key(String key) {
    if (_busy) return;
    final typing = _typing;
    // "Löschen" auf einem Vorschlag lässt ihn stehen.
    if (typing == null && key == 'back') return;
    // Bis 99.999,99 €: so viel nimmt die Kassa höchstens an.
    final next = (typing ?? const KeypadInput(maxIntDigits: 5)).tap(key);
    setState(() {
      _typing = next;
      _given = next.cents;
      _message = null;
    });
  }

  void _back() {
    if (_busy) return;
    widget.onBack();
  }

  Future<void> _finish() async {
    // Der erste Tipp sperrt sofort, noch vor dem nächsten Bild.
    if (_busy) return;
    final due = widget.dueCents;
    if (due <= 0 || _given < due) return;
    final client = ref.read(clientStateProvider);
    final staff = client.staff;
    if (client.phase != LinkPhase.online || staff == null) return;
    final payments = ref.read(handheldPaymentsProvider);
    final l = L10n.of(context);
    final order = widget.order;
    final place = handheldPlaceName(l, order.kind, order.number);
    setState(() {
      _busy = true;
      _message = null;
    });
    PayOutcome outcome;
    try {
      outcome = await payments.payCash(
        order: order,
        units: widget.units,
        dueCents: due,
        givenCents: _given,
        staffId: staff.id,
      );
    } on Object {
      outcome = const PayBlocked();
    }
    if (!mounted) return;
    switch (outcome) {
      case PayDone(:final payment):
        widget.onPaid(payment);
      case PayNoAnswer():
        widget.onNoAnswer();
      case PayRefused(:final refusal, :final data):
        final text = refusalText(
          l,
          refusal,
          place: place,
          data: data,
          person: (n) => nameIsolateIn(context, n),
        );
        if (_leaveOn.contains(refusal)) {
          widget.onRefused(text);
        } else {
          setState(() {
            _busy = false;
            _message = text;
          });
        }
      case PayBlocked(:final notStored):
        final online =
            ref.read(clientStateProvider).phase == LinkPhase.online;
        setState(() {
          _busy = false;
          // Der eigene Speicher ist schuld, nicht die Kassa.
          _message = notStored
              ? l.handheldPayNotStored
              : online
              ? l.handheldRefusedFailed
              : l.handheldPayWaiting;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final due = widget.dueCents;
    final online = ref.watch(
      clientStateProvider.select((s) => s.phase == LinkPhase.online),
    );
    final short = _given < due;
    final canFinish = !_busy && !short && online && due > 0;
    final suggestions = cashSuggestions(
      due,
    ).take(handheldCashSuggestions).toList();
    final order = widget.order;
    final message = _message;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: ColoredBox(
        color: c.ground,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HandheldScreenHeader(
              backKey: const Key('hh-cash-back'),
              title:
                  '${handheldPlaceName(l, order.kind, order.number)} · '
                  '${l.kassaCash}',
              onBack: _back,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  KassaTokens.spaceXl,
                  KassaTokens.spaceXs,
                  KassaTokens.spaceXl,
                  KassaTokens.spaceMd,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _AmountRow(
                      key: const Key('hh-cash-due'),
                      label: l.kassaAmountDue,
                      cents: due,
                    ),
                    const SizedBox(height: KassaTokens.spaceXs),
                    _AmountRow(
                      key: const Key('hh-cash-given'),
                      label: l.kassaGiven,
                      cents: _given,
                    ),
                    const SizedBox(height: KassaTokens.spaceMd),
                    _ChangeRow(
                      key: const Key('hh-cash-change'),
                      missing: short,
                      cents: (_given - due).abs(),
                    ),
                    const SizedBox(height: KassaTokens.spaceXl),
                    Row(
                      children: [
                        for (var i = 0; i < suggestions.length; i++) ...[
                          if (i > 0) const SizedBox(width: KassaTokens.spaceMd),
                          Expanded(
                            child: _SuggestKey(
                              key: Key(
                                i == 0
                                    ? 'hh-cash-exact'
                                    : 'hh-cash-suggest-${suggestions[i]}',
                              ),
                              label: i == 0
                                  ? l.kassaExact
                                  : formatEuro(
                                      suggestions[i],
                                    ).replaceFirst(',00', ''),
                              amount: i > 0,
                              selected:
                                  _typing == null && _given == suggestions[i],
                              onTap: () => _suggest(suggestions[i]),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: KassaTokens.spaceMd),
                    _CashKeypad(onKey: _key),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                KassaTokens.spaceXl,
                KassaTokens.spaceSm,
                KassaTokens.spaceXl,
                KassaTokens.spaceXl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (message != null) ...[
                    HandheldWarnLine(
                      key: const Key('hh-cash-message'),
                      text: message,
                    ),
                    const SizedBox(height: KassaTokens.spaceSm),
                  ],
                  Text(
                    l.handheldCardAtRegister,
                    key: const Key('hh-cash-card-hint'),
                    textAlign: TextAlign.center,
                    style: text.bodySmall!.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: c.ink2,
                    ),
                  ),
                  const SizedBox(height: KassaTokens.spaceSm),
                  PrimaryButton(
                    key: const Key('hh-cash-done'),
                    label: _busy
                        ? l.handheldPayBooking
                        : !online
                        ? l.handheldPayWaiting
                        : l.kassaFinish,
                    maxLines: 2,
                    height: KassaTokens.handheldPlaceHeight,
                    onPressed: canFinish ? () => unawaited(_finish()) : null,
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

/// "Zu zahlen" oder "Gegeben" mit dem Betrag am Ende.
class _AmountRow extends StatelessWidget {
  const _AmountRow({super.key, required this.label, required this.cents});

  final String label;
  final int cents;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = text.titleLarge!.copyWith(
      fontWeight: FontWeight.w800,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodyLarge,
            ),
          ),
          const SizedBox(width: KassaTokens.spaceMd),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Ltr(
                child: Text(formatEuro(cents), maxLines: 1, style: style),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rückgeld, oder "Fehlt noch", solange Gegeben unter dem Betrag liegt.
class _ChangeRow extends StatelessWidget {
  const _ChangeRow({super.key, required this.missing, required this.cents});

  final bool missing;
  final int cents;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final ink = missing ? c.warnInk : c.accentInk;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: KassaTokens.spaceXl,
          vertical: KassaTokens.spaceMd,
        ),
        decoration: BoxDecoration(
          color: missing ? c.warnBg : c.accentSoft,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                missing ? l.kassaStillMissing : l.kassaChange,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
            ),
            const SizedBox(width: KassaTokens.spaceMd),
            Flexible(
              flex: 2,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Ltr(
                  child: Text(
                    formatEuro(cents),
                    maxLines: 1,
                    style: KassaText.amount(context).copyWith(
                      fontSize: 32,
                      letterSpacing: -0.02 * 32,
                      color: missing ? c.warnInk : c.ink,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ein Vorschlag ("Passend", "20 €"), 56 dp hoch; gewählt in der Farbe der
/// Kassa.
class _SuggestKey extends StatelessWidget {
  const _SuggestKey({
    super.key,
    required this.label,
    required this.amount,
    required this.selected,
    required this.onTap,
  });

  final String label;

  /// true: [label] ist ein Betrag und steht von links nach rechts; sonst
  /// ("Passend") in der Richtung der Sprache.
  final bool amount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Text(
      label,
      maxLines: 1,
      style: Theme.of(context).textTheme.titleLarge!.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: selected ? c.onAccent : c.ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Pressable(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : KassaTokens.motionFast,
        height: KassaTokens.handheldMinTap,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: KassaTokens.spaceXs),
        decoration: BoxDecoration(
          color: selected ? c.accent : c.card,
          borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
          border: Border.all(
            color: selected ? c.accent : c.line,
            width: KassaTokens.borderButton,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: amount ? Ltr(child: text) : text,
        ),
      ),
    );
  }
}

/// Das Zahlenfeld am Handgerät: wie das der Kassa (1 2 3 oben, in jeder
/// Sprache von links), jede Taste 56 dp hoch. Meldet `'0'` bis `'9'`, `','`
/// und `'back'`.
class _CashKeypad extends StatelessWidget {
  const _CashKeypad({required this.onKey});

  final ValueChanged<String> onKey;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final l = L10n.of(context);
    final style = Theme.of(context).textTheme.bodyMedium!.copyWith(
      fontSize: 24,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Widget key(
      String name,
      String value,
      Widget child, {
      bool quiet = false,
      String? semanticLabel,
    }) => Expanded(
      child: Pressable(
        key: Key('hh-key-$name'),
        onTap: () => onKey(value),
        semanticLabel: semanticLabel,
        child: Container(
          height: KassaTokens.handheldMinTap,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: quiet ? c.fill : c.card,
            borderRadius: BorderRadius.circular(KassaTokens.radiusXl),
            border: quiet
                ? null
                : Border.all(color: c.line, width: KassaTokens.borderButton),
          ),
          child: child,
        ),
      ),
    );
    Widget digit(int d) => key('$d', '$d', Text('$d', style: style));
    Widget row(List<Widget> cells) => Row(
      children: [
        for (var i = 0; i < cells.length; i++) ...[
          if (i > 0) const SizedBox(width: KassaTokens.spaceMd),
          cells[i],
        ],
      ],
    );
    return Ltr(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          row([digit(1), digit(2), digit(3)]),
          const SizedBox(height: KassaTokens.spaceMd),
          row([digit(4), digit(5), digit(6)]),
          const SizedBox(height: KassaTokens.spaceMd),
          row([digit(7), digit(8), digit(9)]),
          const SizedBox(height: KassaTokens.spaceMd),
          row([
            key(
              'comma',
              ',',
              Text(',', style: style),
              quiet: true,
              semanticLabel: l.uiKeypadComma,
            ),
            digit(0),
            key(
              'back',
              'back',
              Icon(LucideIcons.delete, size: 26, color: c.ink),
              quiet: true,
              semanticLabel: l.uiKeypadDelete,
            ),
          ]),
        ],
      ),
    );
  }
}
