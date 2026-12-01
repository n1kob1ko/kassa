// Helfer für die Tests des CommandRunner (Stufe 4b-1, Task 2). Keine
// Erwartungen.

import 'dart:math' show Random;
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:kassa/core/app_language.dart' show KitchenMode, RegisterKind;
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_repository.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/receipt_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/sold_out_repository.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/remote/command_runner.dart';
import 'package:kassa/rksv/rksv_journal.dart';
import 'package:kassa/rksv/rksv_secrets.dart';

import '../support/fake_signature_unit.dart';
import '../support/sales.dart';

/// Ein [HandheldRepository], das beim Speichern einer Antwort einmal wirft.
class FlakyHandhelds extends HandheldRepository {
  FlakyHandhelds(super.db, super.clock);

  bool failNext = false;

  @override
  Future<void> saveAnswer({
    required String commandId,
    required String handheldId,
    required String staffId,
    required String kind,
    required String answerJson,
  }) async {
    if (failNext) {
      failNext = false;
      throw StateError('Platte voll');
    }
    return super.saveAnswer(
      commandId: commandId,
      handheldId: handheldId,
      staffId: staffId,
      kind: kind,
      answerJson: answerJson,
    );
  }
}

/// Eine Kassa im Speicher mit einem [CommandRunner], dessen Drucke
/// aufgezeichnet werden.
class RunnerRig {
  RunnerRig._(this.shop, this.ben);

  final TestShop shop;
  final Staff ben;
  late final OrderRepository orders = OrderRepository(
    shop.db,
    shop.clock,
    shop.days,
  );
  late final SettingsRepository settings = SettingsRepository(shop.db);
  late final SoldOutRepository soldOut = SoldOutRepository(
    shop.db,
    shop.clock,
  );
  late final KitchenSlipRepository slips = KitchenSlipRepository(
    shop.db,
    shop.clock,
  );
  late final FlakyHandhelds handhelds = FlakyHandhelds(shop.db, shop.clock);

  /// Der Stempel der Speisekarte, den die Kassa gerade nennt.
  String stamp = 'karte-1';

  final kitchen = <(String, int)>[];
  final slipPrints = <String>[];
  final interims = <(String, String, String)>[];

  late final CommandRunner runner = CommandRunner(
    db: shop.db,
    orders: orders,
    settings: settings,
    catalog: shop.catalogRepo,
    soldOut: soldOut,
    staff: shop.staffRepo,
    slips: slips,
    handhelds: handhelds,
    clock: shop.clock,
    menuStamp: (_) => stamp,
    printKitchen: (orderId, seq) => kitchen.add((orderId, seq)),
    printSlip: slipPrints.add,
    printInterim: (orderId, staff, handheldId) =>
        interims.add((orderId, staff.id, handheldId)),
  );

  // Stufe 4b-2a, Task 5: ein zweiter Runner, der bar kassiert.

  /// Die Bons, mit denen [payRunner] kassiert. Vorgabe: die Bons der Kassa
  /// ohne Journal; [startSignature] setzt andere. Nur vor dem ersten Zugriff
  /// auf [payRunner] ändern.
  late ReceiptRepository payReceipts = shop.receipts;

  /// Gesetzt: die Kassa zählt gerade die Lade.
  bool counting = false;

  /// Die Angaben zum Beleg, die [payRunner] in die Antwort legt.
  Future<Map<String, dynamic>> Function(Receipt receipt) plan = (_) async =>
      const {};

  /// Die Bons, die [payRunner] nach der Transaktion ausgegeben hat.
  final remoteSales = <Receipt>[];

  /// Wie [runner], dazu mit [payReceipts], [counting], [plan] und
  /// [remoteSales]. Eine eigene Warteschlange: ein Test nimmt nur einen der
  /// beiden.
  late final CommandRunner payRunner = CommandRunner(
    db: shop.db,
    orders: orders,
    settings: settings,
    catalog: shop.catalogRepo,
    soldOut: soldOut,
    staff: shop.staffRepo,
    slips: slips,
    handhelds: handhelds,
    clock: shop.clock,
    menuStamp: (_) => stamp,
    printKitchen: (orderId, seq) => kitchen.add((orderId, seq)),
    printSlip: slipPrints.add,
    printInterim: (orderId, staff, handheldId) =>
        interims.add((orderId, staff.id, handheldId)),
    receipts: payReceipts,
    countingDrawer: () => counting,
    receiptPlan: (r) => plan(r),
    outputRemoteSale: remoteSales.add,
  );

  // Stufe 4b-2a, Task 6: ein dritter Runner, der dazu die Aufträge zum Beleg
  // ausführt.

  /// Die Bons, für die [receiptRunner] nach der Transaktion "Bon drucken"
  /// gerufen hat.
  final remotePrints = <Receipt>[];

