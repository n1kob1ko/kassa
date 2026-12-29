// 1.22.0: Name eines Artikels oder einer Kategorie eingeben. Die einzige
// Tastatur im Bereich Artikel (siehe test/no_text_field_test.dart): sie kommt
// nur beim Anlegen und Umbenennen vor, nie im Kassenablauf.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/catalog.dart';
import '../../l10n/generated/l10n.dart';
import '../../ui/primary_button.dart';
import '../../ui/tokens.dart';
import 'item_detail.dart' show FailedHint;

/// Ein Feld für einen Namen: groß, mit Rahmen in der Akzentfarbe, sobald es
/// den Fokus hat, höchstens [maxCatalogNameLength] Zeichen. "Fertig" auf der
/// Tastatur ruft [onSubmitted].
class CatalogNameField extends StatefulWidget {
  const CatalogNameField({
    super.key,
    required this.controller,
    required this.label,
    this.autofocus = true,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final bool autofocus;
  final VoidCallback? onSubmitted;

  @override
  State<CatalogNameField> createState() => _CatalogNameFieldState();
}

class _CatalogNameFieldState extends State<CatalogNameField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    final text = Theme.of(context).textTheme;
    final focused = _focus.hasFocus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(
            widget.label,
            style: text.bodyLarge!.copyWith(
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
        ),
        const SizedBox(height: KassaTokens.spaceSm),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _focus.requestFocus,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: KassaTokens.keypadInputHeight,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: KassaTokens.spaceXxl,
              vertical: KassaTokens.spaceMd,
            ),
            alignment: AlignmentDirectional.centerStart,
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
              border: Border.all(
                color: focused ? c.accent : c.line,
                width: focused
                    ? KassaTokens.borderStrong
                    : KassaTokens.borderButton,
              ),
            ),
            child: Semantics(
              label: widget.label,
              child: TextField(
                key: const Key('catalog-name-field'),
                controller: widget.controller,
                focusNode: _focus,
                autofocus: widget.autofocus,
                textCapitalization: TextCapitalization.sentences,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  // Zählt wie cleanCatalogName (Unicode-Zeichen), damit ein
                  // voller Name nie still "Speichern" sperrt.
                  TextInputFormatter.withFunction(
                    (old, next) => next.text.runes.length > maxCatalogNameLength
                        ? old
                        : next,
                  ),
                ],
                onSubmitted: (_) => widget.onSubmitted?.call(),
                maxLines: 1,
                style: text.titleMedium!.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
                cursorColor: c.accent,
                scrollPadding: const EdgeInsets.all(96),
                decoration: const InputDecoration.collapsed(hintText: null),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Die rechte Spalte als Eingabe eines Namens: Überschrift, Feld, unten
/// "Abbrechen" und [saveLabel]. Speichern geht erst mit einem gültigen Namen
/// (siehe [cleanCatalogName]) und ruft [onSave] mit dem gekürzten Namen.
class NameEntry extends StatefulWidget {
  const NameEntry({
    super.key,
    required this.title,
    this.initial = '',
    required this.saveLabel,
    required this.failed,
    required this.onSave,
    required this.onCancel,
  });

  final String title;
  final String initial;
  final String saveLabel;
  final bool failed;
  final ValueChanged<String> onSave;
  final VoidCallback onCancel;

  @override
  State<NameEntry> createState() => _NameEntryState();
}

class _NameEntryState extends State<NameEntry> {
  late final _controller = TextEditingController(text: widget.initial)
    ..addListener(() => setState(() {}));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? get _name => cleanCatalogName(_controller.text);

  void _save() {
    final name = _name;
    if (name != null) widget.onSave(name);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      key: const Key('name-entry'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.title, style: text.headlineMedium),
                const SizedBox(height: KassaTokens.spaceXxl),
                CatalogNameField(
                  controller: _controller,
                  label: l.itemsName,
                  onSubmitted: _save,
                ),
              ],
            ),
          ),
        ),
        if (widget.failed) const FailedHint(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  key: const Key('cancel-name'),
                  label: l.kassaCancel,
                  filled: false,
                  height: KassaTokens.secondaryActionHeight,
                  onPressed: widget.onCancel,
                ),
              ),
              const SizedBox(width: KassaTokens.spaceMd),
              Expanded(
                child: PrimaryButton(
                  key: const Key('save-name'),
                  label: widget.saveLabel,
                  labelSize: 17,
                  height: KassaTokens.secondaryActionHeight,
                  onPressed: _name == null ? null : _save,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
