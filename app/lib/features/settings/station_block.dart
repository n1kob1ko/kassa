import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import '../../data/station_settings.dart';
import '../../devices/printer.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/language_picker.dart';
import '../../ui/ltr.dart';
import '../../ui/outlined_danger_button.dart';
import '../../ui/pressable.dart';
import '../../ui/primary_button.dart';
import '../../ui/print_problem_text.dart';
import '../../ui/segmented.dart';
import '../../ui/station_texts.dart';
import '../../ui/tokens.dart';
import '../items/item_detail.dart' show FailedHint;
import '../kassa/kitchen_service.dart';
import 'kitchen_section.dart' show SettingsBlock, SettingsLine, SettingsNotice;
import 'printer_panel.dart';

enum _Remove { none, question, blocked }

/// Der Block einer weiteren Station in der Karte "Küche": Name, "Druckt" (am
/// Bondrucker oder eigener Drucker mit derselben Auswahl wie beim
/// Küchendrucker), Sprache des Zettels, "Probe drucken" und "Station
/// entfernen". Jede Änderung geht über [onChange] und wird sofort gespeichert.
class StationBlock extends ConsumerStatefulWidget {
  const StationBlock({
    super.key,
    required this.station,
    required this.onChange,
  });

  final Station station;
  final Future<void> Function(
    RegisterSettings Function(RegisterSettings s) change,
  )
  onChange;

  @override
  ConsumerState<StationBlock> createState() => _StationBlockState();
}

class _StationBlockState extends ConsumerState<StationBlock> {
  bool _sampling = false;
  PrintOutcome? _sample;

  /// Ein Wechsel des Druckorts macht eine laufende Probe ungültig.
  int _sampleGeneration = 0;

  _Remove _remove = _Remove.none;
  int _openOrders = 0;
  bool _busy = false;
  bool _failed = false;
  final _questionKey = GlobalKey();

  /// Eben auf "Eigener Drucker" getippt: Die Auswahl darunter sucht gleich.
  /// Beim Öffnen der Einstellungen allein sucht sie nicht.
  bool _ownChosen = false;

  String get _key => widget.station.key;

  @override
  void didUpdateWidget(StationBlock old) {
    super.didUpdateWidget(old);
    if (old.station.ownPrinter != widget.station.ownPrinter ||
        old.station.printerAddress != widget.station.printerAddress) {
      // Das Ergebnis der Probe galt dem bisherigen Drucker.
      _sample = null;
      _sampleGeneration++;
    }
  }

  void _change(Station Function(Station s) change) =>
      widget.onChange((s) => s.changeStation(_key, change));

  Future<void> _printSample() async {
    if (_sampling) return;
    final generation = _sampleGeneration;
    setState(() {
      _sampling = true;
      _sample = null;
    });
    PrintOutcome outcome;
    try {
      outcome = await ref.read(kitchenServiceProvider).printStationSample(_key);
    } catch (_) {
      outcome = const PrintOutcome.failed(PrintProblem.unreachable);
    }
    if (!mounted) return;
    setState(() {
      _sampling = false;
      if (generation == _sampleGeneration) _sample = outcome;
    });
  }

