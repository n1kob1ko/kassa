// Provider für Datenbank, Uhr und Repositories.

import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../core/app_info.dart';
import '../core/clock.dart';
import '../core/edition.dart';
import '../domain/business_plan.dart';
import '../domain/catalog.dart';
import '../domain/customer.dart';
import '../domain/day.dart';
import '../domain/device_role.dart';
import '../domain/menu_dictionary.dart';
import '../domain/order.dart';
import '../domain/receipt.dart';
import '../domain/staff.dart';
import '../domain/stock.dart';
import '../domain/stats.dart';
import '../rksv/rksv_providers.dart';
import '../rksv/rksv_state.dart';
import '../sync/server_api.dart';
import '../sync/server_changes.dart';
import '../sync/token_store.dart';
import 'card_payment_repository.dart';
import 'catalog_repository.dart';
import 'customer_repository.dart';
import 'database.dart';
import 'day_repository.dart';
import 'delivery_repository.dart';
import 'handheld_draft_repository.dart';
import 'handheld_payment_repository.dart';
import 'handheld_repository.dart';
import 'kitchen_slip_repository.dart';
import 'order_repository.dart';
import 'outbox_repository.dart';
import 'period_report_repository.dart';
import 'receipt_repository.dart';
import 'report_repository.dart';
import 'rksv_repository.dart';
import 'settings_repository.dart';
import 'settlement_repository.dart';
import 'sold_out_repository.dart';
import 'staff_repository.dart';
import 'stats_repository.dart';
import 'stock_repository.dart';
import 'sync_state_repository.dart';
import 'translation_repository.dart';
import 'voucher_repository.dart';

/// Öffnet die echte Datenbank. Tests ersetzen ihn durch
/// `KassaDatabase(NativeDatabase.memory())`.
final databaseProvider = Provider<KassaDatabase>((ref) {
  final db = KassaDatabase(driftDatabase(name: 'kassa'));
  ref.onDispose(db.close);
  return db;
});

final clockProvider = Provider<Clock>((ref) => const SystemClock());

final translationRepositoryProvider = Provider(
  (ref) => TranslationRepository(ref.watch(databaseProvider)),
);

/// Das Wörterbuch der Speisekarte, neu bei jeder Änderung.
final menuDictionaryProvider = StreamProvider<MenuDictionary>(
  (ref) => ref.watch(translationRepositoryProvider).watch(),
);

final catalogRepositoryProvider = Provider(
  (ref) => CatalogRepository(
    ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  ),
);

final staffRepositoryProvider = Provider(
  (ref) => StaffRepository(ref.watch(databaseProvider)),
);

/// Die Personen, die es am Tablet gibt, frisch gelesen, wenn jemand sie
/// braucht (das Blatt "Tisch übergeben").
final staffListProvider = FutureProvider.autoDispose<List<Staff>>(
  (ref) => ref.watch(staffRepositoryProvider).all(),
);

final settingsRepositoryProvider = Provider(
  (ref) => SettingsRepository(ref.watch(databaseProvider)),
);

/// Die Rolle des Geräts (Stufe 4b-1), neu bei jeder Änderung.
final deviceRoleProvider = StreamProvider<DeviceRole>(
  (ref) => ref.watch(settingsRepositoryProvider).watchDeviceRole(),
);

/// An der Kassa: die Handgeräte und die Antworten auf ihre Aufträge.
final handheldRepositoryProvider = Provider(
  (ref) =>
      HandheldRepository(ref.watch(databaseProvider), ref.watch(clockProvider)),
);

/// Am Handgerät: die Entwürfe je Ort.
final handheldDraftRepositoryProvider = Provider(
  (ref) => HandheldDraftRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
  ),
);

/// Am Handgerät: die abgeschickten Zahlungen bis "Fertig".
final handheldPaymentRepositoryProvider = Provider(
  (ref) => HandheldPaymentRepository(ref.watch(databaseProvider)),
);

final dayRepositoryProvider = Provider(
  (ref) => DayRepository(ref.watch(databaseProvider), ref.watch(clockProvider)),
);

/// Die Abrechnung je Person des offenen Geschäftstags (Stufe 4a).
final settlementRepositoryProvider = Provider(
  (ref) => SettlementRepository(ref.watch(databaseProvider)),
);