  /// Die Bons, für die [receiptRunner] nach der Transaktion "Code gezeigt"
  /// gemeldet hat.
  final remoteShownIds = <String>[];

  /// Die Bons, die der Server schon hat (für `receiptSent`).
  final sentReceipts = <String>{};

  /// Wie [payRunner], dazu mit [remotePrints], [remoteShownIds] und
  /// [sentReceipts]. Eine eigene Warteschlange: ein Test nimmt nur einen.
  late final CommandRunner receiptRunner = CommandRunner(
    db: shop.db,
    orders: orders,
    settings: settings,
    catalog: shop.catalogRepo,
    soldOut: soldOut,
    staff: shop.staffRepo,
    slips: slips,
    handhelds: handhelds,
    clock: shop.clock,
    menuStamp: (_) => stamp,
    printKitchen: (orderId, seq) => kitchen.add((orderId, seq)),
    printSlip: slipPrints.add,
    printInterim: (orderId, staff, handheldId) =>
        interims.add((orderId, staff.id, handheldId)),
    receipts: payReceipts,
    countingDrawer: () => counting,
    receiptPlan: (r) => plan(r),
    outputRemoteSale: remoteSales.add,
    printRemote: remotePrints.add,
    remoteShown: remoteShownIds.add,
    receiptSent: (id) async => sentReceipts.contains(id),
  );

  /// Die Attrappe der Signatur nach [startSignature].
  final FakeSignatureUnit fake = FakeSignatureUnit();

  /// Startet die Signatur direkt in der Datenbank wie `RksvRig.startLive`
  /// (Kette 1 `live`, Kassen-Kennung `LIVETEST01`, Zertifikat der Attrappe
  /// [fake], AES-Schlüssel aus den Bytes 0 bis 31, ohne Startbeleg) und setzt
  /// [payReceipts] auf Bons mit diesem Journal; [seed] zieht die Schlüssel
  /// der Seiten. Vor dem ersten Zugriff auf [payRunner] rufen.
  Future<ReceiptRepository> startSignature({int seed = 7}) async {
    final db = shop.db;
    final info = await fake.info();
    await db
        .into(db.rksvCertificateRows)
        .insert(
          RksvCertificateRowsCompanion.insert(
            serialHex: info.serialHex,
            certificate: info.certificateDer,
          ),
        );
    final secrets = MemoryRksvSecrets();
    await secrets.writeAesKey(
      1,
      Uint8List.fromList(List.generate(32, (i) => i)),
    );
    await db
        .into(db.rksvChainRows)
        .insert(
          RksvChainRowsCompanion.insert(
            chain: const Value(1),
            mode: 'live',
            cashBoxId: 'LIVETEST01',
            zdaId: 'AT100',
            certSerial: info.serialHex,
            startedAt: shop.clock.now(),
          ),
        );
    await (db.update(db.rksvStateRows)..where((t) => t.id.equals(1))).write(
      const RksvStateRowsCompanion(mode: Value('live'), chain: Value(1)),
    );
    final journal = RksvJournal(db, secrets, (_) async => fake, shop.clock);
    return payReceipts = ReceiptRepository(
      db,
      shop.clock,
      shop.days,
      journal: journal,
      random: Random(seed),
    );
  }

  Staff get anna => shop.anna;
  Staff get chef => shop.chef;

  /// Restaurant, Küche druckt; [access] und [chefOnly] wie angegeben.
  static Future<RunnerRig> open({
    TableAccess access = TableAccess.all,
    bool chefOnly = false,
  }) async {
    final shop = await TestShop.open();
    final ben = await shop.staffRepo.create(
      name: 'Ben',
      pin: '3333',
      role: StaffRole.staff,
    );
    final rig = RunnerRig._(shop, ben);
    await rig.configure(
      (s) => s.copyWith(
        registerKind: RegisterKind.restaurant,
        kitchenMode: KitchenMode.kitchenPrinter,
        tableAccess: access,
        orderCancelChefOnly: chefOnly,
      ),
    );
    return rig;
  }

  Future<void> configure(
    RegisterSettings Function(RegisterSettings) change,
  ) async => settings.save(change(await settings.current()));

  Future<void> close() => shop.close();

  Future<int> count(String table) async =>
      (await shop.db.customSelect('SELECT COUNT(*) AS c FROM $table').getSingle())
          .read<int>('c');

  /// Wie viele Zeilen die Tabellen der Bestellungen haben, zum Vergleich
  /// "nichts hat sich geändert".
  Future<List<int>> orderCounts() async => [
    for (final t in [
      'orders',
      'order_lines',
      'order_events',
      'kitchen_slips',
      'outbox',
    ])
      await count(t),
  ];
}
