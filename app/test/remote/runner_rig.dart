// Helfer für die Tests des CommandRunner (Stufe 4b-1, Task 2). Keine
// Erwartungen.

import 'package:kassa/core/app_language.dart' show KitchenMode, RegisterKind;
import 'package:kassa/data/handheld_repository.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/sold_out_repository.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/remote/command_runner.dart';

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