final receiptRepositoryProvider = Provider(
  (ref) => ReceiptRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
    ref.watch(dayRepositoryProvider),
    journal: ref.watch(rksvJournalProvider),
  ),
);

final orderRepositoryProvider = Provider(
  (ref) => OrderRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
    ref.watch(dayRepositoryProvider),
  ),
);

final kitchenSlipRepositoryProvider = Provider(
  (ref) => KitchenSlipRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
  ),
);

/// Die offenen Bestellungen als Kacheln: Tische nach Nummer, dann Theke.
final openOrdersProvider = StreamProvider<List<OrderSummary>>(
  (ref) => ref.watch(orderRepositoryProvider).watchOpen(),
);

/// Die Zettel für die Küche, die wartet oder gescheitert sind, aller
/// Bestellungen (siehe [KitchenSlipRepository.watchAllMissing]).
final missingKitchenSlipsProvider = StreamProvider<List<KitchenSlip>>(
  (ref) => ref.watch(kitchenSlipRepositoryProvider).watchAllMissing(),
);

/// Eine Bestellung, neu bei jeder Änderung; `null` ohne. Hört niemand mehr
/// zu, geht der Strom weg: Riverpod hielte ihn sonst nur an, und beim
/// nächsten Öffnen kämen die Stände dazwischen nach (etwa "zu Ende" vor
/// "wieder offen"), und die Bestellung am Bildschirm ginge gleich wieder zu.
final orderProvider = StreamProvider.autoDispose.family<Order?, String>(
  (ref, orderId) => ref.watch(orderRepositoryProvider).watch(orderId),
);

/// Die Bestellungen für den Reiter "Bestellungen" in "Bons"
/// ([OrderRepository.forBons]), neu nach jeder Änderung an den offenen
/// Bestellungen, an den Bons des Tages und am Kassentag.
final bonsOrdersProvider = FutureProvider.autoDispose<List<Order>>((ref) {
  ref.watch(openOrdersProvider);
  ref.watch(todayReceiptsProvider);
  ref.watch(openDayStreamProvider);
  return ref.watch(orderRepositoryProvider).forBons();
});

/// Das Protokoll einer Bestellung zum Lesen, neu bei jeder Änderung an ihr.
final orderLogProvider = FutureProvider.autoDispose
    .family<List<OrderLogEntry>, String>((ref, orderId) {
      ref.watch(orderProvider(orderId));
      ref.watch(todayReceiptsProvider);
      return ref.watch(orderRepositoryProvider).logOf(orderId);
    });

/// Wo die Stück eines Bons nach seinem Storno offen stehen
/// ([OrderRepository.placeAfterVoid]), neu bei jeder Änderung an den
/// offenen Bestellungen.
final placeAfterVoidProvider = FutureProvider.autoDispose
    .family<({OrderKind kind, int number, bool toCounter})?, String>((
      ref,
      receiptId,
    ) {
      ref.watch(openOrdersProvider);
      return ref.watch(orderRepositoryProvider).placeAfterVoid(receiptId);
    });

/// Ein Bon nach Kennung, neu nach jeder Änderung an den Bons des Tages;
/// `null` ohne.
final receiptByIdProvider = FutureProvider.autoDispose.family<Receipt?, String>(
  (ref, receiptId) {
    ref.watch(todayReceiptsProvider);
    return ref.watch(receiptRepositoryProvider).find(receiptId);
  },
);

final voucherRepositoryProvider = Provider<VoucherRepository>(
  (ref) => VoucherRepository(ref.watch(databaseProvider)),
);

final customerRepositoryProvider = Provider<CustomerRepository>(
  (ref) =>
      CustomerRepository(ref.watch(databaseProvider), ref.watch(clockProvider)),
);

/// Die letzte Fassung des Rechnungsempfängers eines Bons, `null` ohne.
final receiptRecipientProvider =
    StreamProvider.family<ReceiptRecipient?, String>(
      (ref, receiptId) =>
          ref.watch(customerRepositoryProvider).watchRecipient(receiptId),
    );

final deliveryRepositoryProvider = Provider(
  (ref) => DeliveryRepository(ref.watch(databaseProvider)),
);

/// Wie der Beleg eines Bons erteilt wurde (gedruckt, digital), neu nach
/// jedem Eintrag.
final receiptDeliveriesProvider = StreamProvider.autoDispose
    .family<List<ReceiptDelivery>, String>(
      (ref, receiptId) =>
          ref.watch(deliveryRepositoryProvider).watch(receiptId),
    );

