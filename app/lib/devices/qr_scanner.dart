// Die Kamera liest den QR-Code der Kassa (Stufe 4b-1, Spec 5.2). In der App
// über `mobile_scanner` (mit eingebautem Leser, ohne Google-Play-Dienste);
// Tests setzen über [qrScanBuilderProvider] eine Attrappe ein.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Baut das Bild der Kamera. [onCode] bekommt jeden gelesenen Text;
/// [onDenied], wenn die Kamera nicht erlaubt ist.
typedef QrScanBuilder =
    Widget Function({
      required void Function(String text) onCode,
      required VoidCallback onDenied,
    });

final qrScanBuilderProvider = Provider<QrScanBuilder>(
  (ref) =>
      ({required onCode, required onDenied}) =>
          CameraQrScan(onCode: onCode, onDenied: onDenied),
);

/// Nur das Bild der Kamera; Rahmen, Texte und Tasten legt der Bildschirm
/// darüber. Liest nur QR-Codes und meldet denselben Text höchstens einmal je
/// Sekunde. Verschwindet das Widget, gibt es die Kamera frei.
class CameraQrScan extends StatefulWidget {
  const CameraQrScan({super.key, required this.onCode, required this.onDenied});

  final void Function(String text) onCode;
  final VoidCallback onDenied;

  @override
  State<CameraQrScan> createState() => _CameraQrScanState();
}

class _CameraQrScanState extends State<CameraQrScan> {
  static const _repeatAfter = Duration(seconds: 1);

  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );

  String? _lastText;
  DateTime? _lastAt;
  bool _denied = false;

  @override
  void dispose() {
    // MobileScanner hält die Kamera an; freigeben muss sie, wer den
    // Controller angelegt hat.
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    final now = DateTime.now();
    for (final code in capture.barcodes) {
      final text = code.rawValue;
      if (text == null || text.isEmpty) continue;
      final lastAt = _lastAt;
      if (text == _lastText &&
          lastAt != null &&
          now.difference(lastAt) < _repeatAfter) {
        continue;
      }
      _lastText = text;
      _lastAt = now;
      widget.onCode(text);
    }
  }

  Widget _onError(BuildContext context, MobileScannerException error) {
    switch (error.errorCode) {
      // Nicht erlaubt, keine Kamera oder die Kamera startet nicht.
      case MobileScannerErrorCode.permissionDenied:
      case MobileScannerErrorCode.unsupported:
      case MobileScannerErrorCode.genericError:
        if (!_denied) {
          _denied = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onDenied();
          });
        }
      default:
        break;
    }
    // Kein Bild; was statt der Kamera steht, zeigt der Bildschirm.
    return const SizedBox.expand();
  }

  @override
  Widget build(BuildContext context) {
    return MobileScanner(
      controller: _controller,
      onDetect: _onDetect,
      errorBuilder: _onError,
    );
  }
}
