import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/devices/kitchen_ticket_image.dart';
import 'package:kassa/devices/mono_image.dart';
import 'package:kassa/domain/catalog.dart' show TaxRate;
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/menu_dictionary.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_line_snapshot.dart';
import 'package:kassa/ui/kitchen_texts.dart';

import '../support/golden_image.dart';
import '../support/pump.dart';

// Bildvergleich der Zettel je Station, mit "WARTEN" und "ABRUF", nach der
// Schwelle wie aus dem Drucker. Neu erzeugen mit
// `flutter test --update-goldens test/golden/station_ticket_golden_test.dart`.

KitchenTicket _ticket(
  AppLanguage language, {
  required String station,
  required String name,
  required KitchenTicketKind kind,
  required List<KitchenLine> lines,
  String? banner,
  String? note,
}) {
  final texts = kitchenTextsFor(language);
  return KitchenTicket(
    language: language,
    kind: kind,
    title: texts.station(station),
    banner: banner,
    time: DateTime(2026, 11, 29, 19, 5),
    staffName: 'Ayşe',
    lines: lines,
    orderName: name,
    note: note,
  );
}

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

  test('Runde mit wartendem Gang (de) bei 576 Punkten', () async {
    final t = kitchenTextsFor(AppLanguage.de);
    await _expectGolden(
      _ticket(
        AppLanguage.de,
        station: 'kitchen',
        name: 'Tisch 5',
        kind: KitchenTicketKind.order,
        lines: [
          const KitchenLine(quantity: 1, name: 'Teigtaschen'),
          KitchenLine(
            quantity: 2,
            name: 'Huhn Bowl',
            info: 'scharf',
            options: const ['XXL', 'Nudeln'],
            heading: t.courseHold(2),
          ),
          const KitchenLine(quantity: 1, name: 'Obstsalat'),
        ],
      ),
      576,
      'station_runde_warten_de_576',
    );
  });

  test('Runde mit wartendem Gang (ar) bei 576 Punkten', () async {
    final t = kitchenTextsFor(AppLanguage.ar);
    await _expectGolden(
      _ticket(
        AppLanguage.ar,
        station: 'kitchen',
        name: t.table(5),
        kind: KitchenTicketKind.order,
        lines: [
          const KitchenLine(quantity: 1, name: 'زلابية'),
          KitchenLine(
            quantity: 2,
            name: 'طبق دجاج',
            options: const ['كبير جدًا'],
            heading: t.courseHold(2),
          ),
        ],
      ),
      576,
      'station_runde_warten_ar_576',
    );
  });

  test('Runde an der Bar (zh) bei 576 Punkten', () async {
    final t = kitchenTextsFor(AppLanguage.zh);
    await _expectGolden(
      _ticket(
        AppLanguage.zh,
        station: 'bar',
        name: t.table(5),
        kind: KitchenTicketKind.order,
        lines: const [
          KitchenLine(quantity: 2, name: '可乐'),
          KitchenLine(quantity: 1, name: '柠檬水', options: ['少冰']),
        ],
      ),
      576,
      'station_bar_runde_zh_576',
    );
  });

  test('Abruf (de) bei 576 Punkten', () async {
    final t = kitchenTextsFor(AppLanguage.de);
    await _expectGolden(
      _ticket(
        AppLanguage.de,
        station: 'kitchen',
        name: t.table(5),
        kind: KitchenTicketKind.call,
        banner: t.call,
        note: t.course(2),
        lines: const [
          KitchenLine(
            quantity: 2,
            name: 'Huhn Bowl',
            info: 'scharf',
            options: ['XXL', 'Nudeln'],
          ),
          KitchenLine(quantity: 1, name: 'Obstsalat'),
        ],
      ),
      576,
      'station_abruf_de_576',
    );
  });

  test('Abruf (tr) bei 384 Punkten', () async {
    final t = kitchenTextsFor(AppLanguage.tr);
    await _expectGolden(
      _ticket(
        AppLanguage.tr,
        station: 'kitchen',
        name: t.table(12),
        kind: KitchenTicketKind.call,
        banner: t.call,
        note: t.course(2),
        lines: const [
          KitchenLine(quantity: 2, name: 'Tavuk şiş dürüm', info: 'acılı'),
          KitchenLine(quantity: 1, name: 'Mercimek çorbası'),
        ],
      ),
      384,
      'station_abruf_tr_384',
    );
  });

  test('Storno an der Bar (de) bei 576 Punkten', () async {
    final t = kitchenTextsFor(AppLanguage.de);
    await _expectGolden(
      _ticket(
        AppLanguage.de,
        station: 'bar',
        name: t.table(5),
        kind: KitchenTicketKind.voided,
        banner: t.voided,
        lines: const [KitchenLine(quantity: 1, name: 'Cola 0,33 l')],
      ),
      576,
      'station_storno_bar_de_576',
    );
  });

  // Alle Zeilen der Runde im 2. Gang: die erste Zeile trägt die Überschrift,
  // darüber steht nur die Linie unter dem Kopf. Über den Bau des Zettels, damit
  // das Bild auch Bau und Zeichnung zusammen prüft.
  KitchenTicket onlyWaitingTicket() {
    final time = DateTime(2026, 11, 29, 19, 5);
    OrderLine line(String id, String name, int quantity) => OrderLine(
      id: id,
      orderId: 'o',
      roundId: 'r',
      round: 1,
      position: 0,
      snapshot: OrderLineSnapshot(
        itemId: id,
        name: name,
        priceCents: 100,
        taxRate: TaxRate.normal,
        depositCents: 0,
        categoryId: 'kueche',
      ),
      forKitchen: true,
      course: 2,
      orderedQuantity: quantity,
      createdAt: time,
      staffId: 's',
      staffName: 'Ayşe',
    );
    final order = Order(
      id: 'o',
      kind: OrderKind.table,
      number: 5,
      state: OrderState.open,
      openedAt: time,
      openedById: 's',
      openedByName: 'Ayşe',
      lines: [line('a', 'Huhn Bowl', 2), line('b', 'Obstsalat', 1)],
    );
    final ticket = buildRoundTicket(
      order,
      1,
      language: AppLanguage.de,
      texts: kitchenTextsFor(AppLanguage.de),
      dictionary: const MenuDictionary({}),
      time: time,
      staffName: 'Ayşe',
    )!;
    expect(ticket.lines.first.heading, '2. GANG: WARTEN');
    return ticket;
  }

  test('Runde nur mit wartendem Gang (de) bei 576 Punkten', () async {
    await _expectGolden(
      onlyWaitingTicket(),
      576,
      'station_runde_nur_warten_de_576',
    );
  });

  // Das Bild vergleicht der Test nicht verlässlich genug, darum zählt dieser
  // Test die gestrichelten Linien: unter dem Kopf und am Ende, keine dritte
  // direkt darunter.
  test(
    'Überschrift als erste Zeile: keine zweite Linie unter dem Kopf',
    () async {
      final mono = await renderKitchenTicket(
        onlyWaitingTicket(),
        widthDots: 576,
      );
      var groups = 0;
      var inRule = false;
      for (var y = 0; y < mono.height; y++) {
        var dark = 0;
        for (var x = 12; x < 564; x++) {
          if (mono.at(x, y)) dark++;
        }
        final isRule = dark / 552 > 0.5 && dark / 552 < 0.65;
        if (isRule && !inRule) groups++;
        inRule = isRule;
      }
      expect(groups, 2);
    },
  );
}