/// Ob der Bon beim Server angekommen ist (sein Eintrag `receipt` ist aus
/// "noch zu senden" weg; ein abgelehnter zählt als nicht angekommen).
final receiptSentProvider = StreamProvider.autoDispose.family<bool, String>(
  (ref, receiptId) => ref
      .watch(outboxRepositoryProvider)
      .watchSent(kind: 'receipt', ref: receiptId),
);

final cardPaymentRepositoryProvider = Provider(
  (ref) => CardPaymentRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
  ),
);

final periodReportRepositoryProvider = Provider<PeriodReportRepository>(
  (ref) => PeriodReportRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
  ),
);

final statsRepositoryProvider = Provider(
  (ref) =>
      StatsRepository(ref.watch(databaseProvider), ref.watch(clockProvider)),
);

final syncStateRepositoryProvider = Provider(
  (ref) => SyncStateRepository(ref.watch(databaseProvider)),
);

/// Stand des Abgleichs mit dem Server als Strom.
final syncStateProvider = StreamProvider<SyncState>(
  (ref) => ref.watch(syncStateRepositoryProvider).watch(),
);

/// Das gespeicherte Angebot des Betriebs (`business.plan`), `null` ohne.
final storedPlanProvider = StreamProvider<BusinessPlan?>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.businessRows)..where((t) => t.id.equals(1)))
      .watchSingleOrNull()
      .map((r) => BusinessPlan.fromWire(r?.plan))
      .distinct();
});

/// Das Angebot, nach dem sich diese Kassa richtet: nur an einer gekoppelten
/// Kassa (nicht an einem Handgerät, das folgt seiner Kassa). Sonst `null`,
/// und alles bleibt wie in 1.17.0: der Chef wählt die Art der Kassa selbst.
///
/// Die Imbisskasse (1.23.0) folgt immer dem Angebot Imbiss, auch ohne
/// Kopplung: so stellt `planGuardProvider` sie zurück auf Imbiss.
final planProvider = Provider<BusinessPlan?>((ref) {
  if (ref.watch(editionProvider).imbissOnly) return BusinessPlan.imbiss;
  final paired = ref.watch(
    syncStateProvider.select((s) => s.value?.paired ?? false),
  );
  if (!paired) return null;
  if (ref.watch(deviceRoleProvider).value != DeviceRole.register) return null;
  return ref.watch(storedPlanProvider).value;
});

/// Android-Version und Gerätemodell dieses Tablets. `main` liest sie beim
/// Start und setzt sie ein; ohne sie bleiben beide leer.
class DeviceInfo {
  const DeviceInfo({this.androidVersion, this.model});

  final String? androidVersion;
  final String? model;
}

final deviceInfoProvider = Provider<DeviceInfo>((ref) => const DeviceInfo());

/// Schreibt Fehlerberichte und Berichte von "Geräte testen".
final reportRepositoryProvider = Provider((ref) {
  final info = ref.watch(deviceInfoProvider);
  return ReportRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
    appVersion: appVersion,
    androidVersion: info.androidVersion,
    deviceModel: info.model,
  );
});

final outboxRepositoryProvider = Provider(
  (ref) => OutboxRepository(ref.watch(databaseProvider)),
);

/// Wie viele Einträge noch zu senden sind und wie viele abgelehnt wurden.
final outboxCountsProvider = StreamProvider<OutboxCounts>(
  (ref) => ref.watch(outboxRepositoryProvider).watchCounts(),
);

final rksvRepositoryProvider = Provider(
  (ref) => RksvRepository(ref.watch(databaseProvider)),
);

/// Stand der Signatur als Strom.
final rksvStateProvider = StreamProvider<RksvState>(
  (ref) => ref.watch(rksvRepositoryProvider).watch(),
);

/// Ob es eine beendete Kette der Signatur gibt, als Strom.
final rksvHasEndedChainProvider = StreamProvider<bool>(
  (ref) => ref.watch(rksvRepositoryProvider).watchHasEndedChain(),
);

/// Der Geräte-Schlüssel im geschützten Speicher. Tests setzen
/// `MemoryTokenStore` ein.
final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// Zugang zum Server unter [serverUrl]. Nur sinnvoll, wenn [hasServer] gilt.
/// Die Adresse des Servers, aus der die Adresse der Seite eines Bons
/// entsteht ([receiptPageUrl]). Tests setzen eine erfundene ein.
final serverUrlProvider = Provider<String>((ref) => serverUrl);

