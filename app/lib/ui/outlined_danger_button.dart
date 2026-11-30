import 'package:material_ui/material_ui.dart';

import 'pressable.dart';
import 'tokens.dart';

/// Die Taste "Entfernen" in einer Rückfrage: umrandet in der Warnfarbe, nicht
/// die gefüllte Haupttaste. Sie löscht etwas; die ruhige Taste daneben
/// ("Zurück") ist die sichere.
class OutlinedDangerButton extends StatelessWidget {
  const OutlinedDangerButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.height = 60,
  });

  final String label;
  final VoidCallback? onPressed;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = KassaColors.of(context);
    return Pressable(
      onTap: onPressed,
      semanticLabel: label,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: KassaTokens.spaceXxl),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(KassaTokens.radiusXxl),
          border: Border.all(color: c.red, width: 2),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleLarge!.copyWith(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: c.red,
          ),
        ),
      ),
    );
  }
}
