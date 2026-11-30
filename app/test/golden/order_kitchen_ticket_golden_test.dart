import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/devices/kitchen_ticket_image.dart';
import 'package:kassa/devices/mono_image.dart';
import 'package:kassa/domain/kitchen_ticket.dart';

import '../support/golden_image.dart';
import '../support/pump.dart';

// Bildvergleich der Küchenzettel einer Bestellung, nach der Schwelle wie aus
// dem Drucker. Neu erzeugen mit
// `flutter test --update-goldens test/golden/order_kitchen_ticket_golden_test.dart`.

const _lines = [
  KitchenLine(
    quantity: 2,
    name: 'Huhn Bowl',
    info: 'scharf',
    options: ['XXL', 'Nudeln'],
  ),
  KitchenLine(quantity: 1, name: 'Teigtaschen'),
];

KitchenTicket _round({
  String title = 'KÜCHE',
  String name = 'Tisch 5',
  String? banner,
  KitchenTicketKind kind = KitchenTicketKind.order,
  AppLanguage language = AppLanguage.de,
  List<KitchenLine> lines = _lines,
  String? note,
}) => KitchenTicket(
  language: language,
  kind: kind,
  title: title,
  banner: banner,
  time: DateTime(2026, 11, 29, 19, 5),
  staffName: 'Ayşe',
  lines: lines,
  orderName: name,
  note: note,
);

Future<ui.Image> _toImage(MonoImage mono) async {
  final rgba = Uint8List(mono.width * mono.height * 4);
  for (var y = 0; y < mono.height; y++) {
    for (var x = 0; x < mono.width; x++) {
      final v = mono.at(x, y) ? 0 : 255;
      final i = (y * mono.width + x) * 4;
      rgba
        ..[i] = v
        ..[i + 1] = v
        ..[i + 2] = v
        ..[i + 3] = 255;
    }
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
  final descriptor = ui.ImageDescriptor.raw(
    buffer,
    width: mono.width,
    height: mono.height,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await descriptor.instantiateCodec();
  return (await codec.getNextFrame()).image;
}

Future<void> _expectGolden(KitchenTicket ticket, int width, String file) async {
  final mono = await renderKitchenTicket(ticket, widthDots: width);
  final image = await _toImage(mono);
  await expectGoldenImage(image, 'goldens/$file.png');
  image.dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBundledFonts);

  test('Zettel einer Runde (de) bei 576 Punkten', () async {
    await _expectGolden(_round(), 576, 'bestellung_runde_de_576');
  });

  test('Zettel einer Runde, Theke (tr) bei 384 Punkten', () async {
    await _expectGolden(
      _round(
        title: 'MUTFAK',
        name: 'Tezgâh 12',
        language: AppLanguage.tr,
        lines: const [
          KitchenLine(quantity: 2, name: 'Tavuk şiş dürüm', info: 'acılı'),
          KitchenLine(quantity: 1, name: 'Mercimek çorbası'),
        ],
      ),
      384,
      'bestellung_runde_tr_384',
    );
  });

  test('Zettel einer Runde (zh) bei 576 Punkten', () async {
    await _expectGolden(
      _round(
        title: '厨房',
        name: '桌 5',
        language: AppLanguage.zh,
        lines: const [
          KitchenLine(quantity: 2, name: '鸡肉饭碗', options: ['特大', '面条']),
          KitchenLine(quantity: 1, name: '饺子'),
        ],
      ),
      576,
      'bestellung_runde_zh_576',
    );
  });

  test('Zettel einer Runde (ar) bei 576 Punkten', () async {
    await _expectGolden(
      _round(
        title: 'المطبخ',
        name: 'طاولة 5',
        language: AppLanguage.ar,
        lines: const [
          KitchenLine(quantity: 2, name: 'طبق دجاج', options: ['كبير جدًا']),
          KitchenLine(quantity: 1, name: 'زلابية'),
        ],
      ),
      576,
      'bestellung_runde_ar_576',
    );
  });

  test('Storno einer Bestellung (de) bei 576 Punkten', () async {
    await _expectGolden(
      _round(
        banner: 'STORNO',
        kind: KitchenTicketKind.voided,
        lines: const [KitchenLine(quantity: 1, name: 'Teigtaschen')],
      ),
      576,
      'bestellung_storno_de_576',
    );
  });

  test('Kopie einer Runde (de) bei 576 Punkten', () async {
    await _expectGolden(
      _round(banner: 'KOPIE', kind: KitchenTicketKind.copy),
      576,
      'bestellung_kopie_de_576',
    );
  });

  test('Tischwechsel (de) bei 576 Punkten', () async {
    await _expectGolden(
      _round(
        name: 'Tisch 8',
        kind: KitchenTicketKind.moved,
        lines: const [],
        note: 'Tisch 5 ist jetzt Tisch 8',
      ),
      576,
      'bestellung_tischwechsel_de_576',
    );
  });

  // Schmales Papier, längerer Name: passt er nicht neben den Titel, steht er
  // in einer eigenen Zeile darunter.
  test(
    'Langer Name auf schmalem Papier (de, Tisch 12) bei 384 Punkten',
    () async {
      await _expectGolden(
        _round(name: 'Tisch 12'),
        384,
        'bestellung_name_tisch12_de_384',
      );
    },
  );

  test(
    'Langer Name auf schmalem Papier (de, Theke 123) bei 384 Punkten',
    () async {
      await _expectGolden(
        _round(name: 'Theke 123'),
        384,
        'bestellung_name_theke123_de_384',
      );
    },
  );

  test('Langer Name auf schmalem Papier (ar) bei 384 Punkten', () async {
    await _expectGolden(
      _round(
        title: 'المطبخ',
        name: 'الكاونتر 12',
        language: AppLanguage.ar,
        lines: const [KitchenLine(quantity: 2, name: 'طبق دجاج')],
      ),
      384,
      'bestellung_name_ar_384',
    );
  });

  test('Langer Name auf schmalem Papier (zh) bei 384 Punkten', () async {
    await _expectGolden(
      _round(
        title: '厨房',
        name: '柜台 12',
        language: AppLanguage.zh,
        lines: const [KitchenLine(quantity: 2, name: '饺子')],
      ),
      384,
      'bestellung_name_zh_384',
    );
  });

  test(
    'Name neben längerem Titel passt nicht (en, Counter 123) bei 384 Punkten',
    () async {
      await _expectGolden(
        _round(
          title: 'KITCHEN',
          name: 'Counter 123',
          language: AppLanguage.en,
          lines: const [KitchenLine(quantity: 2, name: 'Chicken bowl')],
        ),
        384,
        'bestellung_name_untereinander_en_384',
      );
    },
  );

  test('Name neben längerem Titel passt nicht (ar, Zeilenanfang rechts) bei '
      '384 Punkten', () async {
    await _expectGolden(
      _round(
        title: 'المطبخ الرئيسي',
        name: 'الكاونتر 123',
        language: AppLanguage.ar,
        lines: const [KitchenLine(quantity: 2, name: 'طبق دجاج')],
      ),
      384,
      'bestellung_name_untereinander_ar_384',
    );
  });
}