final serverApiProvider = Provider(
  (ref) => ServerApi(
    baseUrl: serverUrl,
    client: ref.watch(httpClientProvider),
    appVersion: appVersion,
  ),
);

final serverChangesProvider = Provider(
  (ref) => ServerChanges(
    ref.watch(databaseProvider),
    onNewVouchers: () => ref.read(voucherArrivalsProvider.notifier).bump(),
  ),
);

/// Zählt hoch, sobald der Abgleich einen Gutschein oder eine Bewegung
/// gebracht hat, die das Tablet noch nicht kannte. Der offene Bon hört darauf
/// und liest das Guthaben seiner gewählten Gutscheine neu.
final voucherArrivalsProvider = NotifierProvider<VoucherArrivals, int>(
  VoucherArrivals.new,
);

class VoucherArrivals extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

/// Die eingespielte Speisekarte, `null` solange keine da ist.
final catalogProvider = FutureProvider<Catalog?>(
  (ref) => ref.watch(catalogRepositoryProvider).current(),
);

/// Die Einrichtung ist fertig, wenn es eine Speisekarte und mindestens einen
/// Chef gibt. Ohne Chef gäbe es keinen Abschluss und keine Einstellungen.
/// Ein Chef vom Server kommt mit dem Abgleich, der `catalogProvider` neu
/// laden lässt: der Bildschirm schaltet von selbst weiter.
final setupCompleteProvider = FutureProvider<bool>((ref) async {
  final catalog = await ref.watch(catalogProvider.future);
  if (catalog == null) return false;
  final staff = await ref.read(staffRepositoryProvider).all();
  return staff.any((s) => s.isChef);
});

/// Ausverkauft (Stufe 3a): die gesperrten Artikel von heute.
final soldOutRepositoryProvider = Provider(
  (ref) =>
      SoldOutRepository(ref.watch(databaseProvider), ref.watch(clockProvider)),
);

/// Die Kennungen der gesperrten Artikel als Strom.
final soldOutProvider = StreamProvider<Set<String>>(
  (ref) => ref.watch(soldOutRepositoryProvider).watch(),
);

/// Wie viele gesperrte Artikel es in der Speisekarte noch gibt; folgt der
/// Sperre und der Speisekarte (für den Satz im Abschluss).
final soldOutCountProvider = FutureProvider.autoDispose<int>((ref) async {
  ref.watch(soldOutProvider);
  ref.watch(catalogStreamProvider);
  return ref.read(soldOutRepositoryProvider).countInCatalog();
});

/// Die Speisekarte als Strom: ändert sich ein Artikel (zum Beispiel "im
/// Verkauf"), sieht es die Kassa sofort.
final catalogStreamProvider = StreamProvider<Catalog?>(
  (ref) => ref.watch(catalogRepositoryProvider).watch(),
);

/// Alle offenen Kartenzahlungen (gestartet und unklar), die älteste zuerst.
final pendingCardPaymentsProvider = StreamProvider<List<PendingCardPayment>>(
  (ref) => ref.watch(cardPaymentRepositoryProvider).watchPending(),
);

/// Die Einstellungen der Kassa als Strom.
final settingsStreamProvider = StreamProvider<RegisterSettings>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(),
);

/// Der offene Geschäftstag als Strom, `null` ohne offenen Tag.
final openDayStreamProvider = StreamProvider<BusinessDay?>(
  (ref) => ref.watch(dayRepositoryProvider).watchOpenDay(),
);

/// Die Bons des offenen Tages, nach Nummer aufsteigend. Ohne offenen Tag leer.
/// Folgt jedem Verkauf und jedem Storno.
final todayReceiptsProvider = StreamProvider<List<Receipt>>((ref) {
  final dayId = ref.watch(openDayStreamProvider.select((d) => d.value?.id));
  if (dayId == null) return Stream.value(const <Receipt>[]);
  return ref.watch(receiptRepositoryProvider).watchDay(dayId);
});

/// Die Bons eines bestimmten Tages (Bereich Bons, "Tag wählen"), nach
/// Nummer aufsteigend.
final dayReceiptsProvider = StreamProvider.autoDispose
    .family<List<Receipt>, String>(
      (ref, dayId) => ref.watch(receiptRepositoryProvider).watchDay(dayId),
    );