  /// Die Rückfrage (oder der Satz zur Sperre) steht unten in der Karte und
  /// kann aus dem Bild ragen: so weit rollen, dass sie ganz zu sehen ist.
  void _showQuestion() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _questionKey.currentContext;
      if (context == null || !context.mounted) return;
      Scrollable.ensureVisible(
        context,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : KassaTokens.motionSlow,
        curve: KassaTokens.motionCurve,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  /// "Station entfernen": Ist eine Bestellung offen, geht es nicht, und der
  /// Satz steht gleich da (keine Rückfrage, die nichts bewirken kann).
  Future<void> _askRemove() async {
    var open = 0;
    try {
      open = await ref.read(orderRepositoryProvider).openCount();
    } catch (_) {
      // `removeStation` prüft beim Entfernen noch einmal.
    }
    if (!mounted) return;
    setState(() {
      _openOrders = open;
      _remove = open > 0 ? _Remove.blocked : _Remove.question;
      _failed = false;
    });
    _showQuestion();
  }

  Future<void> _confirmRemove() async {
    if (_busy) return;
    _busy = true;
    try {
      await ref.read(settingsRepositoryProvider).removeStation(_key);
      // Der Block verschwindet mit dem neuen Stand der Einstellungen.
    } on StationInUse catch (e) {
      if (mounted) {
        setState(() {
          _openOrders = e.openOrders;
          _remove = _Remove.blocked;
        });
        _showQuestion();
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _busy = false;
    }
  }

  void _back() => setState(() {
    _remove = _Remove.none;
    _failed = false;
  });

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final s =
        ref.watch(settingsStreamProvider).value ?? const RegisterSettings();
    final station = widget.station;
    final c = KassaColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Der Name steht größer als die Zeilen darunter: So ist zu sehen,
          // zu welcher Station sie gehören.
          Text(
            stationName(l, _key),
            style: Theme.of(context).textTheme.titleLarge!
                .copyWith(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          SettingsBlock(
            title: l.stationPrints,
            child: Segmented<bool>(
              expand: true,
              segments: [
                (false, l.settingsKitchenAtReceiptPrinter),
                (true, l.stationOwnPrinter),
              ],
              selected: station.ownPrinter,
              keyFor: (own) => Key(
                own
                    ? 'station-printer-own-$_key'
                    : 'station-printer-receipt-$_key',
              ),
              onSelected: (own) {
                if (own && !station.ownPrinter) {
                  setState(() => _ownChosen = true);
                }
                _change((x) => x.copyWith(ownPrinter: own));
              },
            ),
          ),
          if (station.ownPrinter) ...[
            // Die Seite zum Einrichten bleibt Deutsch, wie beim Bondrucker.
            Ltr(
              child: PrinterPanel.station(_key, searchOnOpen: _ownChosen),
            ),
            if (station.printerKind == PrinterKind.none)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: SettingsNotice(
                  key: Key('station-no-printer-$_key'),
                  text: l.stationNoPrinter,
                  ok: false,
                ),
              ),
          ] else if (s.printerKind == PrinterKind.none)
            // Am Bondrucker ohne Bondrucker käme nie ein Zettel.
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: SettingsNotice(
                key: Key('station-no-receipt-printer-$_key'),
                text: l.settingsKitchenNoReceiptPrinter,
                ok: false,
              ),
            ),
          const SettingsLine(),
          SettingsBlock(
            title: l.settingsKitchenLanguage,
            child: LanguagePicker(
              keyPrefix: 'station-language-$_key',
              value: station.language,
              onChanged: (language) =>
                  _change((x) => x.copyWith(language: language)),
            ),
          ),
          PrimaryButton(
            key: Key('station-sample-$_key'),
            label: _sampling
                ? l.settingsKitchenSamplePrinting
                : l.settingsKitchenSample,
            icon: LucideIcons.printer,
            filled: false,
            height: 64,
            onPressed: _sampling ? null : _printSample,
          ),
          if (_sample != null && !_sampling)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: KassaTokens.spaceLg),
                child: SettingsNotice(
                  key: Key('station-sample-result-$_key'),
                  text: _sampleText(l, _sample!),
                  ok: _sample!.ok,
                ),
              ),
            ),
          const SizedBox(height: KassaTokens.spaceLg),
          const SettingsLine(),
          if (_remove == _Remove.none)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Pressable(
                key: Key('station-remove-$_key'),
                onTap: _askRemove,
                minTapSize: const Size(0, KassaTokens.minTap),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: KassaTokens.spaceLg,
                    vertical: KassaTokens.spaceMd,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.trash2, size: 20, color: c.red),
                      const SizedBox(width: KassaTokens.spaceMd),
                      Text(
                        l.stationRemove,
                        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: c.red,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            _removeBox(context, l),
          const SizedBox(height: KassaTokens.spaceLg),
        ],
      ),
    );
  }

  String _sampleText(L10n l, PrintOutcome outcome) {
    if (outcome.ok) return l.settingsKitchenSamplePrinted;
    final problem = outcome.problem!;
    return problem == PrintProblem.notSetUp && widget.station.ownPrinter
        ? l.stationNoPrinter
        : printProblemText(l, problem);
  }

  /// Die Rückfrage mit "Entfernen" und "Zurück", oder bei einer offenen
  /// Bestellung der Satz dazu mit "Zurück".
  Widget _removeBox(BuildContext context, L10n l) {
    final c = KassaColors.of(context);
    final blocked = _remove == _Remove.blocked;
    return Container(
      key: _questionKey,
      margin: const EdgeInsets.only(top: KassaTokens.spaceLg),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
        border: Border.all(color: c.line, width: KassaTokens.borderButton),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            blocked
                ? l.stationRemoveBlocked(_openOrders)
                : l.stationRemoveQuestion(stationName(l, _key)),
            key: Key(
              blocked ? 'station-remove-blocked' : 'station-remove-question',
            ),
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
          if (_failed) const FailedHint(),
          const SizedBox(height: KassaTokens.spaceXl),
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  key: const Key('station-remove-back'),
                  label: l.stationRemoveBack,
                  filled: false,
                  height: 60,
                  onPressed: _back,
                ),
              ),
              if (!blocked) ...[
                const SizedBox(width: KassaTokens.spaceLg),
                Expanded(
                  child: KeyedSubtree(
                    key: const Key('station-remove-confirm'),
                    child: OutlinedDangerButton(
                      label: l.stationRemoveConfirm,
                      onPressed: _confirmRemove,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