/// Die Zahlen der Übersicht für einen Zeitraum. Wird verworfen, sobald der
/// Bereich nicht mehr angezeigt wird: beim nächsten Öffnen sind die Zahlen neu.
final overviewProvider = FutureProvider.autoDispose
    .family<Overview, StatsRange>(
      (ref, range) => ref.watch(statsRepositoryProvider).overview(range),
    );

/// Die Zahlen des Abschlusses: der offene Tag, sonst der zuletzt
/// abgeschlossene, `null`, solange es noch gar keinen Tag gab. Wird verworfen,
/// sobald der Bereich nicht mehr angezeigt wird, und nach jedem Schreiben dort
/// neu geholt.
final closeSummaryProvider = FutureProvider.autoDispose<DaySummary?>((
  ref,
) async {
  final days = ref.watch(dayRepositoryProvider);
  return await days.summary() ?? await days.lastClosedSummary();
});

/// Wahr, wenn der offene Tag an einem früheren Kalendertag begann als heute:
/// der Abschluss wurde vergessen. Folgt dem offenen Tag, fällt also mit dem
/// Abschluss weg. Die Uhr allein löst keine Neuberechnung aus: wer das Ergebnis
/// anzeigt, holt es mit `ref.invalidate` neu (die Kopfleiste tut das, wenn die
/// App in den Vordergrund kommt und jede Minute).
final forgottenCloseProvider = Provider.autoDispose<bool>((ref) {
  final open = ref.watch(openDayStreamProvider).value;
  return isForgottenClose(open, ref.watch(clockProvider).now());
});

/// Wie es um die Frage nach der Erlaubnis für den Drucker (USB, Bluetooth)
/// steht. Es gilt für den ganzen Bereich "Kassa", nicht für einen
/// Bildschirm: Im Restaurant entsteht der Kassenbildschirm bei jeder
/// Bestellung neu, und jeder neue hätte nach einer Ablehnung wieder gefragt.
/// Wer in den Bereich "Kassa" wechselt, löscht die Ablehnung (R26, wie in
/// 1.13.0 im Imbiss).
class PrinterAsk {
  /// Eine Frage läuft gerade.
  bool asking = false;

  /// Wann die letzte Frage abgelehnt wurde; null: nie, oder seither haben die
  /// Einstellungen des Druckers oder "Geräte testen" gesagt, dass es wieder
  /// gefragt werden darf ([forget]).
  DateTime? refusedAt;

  /// Die Ablehnung gilt nicht mehr: Wer die Drucker-Einstellungen oder
  /// "Geräte testen" öffnet, kümmert sich um den Drucker; wer in den Bereich
  /// "Kassa" wechselt, bekommt eine neue Kassa wie in 1.13.0.
  void forget() => refusedAt = null;
}

final printerAskProvider = Provider<PrinterAsk>((ref) => PrinterAsk());

/// Der Raum, den die Übersicht "Tische" gerade zeigt (Schlüssel aus
/// `roomKeys`), nur im Speicher: nach einem Neustart ist es der erste.
/// `null` heißt: der erste Raum.
final selectedRoomProvider = NotifierProvider<SelectedRoom, String?>(
  SelectedRoom.new,
);

class SelectedRoom extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String key) => state = key;
}

/// Lager der Imbisskasse (1.23.0).
final stockRepositoryProvider = Provider(
  (ref) =>
      StockRepository(ref.watch(databaseProvider), ref.watch(clockProvider)),
);

/// Die Waren mit Bestand als Strom.
final stockLevelsProvider = StreamProvider<List<StockLevel>>(
  (ref) => ref.watch(stockRepositoryProvider).watchLevels(),
);

/// Alle Rezept-Zeilen als Strom.
final stockRecipesProvider = StreamProvider<List<RecipeLine>>(
  (ref) => ref.watch(stockRepositoryProvider).watchRecipes(),
);

/// Wie viele Waren auf der Liste "Nachkaufen" stehen (die Zahl am Reiter).
/// 0 in einer Ausgabe ohne Lager.
final shoppingCountProvider = Provider<int>((ref) {
  if (!ref.watch(editionProvider).hasStock) return 0;
  final levels = ref.watch(stockLevelsProvider).value ?? const [];
  return levels.where((l) => l.onShoppingList).length;
});
