import 'dart:convert';
import 'dart:io';
import 'package:bakul_desktop/config/api_config.dart';
import 'package:bakul_desktop/main.dart';
import 'package:bakul_desktop/models/api_dtos.dart';
import 'package:bakul_desktop/models/pos_models.dart';
import 'package:bakul_desktop/models/shortcut_config.dart';
import 'package:bakul_desktop/repositories/api_pos_repository.dart';
import 'package:bakul_desktop/repositories/mock_pos_repository.dart';
import 'package:bakul_desktop/services/api_client.dart';
import 'package:bakul_desktop/services/api_exception.dart';
import 'package:bakul_desktop/services/daily_report_exporter.dart';
import 'package:bakul_desktop/services/local_storage.dart';
import 'package:bakul_desktop/services/printer_service.dart';
import 'package:bakul_desktop/services/product_image_cache_service.dart';
import 'package:bakul_desktop/screens/login_screen.dart';
import 'package:bakul_desktop/state/pos_controller.dart';
import 'package:bakul_desktop/widgets/modals/customer_picker_modal.dart';
import 'package:bakul_desktop/widgets/modals/payment_modal.dart';
import 'package:bakul_desktop/widgets/modals/product_form_modal.dart';
import 'package:bakul_desktop/widgets/modals/shift_modal.dart';
import 'package:bakul_desktop/widgets/modals/weight_modal.dart';
import 'package:bakul_desktop/widgets/product_avatar.dart';
import 'package:bakul_desktop/widgets/product_card.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  _FakeHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(
  Map<String, dynamic> body, {
  int statusCode = 200,
  Map<String, List<String>>? headers,
}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      ...?headers,
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('OpenAPI DTOs & Payload Mapping', () {
    test('BarangDto handles nullable harga_beli and timbang:true per-kg pricing + gram stock', () {
      final dto = BarangDto.fromJson({
        'id': 12,
        'barcode': '8990000000012',
        'nama': 'Tomat Merah Segar',
        'gambar_url': null,
        'satuan_besar': 'kg',
        'satuan_kecil': 'gram',
        'jumlah_per_satuan_besar': 1000,
        'kadaluarsa': false,
        'timbang': true,
        'harga_grosir': 12000,
        'harga_ritel': 14000, // Backend new contract: timbang=true => harga_ritel is per kg!
        'stok_minimum': 4000,
        'aktif': true,
        'stok': 12500, // 12.5 kg in grams
      });

      expect(dto.hargaBeli, isNull);
      expect(dto.timbang, isTrue);
      expect(dto.isWeightedProduct, isTrue);

      final product = dto.toProduct();
      expect(product.isWeighted, isTrue);
      expect(product.unit, 'kg');
      expect(product.price, 14000);
      expect(product.stock, 12.5);
      expect(product.minStock, 4.0);
      expect(product.weightUnitFactor, 1000);

      final item = CartItem(
        productId: product.id,
        name: product.name,
        category: product.category,
        image: '',
        saleType: SaleType.weight,
        unit: 'kg',
        price: product.price,
        qty: 0.75,
        subtotal: 10500,
        weightUnitFactor: product.weightUnitFactor,
      );
      expect(item.apiQuantity, 750);
    });

    test('AkunDto parses role.tipe_lokasi and bound lokasi for kios cashiers', () {
      final akun = AkunDto.fromJson({
        'id': 3,
        'nama': 'Petugas Kasir',
        'email': 'kasir@bakul.test',
        'role': {'id': 4, 'nama': 'Kasir', 'tipe_lokasi': 'kios'},
        'lokasi': {'id': 3, 'nama': 'Kios Pasar', 'tipe': 'kios'},
        'permission': ['penjualan.ritel', 'permintaan.buat', 'biaya.tambah'],
      });
      final user = akun.toEmployeeUser();
      expect(user.isBoundToLocation, isTrue);
      expect(user.requiresOpenShift, isTrue);
      expect(user.boundLocationId, '3');
      expect(user.boundLocationName, 'Kios Pasar');
      expect(user.hasPermission('biaya.tambah'), isTrue);
    });

    test('TransactionRecord builds strict OpenAPI POST /penjualan payload', () {
      final trx = TransactionRecord(
        id: 'OFF-0001',
        localId: 'OFF-20261222-1',
        syncStatus: TransactionSyncStatus.pending,
        timestamp: DateTime(2026, 12, 22, 10, 0),
        kiosId: '3',
        kiosName: 'Kios Pasar',
        cashierId: '5',
        cashierName: 'Petugas Kasir',
        customerId: '2',
        customerName: 'Ibu Sari',
        note: 'Bungkus terpisah',
        items: const [
          CartItem(
            productId: '7',
            name: 'Minyak Goreng 1L',
            category: 'sembako',
            image: '',
            saleType: SaleType.unit,
            unit: 'botol',
            price: 18500,
            qty: 2,
            subtotal: 37000,
          ),
        ],
        subtotal: 37000,
        discountAmount: 2000,
        total: 35000,
        paymentMethodId: '2',
        paymentMethodName: 'Transfer Bank',
        isCashPayment: false,
        paidAmount: 50000, // Non-cash must clamp to exact total = 35000
        changeAmount: 0,
        reference: 'REF-991',
      );

      final payload = trx.toPenjualanApiPayload();
      expect(payload['tipe'], 'ritel');
      expect(payload['id_lokasi'], 3);
      expect(payload['id_customer'], 2);
      expect(payload['diskon'], 2000);
      expect(payload['catatan'], 'Bungkus terpisah');
      expect(payload['items'], [
        {'id_barang': 7, 'jumlah': 2},
      ]);
      expect(payload['pembayaran'], {
        'id_metode_pembayaran': 2,
        'uang_diterima': 35000,
        'catatan': 'REF-991',
      });
    });
  });

  group('ApiClient HTTP Contract & Pagination', () {
    test('login parses Akun permissions, attaches Bearer token, and loops paginated /barang', () async {
      final dio = Dio();
      final seenHeaders = <Map<String, dynamic>>[];

      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        seenHeaders.add(Map<String, dynamic>.from(options.headers));
        if (options.path.endsWith('/auth/login')) {
          return _jsonResponse({
            'data': {
              'token': 'sanctum-token-123',
              'berlaku_sampai': '2026-12-23T06:00:00+07:00',
              'user': {
                'id': 3,
                'nama': 'Petugas Kasir',
                'email': 'kasir@bakul.test',
                'role': {'id': 4, 'nama': 'Kasir'},
                'permission': ['penjualan.ritel', 'penjualan.lihat', 'laporan.kasir'],
              },
            },
          });
        }
        if (options.path.endsWith('/barang')) {
          final page = options.queryParameters['page'] ?? 1;
          return _jsonResponse({
            'data': [
              {
                'id': page,
                'barcode': '899000000000$page',
                'nama': 'Produk Halaman $page',
                'gambar_url': null,
                'satuan_besar': 'dus',
                'satuan_kecil': 'pcs',
                'jumlah_per_satuan_besar': 12,
                'kadaluarsa': false,
                'harga_grosir': 50000,
                'harga_ritel': 5000,
                'stok_minimum': 10,
                'aktif': true,
                'stok': 25,
              },
            ],
            'links': {'first': null, 'last': null, 'prev': null, 'next': null},
            'meta': {
              'current_page': page,
              'last_page': 2,
              'per_page': 200,
              'total': 2,
            },
          });
        }
        return _jsonResponse({'message': 'Not found'}, statusCode: 404);
      });

      final client = ApiClient(dio: dio);
      final login = await client.login(email: 'kasir@bakul.test', password: 'password');
      expect(login.token, 'sanctum-token-123');
      expect(login.user.canAccessPos, isTrue);

      client.setToken(login.token);
      final items = await client.fetchAllBarang(lokasiId: 3);
      expect(items.length, 2);
      expect(items[0].nama, 'Produk Halaman 1');
      expect(items[1].nama, 'Produk Halaman 2');
      expect(seenHeaders.last['Authorization'], 'Bearer sanctum-token-123');
    });

    test('triggers onUnauthorized on 401 and parses 422 field errors', () async {
      final dio = Dio();
      var unauthorizedCalled = false;

      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        if (options.path.endsWith('/auth/me')) {
          return _jsonResponse({'message': 'Unauthenticated.'}, statusCode: 401);
        }
        if (options.path.endsWith('/penjualan')) {
          return _jsonResponse(
            {
              'message': 'Stok tidak mencukupi.',
              'errors': {
                'items.0.jumlah': ['Stok barang di kios kurang dari permintaan.'],
              },
            },
            statusCode: 422,
          );
        }
        return _jsonResponse({'message': 'ok'});
      });

      final client = ApiClient(
        dio: dio,
        onUnauthorized: () => unauthorizedCalled = true,
      );
      client.setToken('expired-token');

      await expectLater(client.me(), throwsA(isA<ApiException>()));
      expect(unauthorizedCalled, isTrue);

      try {
        await client.createPenjualan({'tipe': 'ritel'});
        fail('Expected ApiException');
      } on ApiException catch (e) {
        expect(e.isValidationError, isTrue);
        expect(e.isRetryable, isFalse);
        expect(e.detailedMessage, 'Stok barang di kios kurang dari permintaan.');
      }
    });
  });

  group('DiskLocalStorage Atomic Persistence', () {
    test('persists and reloads master cache, session, settings, and pending queue', () async {
      SharedPreferences.setMockInitialValues({});
      final tempDir = Directory.systemTemp.createTempSync('bakul_pos_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final storage = DiskLocalStorage(customDirectory: tempDir);
      await storage.init();

      await storage.saveServerUrl('http://192.168.1.50:8080/api/v1/');
      await storage.saveMasterRefreshMinutes(10);
      final now = DateTime(2026, 12, 22, 18, 0);
      await storage.saveLastMasterRefreshAt(now);

      const kios = KiosLocation(
        id: '3',
        code: 'KIOS-03',
        name: 'Kios Pasar',
        address: 'Blok A',
        phone: '-',
      );
      await storage.saveKiosList([kios]);
      await storage.saveProductsForKios('3', const [
        Product(
          id: '10',
          sku: 'BRG-010',
          barcode: '89900010',
          plu: '00010',
          name: 'Bayam Segar',
          category: 'sayur',
          saleType: SaleType.unit,
          unit: 'ikat',
          price: 3500,
          stock: 20,
        ),
      ]);
      await storage.savePendingTransactions([
        TransactionRecord(
          id: 'OFF-0001',
          localId: 'OFF-LOC-1',
          syncStatus: TransactionSyncStatus.pending,
          timestamp: now,
          kiosId: '3',
          kiosName: 'Kios Pasar',
          cashierName: 'Kasir',
          customerName: 'Pelanggan Umum',
          items: const [],
          subtotal: 7000,
          discountAmount: 0,
          total: 7000,
          paidAmount: 10000,
          changeAmount: 3000,
        ),
      ]);

      // Reload with a fresh DiskLocalStorage instance pointing to same folder
      final storage2 = DiskLocalStorage(customDirectory: tempDir);
      await storage2.init();

      expect(await storage2.loadServerUrl(), 'http://192.168.1.50:8080/api/v1');
      expect(await storage2.loadMasterRefreshMinutes(), 10);
      expect(await storage2.loadLastMasterRefreshAt(), now);
      expect((await storage2.loadKiosList()).first.name, 'Kios Pasar');
      expect((await storage2.loadProductsForKios('3')).first.name, 'Bayam Segar');
      final pending = await storage2.loadPendingTransactions();
      expect(pending.length, 1);
      expect(pending.first.localId, 'OFF-LOC-1');
      expect(pending.first.syncStatus, TransactionSyncStatus.pending);
    });
  });

  group('Offline-First Async Checkout & Background Sync Engine', () {
    test('queues customer + transactions offline, then syncs FIFO and refreshes master when back online', () async {
      final repo = MockPosRepository();
      final storage = MemoryLocalStorage();
      final controller = PosController.demo(repository: repo, storage: storage);
      addTearDown(controller.dispose);

      // Login & select Kios
      final loginRes = await controller.loginAsync(username: 'kasir', password: '123');
      expect(loginRes.success, isTrue);
      await controller.selectKios(controller.kiosList.first);

      final initialStock = controller.products.first.stock;
      final firstProduct = controller.products.first;

      // Go OFFLINE
      controller.setConnectionStatus(ConnectionStatus.offline);
      expect(controller.isOffline, isTrue);

      // 1. Add a brand new customer while OFFLINE
      final offlineCustomer = await controller.saveCustomerAsync(
        name: 'Warung Offline Baru',
        phone: '081299990000',
      );
      expect(offlineCustomer.isPendingSync, isTrue);
      expect(offlineCustomer.id.startsWith('local-cust-'), isTrue);

      // 2. Complete Sale #1 (with offline customer) while OFFLINE
      controller.addProductToCart(firstProduct, qty: 2);
      final sale1 = controller.completeSale(
        method: controller.paymentMethods.first,
        paidAmount: 20000,
      );
      expect(sale1, isNotNull);
      expect(sale1!.syncStatus, TransactionSyncStatus.pending);

      // 3. Complete Sale #2 while OFFLINE
      controller.addProductToCart(firstProduct, qty: 1);
      final sale2 = controller.completeSale(
        method: controller.paymentMethods.first,
        paidAmount: 10000,
      );
      expect(sale2, isNotNull);

      // Wait a microtask for enqueue persistence
      await Future<void>.delayed(const Duration(milliseconds: 30));

      // Verify both are persisted in local pending queue & local stock was optimistically deducted by 3
      expect(controller.pendingTransactionCount, 2);
      expect((await storage.loadPendingTransactions()).length, 2);
      expect(controller.findProduct(firstProduct.id)!.stock, initialStock - 3);
      expect(repo.submitSaleCallCount, 0);

      // Come BACK ONLINE -> auto-sync flushes customer first, remaps customerId, then flushes sales FIFO!
      controller.setConnectionStatus(ConnectionStatus.online);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(controller.pendingTransactionCount, 0);
      expect(controller.failedTransactionCount, 0);
      expect((await storage.loadPendingTransactions()).isEmpty, isTrue);
      expect(repo.submitSaleCallCount, 2);
      // Master data was refreshed after syncing transactions
      expect(repo.fetchMasterCallCount, greaterThanOrEqualTo(1));

      // Customer was synced with a non-local server ID
      final syncedCust = controller.customers
          .firstWhere((c) => c.name == 'Warung Offline Baru');
      expect(syncedCust.isPendingSync, isFalse);
      expect(syncedCust.id.startsWith('local-cust-'), isFalse);
    });

    test('isolates 422 failed transaction without blocking subsequent queued transactions and supports retry', () async {
      final repo = MockPosRepository();
      final storage = MemoryLocalStorage();
      final controller = PosController.demo(repository: repo, storage: storage);
      addTearDown(controller.dispose);

      await controller.loginAsync(username: 'kasir', password: '123');
      await controller.selectKios(controller.kiosList.first);
      final prod = controller.products.first;

      // Queue 2 transactions offline
      controller.setConnectionStatus(ConnectionStatus.offline);
      controller.addProductToCart(prod, qty: 1);
      final tx1 = controller.completeSale(
        method: controller.paymentMethods.first,
        paidAmount: 10000,
      )!;
      controller.addProductToCart(prod, qty: 1);
      controller.completeSale(
        method: controller.paymentMethods.first,
        paidAmount: 10000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(controller.pendingTransactionCount, 2);

      // Inject a 422 error for the FIRST sale only
      repo.nextSaleError = const ApiException(
        statusCode: 422,
        message: 'Stok tidak mencukupi di server.',
      );

      // Come online and sync
      controller.setConnectionStatus(ConnectionStatus.online);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      // Sale #1 failed (422), Sale #2 succeeded cleanly!
      expect(controller.failedTransactionCount, 1);
      expect(controller.pendingTransactionCount, 0);
      expect(controller.pendingTransactions.first.syncStatus, TransactionSyncStatus.failed);
      expect(
        controller.pendingTransactions.first.syncError,
        'Stok tidak mencukupi di server.',
      );

      // Retry the failed transaction -> succeeds now!
      await controller.retryFailedTransaction(tx1.localId!);
      expect(controller.failedTransactionCount, 0);
      expect(controller.totalUnsyncedCount, 0);
    });

    test('master data refresh interval persists and updates schedule', () async {
      final repo = MockPosRepository();
      final storage = MemoryLocalStorage();
      final controller = PosController.demo(repository: repo, storage: storage);
      addTearDown(controller.dispose);

      await controller.loginAsync(username: 'kasir', password: '123');
      await controller.selectKios(controller.kiosList.first);

      await controller.setMasterRefreshMinutes(15);
      expect(controller.masterRefreshMinutes, 15);
      expect(await storage.loadMasterRefreshMinutes(), 15);

      await controller.refreshMasterDataNow();
      expect(controller.lastMasterRefreshAt, isNotNull);
      expect(controller.nextScheduledRefreshAt, isNotNull);
      expect(
        controller.nextScheduledRefreshAt!
            .difference(controller.lastMasterRefreshAt!)
            .inMinutes,
        15,
      );
    });
  });

  group('Point B Backend Workflows (Shift, Permintaan, Gudang, Opname, Retur/Batal, Biaya, Hapus Customer)', () {
    test('DTOs parse Shift, Permintaan, Opname, Biaya, and Penjualan batal/retur payloads', () {
      final shiftDto = ShiftDto.fromJson({
        'id': 11,
        'user': {'id': 3, 'nama': 'Kasir A'},
        'lokasi': {'id': 3, 'nama': 'Kios Pasar', 'tipe': 'kios'},
        'dibuka_at': '2026-12-23T08:00:00+07:00',
        'modal_awal': 200000,
        'ditutup_at': '2026-12-23T16:00:00+07:00',
        'user_tutup': {'id': 3, 'nama': 'Kasir A'},
        'uang_seharusnya': 550000,
        'uang_fisik': 545000,
        'selisih': -5000,
        'catatan': 'Selisih receh',
        'rekap': {
          'per_metode': [
            {
              'metode': {'id': 1, 'nama': 'Tunai', 'jenis': 'tunai'},
              'masuk': 400000,
              'keluar': 20000,
            },
          ],
          'jumlah_transaksi': 14,
          'tunai_masuk': 400000,
          'tunai_keluar': 20000,
          'biaya_tunai': 30000,
          'uang_seharusnya': 550000,
        },
      });
      final shift = shiftDto.toShiftRecord();
      expect(shift.isOpen, isFalse);
      expect(shift.difference, -5000);
      expect(shift.recap?.cashExpenses, 30000);

      final permDto = PermintaanDto.fromJson({
        'id': 7,
        'no_permintaan': 'PRM-20261223-00007',
        'ref': 'REQ-LOCAL-7',
        'status': 'dikirim',
        'lokasi': {'id': 3, 'nama': 'Kios Pasar', 'tipe': 'kios'},
        'gudang': {'id': 1, 'nama': 'Gudang Utama', 'tipe': 'gudang'},
        'user': {'id': 3, 'nama': 'Kasir A'},
        'diajukan_at': '2026-12-23T09:00:00+07:00',
        'mutasi': {'id': 4, 'no_mutasi': 'MTS-20261223-00004'},
        'detail': [
          {
            'id': 1,
            'barang': {
              'id': 12,
              'barcode': '89900012',
              'nama': 'Tomat Merah',
              'satuan_besar': 'kg',
              'satuan_kecil': 'gram',
              'jumlah_per_satuan_besar': 1000,
              'timbang': true,
            },
            'satuan': 'kecil',
            'nama_satuan': 'gram',
            'jumlah': 5000,
            'jumlah_kecil': 5000,
            'jumlah_dikirim': 5000,
            'catatan': null,
          },
        ],
      });
      final req = permDto.toWarehouseRequest();
      expect(req.status, RequestStatus.received);
      expect(req.mutasiNo, 'MTS-20261223-00004');
      expect(req.items.first.qty, 5.0);
      expect(req.items.first.unit, 'kg');

      final opnameDto = OpnameDto.fromJson({
        'id': 5,
        'no_opname': 'OPN-20261223-00005',
        'tanggal': '2026-12-23T10:00:00+07:00',
        'lokasi': {'id': 3, 'nama': 'Kios Pasar', 'tipe': 'kios'},
        'user': {'id': 1, 'nama': 'Admin'},
        'catatan': 'Cek rutin',
        'nilai_selisih': -14000,
        'detail': [
          {
            'id': 1,
            'barang': {
              'id': 12,
              'barcode': '89900012',
              'nama': 'Tomat Merah',
              'satuan_besar': 'kg',
              'satuan_kecil': 'gram',
              'jumlah_per_satuan_besar': 1000,
              'timbang': true,
            },
            'tanggal_kadaluarsa': null,
            'stok_sistem': 5000,
            'stok_fisik': 4000,
            'selisih': -1000,
            'alasan': 'rusak',
            'nilai': -14000,
          },
        ],
      });
      final opn = opnameDto.toDomain();
      expect(opn.noOpname, 'OPN-20261223-00005');
      expect(opn.details.first.reason, OpnameReason.rusak);

      final biayaDto = BiayaDto.fromJson({
        'id': 9,
        'tanggal': '2026-12-23',
        'kategori': {'id': 2, 'nama': 'Plastik & Kemasan'},
        'lokasi': {'id': 3, 'nama': 'Kios Pasar', 'tipe': 'kios'},
        'jumlah': 25000,
        'keterangan': 'Beli kresek',
        'metode': {'id': 1, 'nama': 'Tunai', 'jenis': 'tunai'},
        'dari_laci': true,
        'user': {'id': 3, 'nama': 'Kasir A'},
        'dicatat_at': '2026-12-23T10:30:00+07:00',
        'dibatalkan_at': null,
        'user_batal': null,
        'alasan_batal': null,
        'bisa_dibatalkan': true,
      });
      final biaya = biayaDto.toDomain();
      expect(biaya.fromCashDrawer, isTrue);
      expect(biaya.amount, 25000);
      expect(biaya.canCancel, isTrue);
    });

    test('PosController executes Shift, Warehouse Stock, Opname, Return/Cancel, Cash Expense & Delete Customer', () async {
      final repo = MockPosRepository();
      final storage = MemoryLocalStorage();
      final controller = PosController.demo(repository: repo, storage: storage);
      addTearDown(controller.dispose);

      await controller.loginAsync(username: 'admin', password: '123');
      await controller.selectKios(controller.kiosList.first);

      // 1. Open & Close Shift
      final opened = await controller.openShiftAsync(openingCash: 250000);
      expect(opened, isNotNull);
      expect(controller.activeShift?.openingCash, 250000);

      final closed = await controller.closeShiftAsync(actualCash: 260000, note: 'Tutup sore');
      expect(closed?.difference, 10000);
      expect(controller.activeShift, isNull);

      // 2. Warehouse Stock switch
      final secondWh = controller.warehouseList.last;
      await controller.selectWarehouse(secondWh);
      expect(controller.selectedWarehouse?.id, secondWh.id);

      // 3. Opname batches & submit
      final batches = await controller.loadOpnameBatches();
      expect(batches.isNotEmpty, isTrue);
      final opn = await controller.submitOpnameAsync(
        note: 'Opname uji',
        items: [
          {
            'id_barang': batches.first.barangId,
            'stok_fisik': batches.first.systemStock - 1,
            'alasan': OpnameReason.rusak.apiValue,
          },
        ],
      );
      expect(opn.noOpname.startsWith('OPN-'), isTrue);

      // 4. Cash Expense create & cancel
      final exp = await controller.createCashExpenseAsync(
        date: DateTime.now(),
        categoryId: 1,
        amount: 15000,
        description: 'Es batu',
        paymentMethodId: 1,
      );
      expect(controller.cashExpenses.first.amount, 15000);
      await controller.cancelCashExpenseAsync(exp.id, reason: 'Salah nominal');
      expect(controller.cashExpenses.first.isCancelled, isTrue);

      // 5. Complete a synced sale, then cancel it
      controller.addProductToCart(controller.products.first, qty: 1);
      controller.completeSale(
        method: controller.paymentMethods.first,
        paidAmount: 10000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final syncedSale = controller.transactions.firstWhere((t) => t.serverId != null);
      final cancelled = await controller.cancelSaleAsync(
        syncedSale,
        reason: 'Batal pelanggan',
      );
      expect(cancelled.isCancelled, isTrue);

      // 6. Delete Customer
      final custCountBefore = controller.customers.length;
      final deleted = await controller.deleteCustomerAsync(controller.customers.first);
      expect(deleted, isTrue);
      expect(controller.customers.length, custCountBefore - 1);
    });

    test('Recent login history saves & removes accounts, and Super Admin verification guards Base URL', () async {
      final repo = MockPosRepository();
      final storage = MemoryLocalStorage();
      final controller = PosController.demo(repository: repo, storage: storage);
      addTearDown(controller.dispose);

      // Login as Kasir -> saved to recent logins
      await controller.loginAsync(username: 'kasir', password: '123');
      expect(controller.recentLogins.length, 1);
      expect(controller.recentLogins.first.name, 'Rina Wijaya');
      expect((await storage.loadRecentLogins()).length, 1);

      // Logout -> recent login history remains available for quick re-login
      await controller.logout(showNotice: false);
      expect(controller.recentLogins.length, 1);

      // Non-Super Admin cannot unlock Base URL
      final nonSa = await controller.verifySuperAdminCredentials(
        email: 'kasir',
        password: '123',
      );
      expect(nonSa.ok, isFalse);
      expect(nonSa.message, contains('bukan Super Admin'));

      // Super Admin succeeds
      final sa = await controller.verifySuperAdminCredentials(
        email: 'developer@bakul.test',
        password: 'password',
      );
      expect(sa.ok, isTrue);

      // Remove recent login entry
      await controller.removeRecentLogin(controller.recentLogins.first.identifier);
      expect(controller.recentLogins.isEmpty, isTrue);
    });

    test('DailyReportExporter generates valid .xlsx and .pdf files on disk', () async {
      final tempDir = Directory.systemTemp.createTempSync('bakul_report_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final sampleData = DailyReportExportData(
        date: DateTime(2026, 12, 23),
        kiosName: 'Kios Pasar Baru',
        cashierFilterLabel: 'Semua Kasir',
        totalRevenue: 150000,
        totalDiscount: 5000,
        totalTransactions: 2,
        averageBasket: 75000,
        cashTotal: 100000,
        nonCashTotal: 50000,
        peakHourLabel: '09:00–10:00 (2 trx)',
        methodBreakdown: const [
          (name: 'Tunai', amount: 100000, pct: 67),
          (name: 'Transfer Bank', amount: 50000, pct: 33),
        ],
        topProducts: const [
          (name: 'Bayam Hijau Segar', revenue: 70000, count: 2),
        ],
        transactions: [
          TransactionRecord(
            id: 'RTL-20261223-00001',
            timestamp: DateTime(2026, 12, 23, 9, 15),
            cashierName: 'Rina Wijaya',
            customerName: 'Ibu Sari',
            items: const [],
            subtotal: 105000,
            discountAmount: 5000,
            total: 100000,
            paidAmount: 100000,
            changeAmount: 0,
          ),
        ],
      );

      final xlsxPath = await DailyReportExporter.exportExcelToFile(
        sampleData,
        customDir: tempDir,
      );
      final xlsxBytes = await File(xlsxPath).readAsBytes();
      expect(xlsxPath.endsWith('Laporan_Harian_2026-12-23.xlsx'), isTrue);
      expect(xlsxBytes.length, greaterThan(500));
      // XLSX is a ZIP archive starting with 'PK' (0x50, 0x4B)
      expect(xlsxBytes[0], 0x50);
      expect(xlsxBytes[1], 0x4B);

      final pdfPath = await DailyReportExporter.exportPdfToFile(
        sampleData,
        customDir: tempDir,
      );
      final pdfBytes = await File(pdfPath).readAsBytes();
      expect(pdfPath.endsWith('Laporan_Harian_2026-12-23.pdf'), isTrue);
      expect(pdfBytes.length, greaterThan(500));
      // PDF starts with '%PDF-'
      expect(utf8.decode(pdfBytes.take(5).toList()), '%PDF-');
    });
  });

  group('Location-Bound User RBAC (Kios ID & Gudang ID) & Login 429 Retry-After', () {
    test('Bound Kasir auto-locks activeKios on login, blocks switching, and updates on refreshUserProfile', () async {
      final dio = Dio();
      Map<String, dynamic> currentLokasi = {
        'id': 3,
        'nama': 'Kios Pasar',
        'tipe': 'kios',
      };

      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        final path = options.path;
        if (path.endsWith('/auth/login')) {
          return _jsonResponse({
            'data': {
              'token': 'tok-kasir-bound',
              'berlaku_sampai': '2026-12-25T06:00:00+07:00',
              'user': {
                'id': 3,
                'nama': 'Petugas Kasir',
                'email': 'kasir@bakul.test',
                'role': {'id': 4, 'nama': 'Kasir', 'tipe_lokasi': 'kios'},
                'lokasi': currentLokasi,
                'permission': ['penjualan.ritel', 'penjualan.lihat', 'laporan.kasir'],
              },
            },
          });
        }
        if (path.endsWith('/auth/me')) {
          return _jsonResponse({
            'data': {
              'id': 3,
              'nama': 'Petugas Kasir',
              'email': 'kasir@bakul.test',
              'role': {'id': 4, 'nama': 'Kasir', 'tipe_lokasi': 'kios'},
              'lokasi': currentLokasi,
              'permission': ['penjualan.ritel', 'penjualan.lihat', 'laporan.kasir'],
            },
          });
        }
        if (path.endsWith('/kios')) {
          return _jsonResponse({
            'data': [
              {'id': 3, 'tipe': 'kios', 'nama': 'Kios Pasar', 'alamat': 'Blok A No. 12'},
              {'id': 4, 'tipe': 'kios', 'nama': 'Kios Terminal', 'alamat': 'Lantai 1 No. 3'},
            ],
            'meta': {'current_page': 1, 'last_page': 1, 'per_page': 200, 'total': 2},
          });
        }
        if (path.endsWith('/gudang')) {
          return _jsonResponse({
            'data': [
              {'id': 1, 'tipe': 'gudang', 'nama': 'Gudang Utama', 'alamat': 'Jl. Raya 1'},
              {'id': 2, 'tipe': 'gudang', 'nama': 'Gudang Utara', 'alamat': 'Jl. Raya 9'},
            ],
            'meta': {'current_page': 1, 'last_page': 1, 'per_page': 200, 'total': 2},
          });
        }
        if (path.endsWith('/metode-pembayaran')) {
          return _jsonResponse({
            'data': [
              {'id': 1, 'nama': 'Tunai', 'jenis': 'tunai', 'no_rekening': null},
            ],
            'meta': {'current_page': 1, 'last_page': 1, 'per_page': 200, 'total': 1},
          });
        }
        if (path.endsWith('/customer') ||
            path.endsWith('/kategori-biaya') ||
            path.endsWith('/barang') ||
            path.endsWith('/penjualan') ||
            path.endsWith('/permintaan')) {
          return _jsonResponse({
            'data': [],
            'meta': {'current_page': 1, 'last_page': 1, 'per_page': 200, 'total': 0},
          });
        }
        if (path.endsWith('/shift/aktif')) {
          return _jsonResponse({'data': null});
        }
        return _jsonResponse({'message': 'ok'});
      });

      final repo = ApiPosRepository(client: ApiClient(dio: dio));
      final controller = PosController(
        repository: repo,
        storage: MemoryLocalStorage(),
        autoInitialize: false,
      );
      addTearDown(controller.dispose);

      final res = await controller.loginAsync(
        username: 'kasir@bakul.test',
        password: 'password',
      );
      expect(res.success, isTrue);
      expect(controller.isBoundToKios, isTrue);
      expect(controller.canSwitchKios, isFalse);
      expect(controller.canSwitchWarehouse, isTrue);
      expect(controller.needsKiosSelection, isFalse);
      expect(controller.activeKios?.id, '3');
      expect(controller.activeKios?.name, 'Kios Pasar');
      expect(controller.activeKios?.address, 'Blok A No. 12');
      expect(controller.accessibleKiosList.map((k) => k.id).toList(), ['3']);

      // Attempting to switch to another kios is blocked
      await controller.selectKios(
        const KiosLocation(
          id: '4',
          code: 'KIOS-04',
          name: 'Kios Terminal',
          address: 'Lantai 1 No. 3',
          phone: '-',
        ),
      );
      expect(controller.activeKios?.id, '3');

      // Admin reassigns kasir to Kios Terminal (id=4) -> refreshUserProfile updates immediately!
      currentLokasi = {'id': 4, 'nama': 'Kios Terminal', 'tipe': 'kios'};
      final refreshed = await controller.refreshUserProfile(showFeedback: false);
      expect(refreshed, isTrue);
      expect(controller.activeKios?.id, '4');
      expect(controller.activeKios?.name, 'Kios Terminal');
      expect(controller.accessibleKiosList.map((k) => k.id).toList(), ['4']);
    });

    test('Unassigned Kasir blocks transactions & shift without forcing KiosPickerModal, then unlocks after admin assignment', () async {
      final dio = Dio();
      Map<String, dynamic>? currentLokasi;

      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        final path = options.path;
        if (path.endsWith('/auth/login')) {
          return _jsonResponse({
            'data': {
              'token': 'tok-unassigned',
              'berlaku_sampai': '2026-12-25T06:00:00+07:00',
              'user': {
                'id': 8,
                'nama': 'Kasir Baru',
                'email': 'baru@bakul.test',
                'role': {'id': 4, 'nama': 'Kasir', 'tipe_lokasi': 'kios'},
                'lokasi': currentLokasi,
                'permission': ['penjualan.ritel', 'penjualan.lihat'],
              },
            },
          });
        }
        if (path.endsWith('/auth/me')) {
          return _jsonResponse({
            'data': {
              'id': 8,
              'nama': 'Kasir Baru',
              'email': 'baru@bakul.test',
              'role': {'id': 4, 'nama': 'Kasir', 'tipe_lokasi': 'kios'},
              'lokasi': currentLokasi,
              'permission': ['penjualan.ritel', 'penjualan.lihat'],
            },
          });
        }
        if (path.endsWith('/kios')) {
          return _jsonResponse({
            'data': [
              {'id': 3, 'tipe': 'kios', 'nama': 'Kios Pasar', 'alamat': 'Blok A'},
            ],
            'meta': {'current_page': 1, 'last_page': 1, 'per_page': 200, 'total': 1},
          });
        }
        if (path.endsWith('/metode-pembayaran')) {
          return _jsonResponse({
            'data': [
              {'id': 1, 'nama': 'Tunai', 'jenis': 'tunai', 'no_rekening': null},
            ],
            'meta': {'current_page': 1, 'last_page': 1, 'per_page': 200, 'total': 1},
          });
        }
        if (path.endsWith('/shift/aktif')) {
          return _jsonResponse({'data': null});
        }
        return _jsonResponse({
          'data': [],
          'meta': {'current_page': 1, 'last_page': 1, 'per_page': 200, 'total': 0},
        });
      });

      final controller = PosController(
        repository: ApiPosRepository(client: ApiClient(dio: dio)),
        storage: MemoryLocalStorage(),
        autoInitialize: false,
      );
      addTearDown(controller.dispose);

      final res = await controller.loginAsync(
        username: 'baru@bakul.test',
        password: 'password',
      );
      expect(res.success, isTrue);
      expect(controller.isUnassignedLocation, isTrue);
      expect(controller.activeKios, isNull);
      expect(controller.needsKiosSelection, isFalse);
      expect(controller.needsOpenShift, isFalse);
      expect(controller.accessibleKiosList, isEmpty);

      // Opening shift fails cleanly with 403 ApiException
      await expectLater(
        controller.openShiftAsync(openingCash: 100000),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
      );

      // Admin assigns Kios Pasar -> refreshUserProfile unlocks the kasir!
      currentLokasi = {'id': 3, 'nama': 'Kios Pasar', 'tipe': 'kios'};
      await controller.refreshUserProfile(showFeedback: false);
      expect(controller.isUnassignedLocation, isFalse);
      expect(controller.activeKios?.id, '3');
      expect(controller.needsOpenShift, isTrue);
    });

    test('Bound Gudang user auto-locks selectedWarehouse and blocks switching warehouse', () async {
      final boundGudangUser = const EmployeeUser(
        id: 'u-gdg-2',
        name: 'Kepala Gudang Utara',
        username: 'gdg_utara',
        email: 'gdg2@bakul.test',
        phone: '-',
        role: UserRole.gudang,
        password: '',
        roleName: 'Petugas Gudang',
        roleLocationType: 'gudang',
        boundLocationId: 'gudang-2',
        boundLocationName: 'Gudang Utara',
        boundLocationType: 'gudang',
        permissions: ['penjualan.ritel', 'barang.lihat'],
      );

      final controller = PosController.demo(initialUser: boundGudangUser);
      addTearDown(controller.dispose);

      expect(controller.isBoundToGudang, isTrue);
      expect(controller.canSwitchWarehouse, isFalse);
      expect(controller.canSwitchKios, isFalse);
      expect(controller.needsKiosSelection, isFalse);
      expect(controller.selectedWarehouse?.id, 'gudang-2');
      expect(controller.accessibleWarehouseList.map((w) => w.id).toList(), ['gudang-2']);

      // Trying to switch to gudang-1 is ignored
      await controller.selectWarehouse(controller.warehouseList.first);
      expect(controller.selectedWarehouse?.id, 'gudang-2');
    });

    test('Login 429 Retry-After header propagates to LoginAttemptResult.retryAfterSeconds', () async {
      final dio = Dio();
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        return _jsonResponse(
          {'message': 'Too Many Attempts.'},
          statusCode: 429,
          headers: {
            'retry-after': ['42'],
          },
        );
      });

      final controller = PosController(
        repository: ApiPosRepository(client: ApiClient(dio: dio)),
        storage: MemoryLocalStorage(),
        autoInitialize: false,
      );
      addTearDown(controller.dispose);

      final res = await controller.loginAsync(
        username: 'kasir@bakul.test',
        password: 'wrong',
      );
      expect(res.success, isFalse);
      expect(res.retryAfterSeconds, 42);
      expect(res.errorMessage, contains('42 detik'));
    });
  });

  group('Printer Settings & Cross-Platform Printing (macOS & Windows)', () {
    test('PrinterSettings persists to DiskLocalStorage and reloads cleanly', () async {
      SharedPreferences.setMockInitialValues({});
      final tempDir = Directory.systemTemp.createTempSync('bakul_printer_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final storage = DiskLocalStorage(customDirectory: tempDir);
      await storage.init();

      const custom = PrinterSettings(
        connectionMode: PrinterConnectionMode.networkEscPos,
        receiptPrinterUrl: 'cups://EPSON_TM_T82',
        receiptPrinterName: 'EPSON TM-T82',
        reportPrinterUrl: 'cups://Canon_A4',
        reportPrinterName: 'Canon A4',
        networkHost: '192.168.1.200',
        networkPort: 9100,
        paperSize: ReceiptPaperSize.mm58,
        directPrint: true,
        autoPrintOnCheckout: true,
        openCashDrawer: true,
        autoCutPaper: true,
        copies: 2,
        headerSubtitle: 'Cabang Pasar Baru',
        footerLine1: 'Terima kasih banyak!',
        footerLine2: 'WA: 0812-3456-7890',
      );

      await storage.savePrinterSettings(custom);
      final reloaded = await storage.loadPrinterSettings();
      expect(reloaded.connectionMode, PrinterConnectionMode.networkEscPos);
      expect(reloaded.networkHost, '192.168.1.200');
      expect(reloaded.networkPort, 9100);
      expect(reloaded.paperSize, ReceiptPaperSize.mm58);
      expect(reloaded.autoPrintOnCheckout, isTrue);
      expect(reloaded.openCashDrawer, isTrue);
      expect(reloaded.copies, 2);
      expect(reloaded.headerSubtitle, 'Cabang Pasar Baru');
      expect(reloaded.footerLine1, 'Terima kasih banyak!');
    });

    test('PrinterService generates valid thermal PDF (58mm/80mm/A4) and ESC/POS bytes with drawer kick & auto-cut', () async {
      final sampleTrx = TransactionRecord(
        id: 'RTL-20261224-00010',
        timestamp: DateTime(2026, 12, 24, 10, 30),
        kiosName: 'Kios Pasar Baru',
        cashierName: 'Petugas Kasir',
        customerName: 'Ibu Sari',
        items: const [
          CartItem(
            productId: '1',
            name: 'Bayam Hijau',
            category: 'sayur',
            image: '',
            saleType: SaleType.unit,
            unit: 'ikat',
            price: 3500,
            qty: 2,
            subtotal: 7000,
          ),
        ],
        subtotal: 7000,
        discountAmount: 0,
        total: 7000,
        paymentMethodName: 'Tunai',
        isCashPayment: true,
        paidAmount: 10000,
        changeAmount: 3000,
      );

      for (final size in ReceiptPaperSize.values) {
        final settings = PrinterSettings(paperSize: size);
        final fmt = PrinterService.receiptPageFormat(sampleTrx, settings);
        expect(fmt.width.isFinite, isTrue);
        expect(fmt.height.isFinite, isTrue);
        expect(fmt.height, greaterThan(0));
        final pdfBytes = await PrinterService.buildReceiptPdfBytes(
          sampleTrx,
          settings,
        );
        expect(pdfBytes.length, greaterThan(400));
        expect(utf8.decode(pdfBytes.take(5).toList()), '%PDF-');
      }

      final escBytes = PrinterService.buildEscPosReceiptBytes(
        sampleTrx,
        const PrinterSettings(
          connectionMode: PrinterConnectionMode.networkEscPos,
          paperSize: ReceiptPaperSize.mm58,
          openCashDrawer: true,
          autoCutPaper: true,
        ),
      );
      // Starts with ESC @ (0x1B, 0x40)
      expect(escBytes[0], 0x1B);
      expect(escBytes[1], 0x40);
      // Contains Cash Drawer kick ESC p 0 25 250 (0x1B, 0x70, 0x00, 0x19, 0xFA)
      expect(escBytes[2], 0x1B);
      expect(escBytes[3], 0x70);
      // Ends with GS V 66 0 auto-cut (0x1D, 0x56, 0x42, 0x00)
      expect(escBytes.sublist(escBytes.length - 4), [0x1D, 0x56, 0x42, 0x00]);
      // Contains store name & invoice ID
      final asciiText = latin1.decode(escBytes, allowInvalid: true);
      expect(asciiText, contains('KIOS PASAR BARU'));
      expect(asciiText, contains('RTL-20261224-00010'));
    });

    test('PosController saves printer settings and runs test receipt print cleanly', () async {
      final controller = PosController.demo();
      addTearDown(controller.dispose);

      final printers = await controller.discoverSystemPrinters();
      expect(printers.length, greaterThanOrEqualTo(2));

      await controller.savePrinterSettings(
        PrinterSettings(
          connectionMode: PrinterConnectionMode.systemDriver,
          receiptPrinterUrl: printers.first.url,
          receiptPrinterName: printers.first.name,
          paperSize: ReceiptPaperSize.mm80,
          copies: 2,
        ),
      );
      expect(controller.printerSettings.receiptPrinterName, printers.first.name);
      expect(controller.printerSettings.copies, 2);

      final testRes = await controller.printTestReceiptAsync();
      expect(testRes.ok, isTrue);
      expect(testRes.message, contains(printers.first.name));
    });

    test('DailyReportExporter builds valid finite PDFs across all paper types, orientations, and custom margins', () async {
      final sampleData = DailyReportExportData(
        date: DateTime(2026, 12, 24),
        kiosName: 'Kios Terminal',
        cashierFilterLabel: 'Petugas Kasir',
        totalRevenue: 152000,
        totalDiscount: 0,
        totalTransactions: 2,
        averageBasket: 76000,
        cashTotal: 76000,
        nonCashTotal: 76000,
        peakHourLabel: '22:00-23:00 (2 trx)',
        methodBreakdown: const [
          (name: 'Tunai', amount: 76000, pct: 50),
          (name: 'Transfer Bank', amount: 76000, pct: 50),
        ],
        topProducts: const [
          (name: 'Beras Premium 5 kg', revenue: 152000, count: 2),
        ],
        transactions: [
          TransactionRecord(
            id: 'RTL-20261224-001',
            timestamp: DateTime(2026, 12, 24, 22, 57),
            cashierName: 'Petugas Kasir',
            customerName: 'Pelanggan Umum',
            items: const [],
            subtotal: 76000,
            discountAmount: 0,
            total: 76000,
            paidAmount: 76000,
            changeAmount: 0,
          ),
        ],
      );

      for (final paper in ReportPaperType.values) {
        final opts = ReportPrintOptions(
          paperType: paper,
          isLandscape: paper == ReportPaperType.a4,
          marginPreset: ReportMarginPreset.custom,
          marginTopMm: 10,
          marginBottomMm: 12,
          marginLeftMm: 8,
          marginRightMm: 8,
        );
        final fmt = opts.toPdfPageFormat(transactionCount: 1);
        expect(fmt.width.isFinite, isTrue);
        expect(fmt.height.isFinite, isTrue);
        final bytes = await DailyReportExporter.buildPdfBytes(
          sampleData,
          options: opts,
        );
        expect(bytes.length, greaterThan(400));
        expect(utf8.decode(bytes.take(5).toList()), '%PDF-');
      }
    });
  });

  group('Custom Keyboard Shortcuts Persistence (UX-09)', () {
    test('ShortcutCombo round-trips JSON and rejects modifier-only/invalid keys', () {
      const combo = ShortcutCombo(
        LogicalKeyboardKey.f8,
        ctrl: true,
        alt: true,
        shift: false,
      );
      final restored = ShortcutCombo.fromJson(combo.toJson());
      expect(restored, isNotNull);
      expect(restored!.sameBinding(combo), isTrue);
      expect(restored.displayLabel, 'Ctrl+Alt+F8');

      // Invalid & modifier-only keys safely return null
      expect(ShortcutCombo.fromJson({'keyId': 0}), isNull);
      expect(
        ShortcutCombo.fromJson({
          'keyId': LogicalKeyboardKey.controlLeft.keyId,
          'ctrl': true,
        }),
        isNull,
      );
    });

    test('PosController persists customized shortcuts to DiskLocalStorage across restarts and clears on reset', () async {
      SharedPreferences.setMockInitialValues({});
      final tempDir = Directory.systemTemp.createTempSync('bakul_shortcuts_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final storage1 = DiskLocalStorage(customDirectory: tempDir);
      final ctrl1 = PosController(
        repository: MockPosRepository(),
        storage: storage1,
        autoInitialize: false,
      );
      await ctrl1.initialize();

      const customCheckout = ShortcutCombo(LogicalKeyboardKey.f8, alt: true);
      const customSearch = ShortcutCombo(LogicalKeyboardKey.keyK, ctrl: true);

      expect(ctrl1.updateShortcut(PosShortcutAction.checkout, customCheckout), isNull);
      expect(ctrl1.updateShortcut(PosShortcutAction.focusSearch, customSearch), isNull);
      expect(ctrl1.customizedShortcutCount, 2);

      // Let unawaited storage write complete before simulating restart
      await Future<void>.delayed(const Duration(milliseconds: 50));
      ctrl1.dispose();

      // Simulate fresh app launch loading from same DiskLocalStorage
      final storage2 = DiskLocalStorage(customDirectory: tempDir);
      final ctrl2 = PosController(
        repository: MockPosRepository(),
        storage: storage2,
        autoInitialize: false,
      );
      await ctrl2.initialize();

      expect(
        ctrl2.shortcutFor(PosShortcutAction.checkout).sameBinding(customCheckout),
        isTrue,
      );
      expect(
        ctrl2.shortcutFor(PosShortcutAction.focusSearch).sameBinding(customSearch),
        isTrue,
      );
      expect(ctrl2.customizedShortcutCount, 2);

      // Reset single shortcut -> persists removal of that action only
      ctrl2.resetShortcut(PosShortcutAction.checkout);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      ctrl2.dispose();

      final storage3 = DiskLocalStorage(customDirectory: tempDir);
      final ctrl3 = PosController(
        repository: MockPosRepository(),
        storage: storage3,
        autoInitialize: false,
      );
      await ctrl3.initialize();
      expect(ctrl3.isShortcutCustomized(PosShortcutAction.checkout), isFalse);
      expect(
        ctrl3.shortcutFor(PosShortcutAction.focusSearch).sameBinding(customSearch),
        isTrue,
      );

      // Reset all -> clears storage cleanly
      ctrl3.resetAllShortcuts();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(await storage3.loadCustomShortcuts(), isEmpty);
      ctrl3.dispose();
    });
  });

  group('Stock Guards, WeightModal Validation & Zero-Stock Protection (UX-11 & UX-12)', () {
    test('PosController blocks stock=0, caps unit/weighted qty at kios stock, and clamps discount <= subtotal', () async {
      final ctrl = PosController.demo();
      addTearDown(ctrl.dispose);
      await ctrl.loginAsync(username: 'kasir', password: '123');
      await ctrl.selectKios(ctrl.kiosList.first);

      // 1. Zero-stock product cannot be added
      const zeroProd = Product(
        id: 'p-zero-test',
        sku: 'SKU-ZERO',
        barcode: '8990000000000',
        plu: '',
        name: 'Produk Stok Habis',
        category: 'sayur',
        saleType: SaleType.unit,
        unit: 'ikat',
        price: 5000,
        stock: 0,
        minStock: 5,
        image: '',
      );
      expect(ctrl.addProductToCart(zeroProd), isFalse);
      expect(ctrl.findCartItem(zeroProd.id), isNull);

      // 2. Unit product cannot exceed available kios stock via add or (+)
      final unitProd = ctrl.products.firstWhere((p) => !p.isWeighted && p.stock >= 2);
      final maxStock = unitProd.stock.floor();
      expect(ctrl.addProductToCart(unitProd, qty: maxStock.toDouble()), isTrue);
      expect(ctrl.findCartItem(unitProd.id)!.qty, maxStock.toDouble());
      expect(ctrl.addProductToCart(unitProd, qty: 1), isFalse);
      ctrl.adjustUnitQty(unitProd.id, 1);
      expect(ctrl.findCartItem(unitProd.id)!.qty, maxStock.toDouble());
      ctrl.adjustUnitQty(unitProd.id, -1);
      expect(ctrl.findCartItem(unitProd.id)!.qty, (maxStock - 1).toDouble());

      // 3. Weighted product rejects 0, negative, and > stock
      final weighted = ctrl.products.firstWhere((p) => p.isWeighted && p.stock >= 1);
      expect(
        ctrl.setWeightedCartItem(
          product: weighted,
          kg: 0,
          subtotal: 0,
          editingExisting: false,
        ),
        isFalse,
      );
      expect(
        ctrl.setWeightedCartItem(
          product: weighted,
          kg: weighted.stock + 5,
          subtotal: ((weighted.stock + 5) * weighted.price).round(),
          editingExisting: false,
        ),
        isFalse,
      );
      expect(ctrl.findCartItem(weighted.id), isNull);

      expect(
        ctrl.setWeightedCartItem(
          product: weighted,
          kg: weighted.stock,
          subtotal: (weighted.stock * weighted.price).round(),
          editingExisting: false,
        ),
        isTrue,
      );
      ctrl.adjustWeightQty(weighted.id, 0.25);
      expect(ctrl.findCartItem(weighted.id)!.qty, closeTo(weighted.stock, 0.001));

      // 4. Discount > subtotal is clamped so total >= 0
      final sub = ctrl.totals.subtotal;
      ctrl.setCharge(
        ChargeTab.discount,
        enabled: true,
        mode: DiscountMode.rp,
        value: (sub + 500000).toDouble(),
      );
      expect(ctrl.totals.discountAmount, sub);
      expect(ctrl.totals.total, 0);
    });

    testWidgets('WeightModal flags 0, negative, and over-stock input with red validation error & disabled save button', (tester) async {
      const product = Product(
        id: 'w-test',
        sku: 'SKU-W',
        barcode: '899001122',
        plu: '00012',
        name: 'Tomat Merah',
        category: 'sayur',
        saleType: SaleType.weight,
        unit: 'kg',
        price: 14000,
        stock: 2.0,
        minStock: 1.0,
        image: '',
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: WeightModal(product: product, initialKg: 0.5, maxAllowedKg: 2.0),
          ),
        ),
      );
      await tester.pump();

      // Valid initial value -> no error, save button enabled
      expect(find.byKey(const ValueKey('weight_modal_error')), findsNothing);
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton).first).onPressed,
        isNotNull,
      );

      // Over-stock (2.5 kg > 2.0 kg) -> error shown, save button disabled
      await tester.enterText(find.byKey(const ValueKey('input_weight_value')), '2.5');
      await tester.pump();
      expect(find.byKey(const ValueKey('weight_modal_error')), findsOneWidget);
      expect(find.textContaining('melebihi stok kios'), findsOneWidget);
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton).first).onPressed,
        isNull,
      );

      // Zero -> error shown, save button disabled
      await tester.enterText(find.byKey(const ValueKey('input_weight_value')), '0');
      await tester.pump();
      expect(find.byKey(const ValueKey('weight_modal_error')), findsOneWidget);
      expect(find.textContaining('lebih dari 0'), findsOneWidget);
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton).first).onPressed,
        isNull,
      );

      // Negative -> error shown, save button disabled
      await tester.enterText(find.byKey(const ValueKey('input_weight_value')), '-0.5');
      await tester.pump();
      expect(find.byKey(const ValueKey('weight_modal_error')), findsOneWidget);
      expect(find.textContaining('tidak boleh negatif'), findsOneWidget);
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton).first).onPressed,
        isNull,
      );
    });

    testWidgets('ProductCard with stock 0 displays Habis badge and ignores tap', (tester) async {
      var tapped = false;
      const zeroProduct = Product(
        id: 'p-zero',
        sku: 'SKU-0',
        barcode: '899000000',
        plu: '',
        name: 'Bayam Habis',
        category: 'sayur',
        saleType: SaleType.unit,
        unit: 'ikat',
        price: 5000,
        stock: 0,
        minStock: 5,
        image: '',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 190,
              child: ProductCard(
                product: zeroProduct,
                onTap: () => tapped = true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Habis'), findsOneWidget);
      await tester.tap(find.text('Bayam Habis'));
      await tester.pump();
      expect(tapped, isFalse);
    });
  });

  group('Inline Form Validation Across Login, Product, Customer, Shift & Payment (UX-26)', () {
    testWidgets('LoginScreen renders inline field errors for empty & 422 validation failures', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final dio = Dio();
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        if (options.path.endsWith('/auth/login')) {
          return _jsonResponse(
            {
              'message': 'Email atau password salah.',
              'errors': {
                'email': ['Email atau password salah.'],
              },
            },
            statusCode: 422,
          );
        }
        return _jsonResponse({'message': 'ok'});
      });

      final ctrl = PosController(
        repository: ApiPosRepository(client: ApiClient(dio: dio)),
        storage: MemoryLocalStorage(),
        autoInitialize: false,
      );
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(MaterialApp(home: LoginScreen(controller: ctrl)));
      await tester.pump();

      // Empty submit -> inline errors under both fields
      await tester.tap(find.byKey(const ValueKey('btn_login_submit')));
      await tester.pump();
      expect(find.text('Email / username wajib diisi.'), findsOneWidget);
      expect(find.text('Password wajib diisi.'), findsOneWidget);

      // 422 server error -> inline under email field
      await tester.enterText(
        find.byKey(const ValueKey('input_login_user')),
        'salah@bakul.test',
      );
      await tester.enterText(
        find.byKey(const ValueKey('input_login_pass')),
        'wrongpass',
      );
      await tester.tap(find.byKey(const ValueKey('btn_login_submit')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Email atau password salah.'), findsOneWidget);
    });

    testWidgets('ProductFormModal shows inline errors for negative price and duplicate barcode', (tester) async {
      final ctrl = PosController.demo();
      addTearDown(ctrl.dispose);
      await ctrl.loginAsync(username: 'admin', password: '123');
      await ctrl.selectKios(ctrl.kiosList.first);
      final existingBarcode = ctrl.products.first.barcode;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ProductFormModal(controller: ctrl)),
        ),
      );
      await tester.pump();

      // Negative price -> inline validation error under price field
      await tester.enterText(find.byKey(const ValueKey('input_product_name')), 'Tomat Uji');
      await tester.enterText(find.byKey(const ValueKey('input_product_price')), '-5000');
      await tester.tap(find.text('Simpan Produk'));
      await tester.pump();
      expect(find.text('Harga tidak boleh negatif'), findsOneWidget);

      // Valid price + duplicate barcode -> inline error under barcode field
      await tester.enterText(find.byKey(const ValueKey('input_product_price')), '12000');
      await tester.enterText(find.byKey(const ValueKey('input_product_barcode')), existingBarcode);
      await tester.tap(find.text('Simpan Produk'));
      await tester.pump();
      expect(find.text('Barcode sudah digunakan oleh produk lain.'), findsOneWidget);
    });

    testWidgets('CustomerPickerModal, ShiftModal & PaymentModal show inline field errors', (tester) async {
      final ctrl = PosController.demo();
      addTearDown(ctrl.dispose);
      await ctrl.loginAsync(username: 'kasir', password: '123');
      await ctrl.selectKios(ctrl.kiosList.first);

      // 1. CustomerPickerModal empty name -> inline under Nama Customer
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CustomerPickerModal(controller: ctrl)),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Tambah'));
      await tester.pump();
      await tester.tap(find.text('Simpan & Pilih Customer'));
      await tester.pump();
      expect(find.text('Nama customer wajib diisi.'), findsOneWidget);

      // 2. ShiftModal negative modal awal -> inline under opening cash field
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ShiftModal(controller: ctrl)),
        ),
      );
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey('input_shift_opening_cash')), '-1000');
      await tester.tap(find.text('Buka Shift Sekarang'));
      await tester.pump();
      expect(find.text('Modal awal tidak boleh negatif.'), findsOneWidget);

      // 3. PaymentModal insufficient cash -> inline error under cash input
      ctrl.addProductToCart(ctrl.products.first);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PaymentModal(controller: ctrl)),
        ),
      );
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey('input_payment_cash')), '100');
      await tester.pump();
      expect(find.textContaining('Nominal kurang'), findsOneWidget);
    });
  });

  group('Compact Responsiveness, Destructive Confirmations & Dismissible Toast (UX-28)', () {
    testWidgets('Zero RenderFlex overflows at compact 960x720 (<1020px) across Login & all 6 pages + Logout confirm dialog', (tester) async {
      tester.view.physicalSize = const Size(960, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SayurSegarPosApp(useDemoMode: true));
      await tester.pump(const Duration(milliseconds: 100));

      // Login as Admin (renders all admin controls & tabs on every page)
      await tester.enterText(find.byKey(const ValueKey('input_login_user')), 'admin');
      await tester.enterText(find.byKey(const ValueKey('input_login_pass')), '123');
      await tester.tap(find.byKey(const ValueKey('btn_login_submit')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('Mulai Kasir di Kios Ini'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Traverse all 6 sidebar pages at compact 960x720
      for (final navKey in [
        'nav_pos',
        'nav_products',
        'nav_stock',
        'nav_warehouse_requests',
        'nav_warehouse_stock',
        'nav_daily_report',
      ]) {
        await tester.tap(find.byKey(ValueKey(navKey)));
        await tester.pump(const Duration(milliseconds: 200));
      }

      // Open AccountModal -> Logout -> cancel stays logged in -> confirm logs out
      await tester.tap(find.byKey(const ValueKey('btn_topbar_account')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(const ValueKey('btn_account_logout')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Keluar dari Akun?'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Akun Saya'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('btn_account_logout')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(const ValueKey('btn_confirm_logout')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Masuk ke Kasir Kios'), findsOneWidget);

      // Drain toast timers cleanly
      await tester.pump(const Duration(seconds: 4));
    });
  });

  group('Offline-First Product Image Disk Cache & Blur Backdrop Skeleton', () {
    // Valid 1x1 transparent PNG bytes
    final samplePngBytes = Uint8List.fromList(const [
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
      0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
      0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
      0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
      0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
      0x42, 0x60, 0x82,
    ]);

    test('ApiConfig.resolveAssetUrl normalizes relative, localhost, and http backend image URLs', () {
      const apiBase = 'https://gainful-mistyrose-rail-90.hostingersite.com/api/v1';

      expect(
        ApiConfig.resolveAssetUrl('/storage/barang/tomat.jpg', apiBaseUrl: apiBase),
        'https://gainful-mistyrose-rail-90.hostingersite.com/storage/barang/tomat.jpg',
      );
      expect(
        ApiConfig.resolveAssetUrl('storage/barang/tomat.jpg', apiBaseUrl: apiBase),
        'https://gainful-mistyrose-rail-90.hostingersite.com/storage/barang/tomat.jpg',
      );
      expect(
        ApiConfig.resolveAssetUrl('barang/tomat.jpg', apiBaseUrl: apiBase),
        'https://gainful-mistyrose-rail-90.hostingersite.com/storage/barang/tomat.jpg',
      );
      expect(
        ApiConfig.resolveAssetUrl(
          'http://localhost:8000/storage/barang/tomat.jpg',
          apiBaseUrl: apiBase,
        ),
        'https://gainful-mistyrose-rail-90.hostingersite.com/storage/barang/tomat.jpg',
      );
      expect(
        ApiConfig.resolveAssetUrl(
          'http://gainful-mistyrose-rail-90.hostingersite.com/storage/barang/tomat.jpg',
          apiBaseUrl: apiBase,
        ),
        'https://gainful-mistyrose-rail-90.hostingersite.com/storage/barang/tomat.jpg',
      );
      // Local desktop file path remains untouched
      expect(
        ApiConfig.resolveAssetUrl('/Users/mac/Pictures/sayur.png', apiBaseUrl: apiBase),
        '/Users/mac/Pictures/sayur.png',
      );
    });

    test('ProductImageCacheService caches downloaded images to disk, serves offline, and rejects non-image HTML', () async {
      final tempDir = Directory.systemTemp.createTempSync('bakul_img_cache_');
      addTearDown(() async {
        await ProductImageCacheService.instance.resetForTest();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      var networkHits = 0;
      final dio = Dio();
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        networkHits++;
        if (options.uri.path.endsWith('/tomat.png')) {
          return ResponseBody.fromBytes(
            samplePngBytes,
            200,
            headers: {
              Headers.contentTypeHeader: ['image/png'],
            },
          );
        }
        // Return invalid HTML body for broken URL
        return ResponseBody.fromString('<html>404</html>', 200);
      });

      const apiBase = 'https://gainful-mistyrose-rail-90.hostingersite.com/api/v1';
      await ProductImageCacheService.instance.resetForTest(
        customDirectory: tempDir,
        dio: dio,
        offline: false,
        apiBaseUrl: apiBase,
      );

      // 1. Download & cache via relative Laravel storage path
      final cached = await ProductImageCacheService.instance
          .getOrFetchImage('/storage/barang/tomat.png');
      expect(cached, isNotNull);
      expect(cached!.existsSync(), isTrue);
      expect(networkHits, 1);

      // 2. Rejects invalid non-image bytes without caching
      final invalid = await ProductImageCacheService.instance
          .getOrFetchImage('/storage/barang/broken.png');
      expect(invalid, isNull);

      // 3. Go offline: already-cached image still returned synchronously with 0 extra hits
      ProductImageCacheService.instance.setOffline(true);
      final offlineHit = ProductImageCacheService.instance
          .getCachedFileSync('/storage/barang/tomat.png');
      expect(offlineHit, isNotNull);
      expect(offlineHit!.path, cached.path);

      // 4. Uncached image while offline returns null immediately without hitting network
      final hitsBefore = networkHits;
      final uncachedOffline = await ProductImageCacheService.instance
          .getOrFetchImage('/storage/barang/belum-cache.png');
      expect(uncachedOffline, isNull);
      expect(networkHits, hitsBefore);
    });

    testWidgets('ProductAvatar shows cached image offline, blur backdrop skeleton when uncached offline, and auto-loads on reconnect', (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('bakul_avatar_test_');
      addTearDown(() async {
        await ProductImageCacheService.instance.resetForTest();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final dio = Dio();
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        return ResponseBody.fromBytes(
          samplePngBytes,
          200,
          headers: {
            Headers.contentTypeHeader: ['image/png'],
          },
        );
      });

      const apiBase = 'https://gainful-mistyrose-rail-90.hostingersite.com/api/v1';
      await tester.runAsync(() async {
        await ProductImageCacheService.instance.resetForTest(
          customDirectory: tempDir,
          dio: dio,
          offline: true,
          apiBaseUrl: apiBase,
        );
      });

      // Case 1: Empty imageUrl -> renders category monogram, NOT blur skeleton
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProductAvatar(
              name: 'Bayam Hijau',
              category: 'sayur',
              imageUrl: '',
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('BH'), findsOneWidget);
      expect(find.byKey(const ValueKey('product_avatar_blur_skeleton')), findsNothing);

      // Case 2: Remote image URL while OFFLINE & NOT yet cached -> blur backdrop skeleton
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProductAvatar(
              name: 'Tomat Segar',
              category: 'sayur',
              imageUrl: '/storage/barang/tomat-baru.png',
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('product_avatar_blur_skeleton')),
        findsOneWidget,
      );
      expect(find.byType(ImageFiltered), findsOneWidget);

      // Case 3: Network restored -> auto-downloads, caches to disk, and transitions to Image.file
      await tester.runAsync(() async {
        ProductImageCacheService.instance.setOffline(false);
        await Future<void>.delayed(const Duration(milliseconds: 120));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(Image), findsOneWidget);
      expect(
        find.byKey(const ValueKey('product_avatar_blur_skeleton')),
        findsNothing,
      );

      // Case 4: Go back OFFLINE -> still renders from local disk cache (no blur skeleton!)
      ProductImageCacheService.instance.setOffline(true);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProductAvatar(
              key: ValueKey('avatar_offline_cached'),
              name: 'Tomat Segar',
              category: 'sayur',
              imageUrl: '/storage/barang/tomat-baru.png',
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(Image), findsOneWidget);
      expect(
        find.byKey(const ValueKey('product_avatar_blur_skeleton')),
        findsNothing,
      );
    });

    test('Windows shutdown/cold-restart simulation: operational caches & product images survive offline reboot', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});

      final tempDir = Directory.systemTemp.createTempSync('bakul_windows_reboot_');
      addTearDown(() async {
        await ProductImageCacheService.instance.resetForTest();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      const apiBase = 'https://gainful-mistyrose-rail-90.hostingersite.com/api/v1';
      var imageNetworkHits = 0;
      final onlineImgDio = Dio()
        ..httpClientAdapter = _FakeHttpAdapter((options) async {
          imageNetworkHits++;
          return ResponseBody.fromBytes(
            samplePngBytes,
            200,
            headers: {
              Headers.contentTypeHeader: ['image/png'],
            },
          );
        });

      // === SESSION 1 (before Windows shutdown) ===
      await ProductImageCacheService.instance.resetForTest(
        customDirectory: tempDir,
        dio: onlineImgDio,
        offline: false,
        apiBaseUrl: apiBase,
      );
      final downloaded = await ProductImageCacheService.instance
          .getOrFetchImage('/storage/barang/bayam.png');
      expect(downloaded, isNotNull);
      expect(imageNetworkHits, 1);

      final storage1 = DiskLocalStorage(customDirectory: tempDir);
      await storage1.init();

      const kios = KiosLocation(
        id: '1',
        code: 'KIOS-01',
        name: 'Kios Pasar Baru',
        address: 'Jl. Merdeka',
        phone: '08123456789',
      );
      const warehouse = WarehouseLocation(
        id: '10',
        name: 'Gudang Utama',
        address: 'Jl. Gudang',
      );
      const cashier = EmployeeUser(
        id: '2',
        username: 'rina',
        password: '',
        name: 'Kasir Rina',
        email: 'rina@bakul.local',
        phone: '08123456789',
        role: UserRole.kasir,
        roleName: 'Kasir',
        boundLocationType: 'kios',
        boundLocationId: '1',
        boundLocationName: 'Kios Pasar Baru',
      );
      const product = Product(
        id: '101',
        sku: 'SYR-101',
        barcode: '899000101',
        plu: '00101',
        name: 'Bayam Segar',
        category: 'sayur',
        saleType: SaleType.unit,
        unit: 'ikat',
        price: 5000,
        stock: 20,
        warehouseStock: 0,
        image: 'https://gainful-mistyrose-rail-90.hostingersite.com/storage/barang/bayam.png',
      );

      await storage1.saveSession(
        token: 'tok-persist-123',
        user: cashier,
        activeKios: kios,
      );
      await storage1.saveKiosList(const [kios]);
      await storage1.saveWarehouseList(const [warehouse]);
      await storage1.saveProductsForKios('1', const [product]);
      await storage1.saveWarehouseStock('10', const {'101': 85.0});
      await storage1.saveDraftCart(
        DraftCartSnapshot(
          kiosId: '1',
          items: const [
            CartItem(
              productId: '101',
              name: 'Bayam Segar',
              category: 'sayur',
              image: 'https://gainful-mistyrose-rail-90.hostingersite.com/storage/barang/bayam.png',
              saleType: SaleType.unit,
              unit: 'ikat',
              price: 5000,
              qty: 3,
              subtotal: 15000,
            ),
          ],
          discount: const DiscountState(
            enabled: true,
            mode: DiscountMode.rp,
            value: 1000,
          ),
          note: 'Titip plastik terpisah',
          savedAt: DateTime(2026, 12, 30, 9, 0),
        ),
      );
      await storage1.saveStockLogs([
        StockMutationLog(
          id: 'LOG-1',
          timestamp: DateTime(2026, 12, 30, 8, 30),
          productId: '101',
          productName: 'Bayam Segar',
          unit: 'ikat',
          isWeighted: false,
          type: StockMutationType.sale,
          delta: -2,
          afterStock: 20,
          note: 'Penjualan TRX-001',
        ),
      ]);
      await storage1.saveShiftHistory([
        ShiftRecord(
          id: 7,
          userId: '2',
          userName: 'Kasir Rina',
          lokasiId: '1',
          lokasiName: 'Kios Pasar Baru',
          openedAt: DateTime(2026, 12, 30, 7, 0),
          openingCash: 250000,
        ),
      ]);
      await storage1.saveCashExpenses([
        CashExpenseRecord(
          id: 9,
          date: '2026-12-30',
          categoryId: '1',
          categoryName: 'Plastik & Kemasan',
          amount: 18000,
          description: 'Kantong kresek',
          paymentMethodName: 'Tunai',
          userName: 'Kasir Rina',
          recordedAt: DateTime(2026, 12, 30, 8, 15),
        ),
      ]);
      await storage1.saveOpnameHistory([
        OpnameRecord(
          id: 4,
          noOpname: 'OPN-20261230-001',
          date: DateTime(2026, 12, 30, 8, 0),
          lokasiName: 'Kios Pasar Baru',
          userName: 'Kasir Rina',
          note: 'Cek pagi',
          valueDiff: -5000,
        ),
      ]);
      await storage1.saveCachedDailyReport(
        CachedDailyReportSnapshot(
          key: '2026-12-30|all',
          report: const LaporanKasirHarianDto(
            tanggal: '2026-12-30',
            pilihanKasir: [RefDto(id: 2, nama: 'Kasir Rina')],
            jumlahTransaksi: 12,
            totalPenjualan: 420000,
            totalDiskon: 5000,
            totalPenerimaan: 415000,
            perMetode: [
              LaporanPerMetodeDto(
                nama: 'Tunai',
                jenis: 'tunai',
                jumlahTransaksi: 12,
                total: 415000,
              ),
            ],
            penjualan: [],
          ),
        ),
      );

      // === SIMULATE WINDOWS SHUTDOWN -> COLD RESTART WHILE OFFLINE ===
      // Wipe all RAM state in image service and re-open from the same disk folder while offline
      await ProductImageCacheService.instance.resetForTest(
        customDirectory: tempDir,
        dio: onlineImgDio,
        offline: true,
        apiBaseUrl: apiBase,
      );

      // Offline API client (every network call fails with connectionError)
      final offlineApiDio = Dio(BaseOptions(baseUrl: apiBase))
        ..httpClientAdapter = _FakeHttpAdapter((options) async {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
            message: 'Offline after Windows reboot',
          );
        });
      final offlineClient = ApiClient(baseUrl: apiBase, dio: offlineApiDio);
      final offlineRepo = ApiPosRepository(client: offlineClient);
      final storage2 = DiskLocalStorage(customDirectory: tempDir);

      final rebootedCtrl = PosController(
        repository: offlineRepo,
        storage: storage2,
      );
      addTearDown(rebootedCtrl.dispose);

      await rebootedCtrl.initialize();

      // Verify ALL operational state survived cold restart while offline!
      expect(rebootedCtrl.isAuthenticated, isTrue);
      expect(rebootedCtrl.cart.length, 1);
      expect(rebootedCtrl.cart.first.productId, '101');
      expect(rebootedCtrl.cart.first.qty, 3);
      expect(rebootedCtrl.discount.value, 1000);
      expect(rebootedCtrl.transactionNote, 'Titip plastik terpisah');
      expect(rebootedCtrl.products.first.warehouseStock, 85.0);
      expect(rebootedCtrl.stockLogs.length, 1);
      expect(rebootedCtrl.shiftHistory.length, 1);
      expect(rebootedCtrl.cashExpenses.length, 1);
      expect(rebootedCtrl.opnameHistory.length, 1);
      expect(rebootedCtrl.remoteDailyReport?.totalPenjualan, 420000);

      // Product image is instantly served from Windows disk with 0 extra network hits
      final offlineImg = ProductImageCacheService.instance
          .getCachedFileSync('/storage/barang/bayam.png');
      expect(offlineImg, isNotNull);
      expect(offlineImg!.existsSync(), isTrue);
      expect(imageNetworkHits, 1);
    });

    test('DiskLocalStorage auto-recovers from .bak backup if primary JSON is corrupted during power loss', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});

      final tempDir = Directory.systemTemp.createTempSync('bakul_bak_recovery_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final storage = DiskLocalStorage(customDirectory: tempDir);
      await storage.init();

      final log = StockMutationLog(
        id: 'LOG-SAFE-1',
        timestamp: DateTime(2026, 12, 30, 10, 0),
        productId: '55',
        productName: 'Wortel Organik',
        unit: 'kg',
        isWeighted: true,
        type: StockMutationType.restock,
        delta: 10,
        afterStock: 25,
        note: 'Restok aman',
      );
      await storage.saveStockLogs([log]);

      // Simulate Windows power loss: primary file truncated/corrupt, .bak holds last good JSON
      final primaryFile = File(
        '${storage.storageDirectoryPath}${Platform.pathSeparator}stock_logs.json',
      );
      final bakFile = File('${primaryFile.path}.bak');
      await primaryFile.copy(bakFile.path);
      await primaryFile.writeAsString('[{"id":"CORRUPT_TRUNCATED', flush: true);

      // Also drop an orphan .tmp file to verify init() cleans it up
      final orphanTmp = File(
        '${storage.storageDirectoryPath}${Platform.pathSeparator}orphan.json.tmp',
      );
      await orphanTmp.writeAsString('partial', flush: true);

      final freshStorage = DiskLocalStorage(customDirectory: tempDir);
      await freshStorage.init();
      expect(orphanTmp.existsSync(), isFalse);

      final recovered = await freshStorage.loadStockLogs();
      expect(recovered.length, 1);
      expect(recovered.first.id, 'LOG-SAFE-1');
      expect(recovered.first.productName, 'Wortel Organik');

      // Primary file should now be healed as valid JSON
      final healedRaw = await primaryFile.readAsString();
      expect(() => jsonDecode(healedRaw), returnsNormally);
    });

    test('ProductImageCacheService bounds RAM LRU cache, prunes disk LRU quota, and clears images without touching JSON queues', () async {
      final tempDir = Directory.systemTemp.createTempSync('bakul_lru_quota_');
      addTearDown(() async {
        await ProductImageCacheService.instance.resetForTest();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final dio = Dio()
        ..httpClientAdapter = _FakeHttpAdapter((options) async {
          return ResponseBody.fromBytes(
            samplePngBytes,
            200,
            headers: {
              Headers.contentTypeHeader: ['image/png'],
            },
          );
        });

      const apiBase = 'https://gainful-mistyrose-rail-90.hostingersite.com/api/v1';
      await ProductImageCacheService.instance.resetForTest(
        customDirectory: tempDir,
        dio: dio,
        offline: false,
        apiBaseUrl: apiBase,
        maxMemoryEntries: 2,
        maxDiskFiles: 3,
      );

      // Create a sibling JSON queue file to prove clearDiskCache never touches it
      final queueFile = File(
        '${tempDir.path}${Platform.pathSeparator}bakul_pos_cache${Platform.pathSeparator}pending_transactions.json',
      );
      await queueFile.writeAsString('[{"id":"OFF-KEEP"}]', flush: true);

      for (var i = 1; i <= 5; i++) {
        final f = await ProductImageCacheService.instance
            .getOrFetchImage('/storage/barang/item-$i.png');
        expect(f, isNotNull);
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      // RAM cache bounded to <= 2 entries, Disk cache pruned to <= 3 files
      expect(
        ProductImageCacheService.instance.memoryCacheCount,
        lessThanOrEqualTo(2),
      );
      expect(
        ProductImageCacheService.instance.diskCacheCount,
        lessThanOrEqualTo(3),
      );

      final stats = await ProductImageCacheService.instance.getCacheStats();
      expect(stats.fileCount, lessThanOrEqualTo(3));
      expect(stats.totalBytes, greaterThan(0));

      // Clear image cache -> removes only image files, preserves pending_transactions.json!
      final removed = await ProductImageCacheService.instance.clearDiskCache();
      expect(removed, stats.fileCount);
      expect((await ProductImageCacheService.instance.getCacheStats()).fileCount, 0);
      expect(queueFile.existsSync(), isTrue);
      expect(await queueFile.readAsString(), '[{"id":"OFF-KEEP"}]');
    });

    test('Invoice number in Cashier matches backend DB format (RTL-YYYYMMDD-00000) online and upgrades cleanly after offline sync', () async {
      final now = DateTime.now();
      final ymd =
          '${now.year.toString().padLeft(4, '0')}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';

      var serverOnline = true;
      var serverIdCounter = 41;
      final dio = Dio(BaseOptions(baseUrl: 'https://pos.local/api/v1'))
        ..httpClientAdapter = _FakeHttpAdapter((options) async {
          if (!serverOnline) {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
              message: 'Offline',
            );
          }
          if (options.path.endsWith('/auth/me')) {
            return ResponseBody.fromString(
              jsonEncode({
                'data': {
                  'id': 2,
                  'nama': 'Petugas Kasir',
                  'email': 'kasir@local',
                  'role': {
                    'id': 2,
                    'nama': 'Kasir',
                    'tipe_lokasi': 'kios',
                  },
                  'lokasi': {
                    'id': 1,
                    'nama': 'Kios Terminal',
                    'tipe': 'kios',
                  },
                  'permissions': [],
                },
              }),
              200,
              headers: {
                Headers.contentTypeHeader: ['application/json'],
              },
            );
          }
          if (options.method == 'POST' && options.path.endsWith('/penjualan')) {
            final nextId = ++serverIdCounter;
            final dbInvoice = 'RTL-$ymd-${nextId.toString().padLeft(5, '0')}';
            return ResponseBody.fromString(
              jsonEncode({
                'data': {
                  'id': nextId,
                  'no_invoice': dbInvoice,
                  'tipe': 'ritel',
                  'lokasi': {'id': 1, 'nama': 'Kios Terminal', 'tipe': 'kios'},
                  'customer': null,
                  'user': {'id': 2, 'nama': 'Petugas Kasir'},
                  'tanggal': now.toIso8601String(),
                  'subtotal': 10000,
                  'diskon': 0,
                  'total': 10000,
                  'total_retur': 0,
                  'dibayar': 10000,
                  'sisa': 0,
                  'status': 'lunas',
                  'detail': [
                    {
                      'id': 1,
                      'barang': {
                        'id': 101,
                        'kode': 'SYR-101',
                        'nama': 'Bayam Segar',
                        'timbang': false,
                      },
                      'nama_satuan': 'ikat',
                      'per_kg': false,
                      'jumlah': 2,
                      'jumlah_kecil': 2,
                      'harga': 5000,
                      'subtotal': 10000,
                      'jumlah_diretur': 0,
                    },
                  ],
                  'pembayaran': [
                    {
                      'id': 1,
                      'metode': {
                        'id': 1,
                        'nama': 'Tunai',
                        'jenis': 'tunai',
                      },
                      'user': {'id': 2, 'nama': 'Petugas Kasir'},
                      'tanggal': now.toIso8601String(),
                      'jumlah': 10000,
                      'uang_diterima': 10000,
                      'kembalian': 0,
                    },
                  ],
                },
              }),
              201,
              headers: {
                Headers.contentTypeHeader: ['application/json'],
              },
            );
          }
          return ResponseBody.fromString(
            jsonEncode({'data': []}),
            200,
            headers: {
              Headers.contentTypeHeader: ['application/json'],
            },
          );
        });

      final client = ApiClient(baseUrl: 'https://pos.local/api/v1', dio: dio);
      final repo = ApiPosRepository(client: client);
      final memStorage = MemoryLocalStorage();

      const kios = KiosLocation(
        id: '1',
        code: 'KIOS-01',
        name: 'Kios Terminal',
        address: '-',
        phone: '-',
      );
      const user = EmployeeUser(
        id: '2',
        username: 'kasir',
        password: '',
        name: 'Petugas Kasir',
        email: 'kasir@local',
        phone: '0812',
        role: UserRole.kasir,
        roleName: 'Kasir',
        boundLocationType: 'kios',
        boundLocationId: '1',
        boundLocationName: 'Kios Terminal',
      );
      const bayam = Product(
        id: '101',
        sku: 'SYR-101',
        barcode: '899101',
        plu: '00101',
        name: 'Bayam Segar',
        category: 'sayur',
        saleType: SaleType.unit,
        unit: 'ikat',
        price: 5000,
        stock: 20,
        warehouseStock: 50,
      );
      const tunai = PaymentMethodOption(
        id: '1',
        code: 'TUNAI',
        name: 'Tunai',
        isCash: true,
      );

      await memStorage.saveSession(token: 'tok-inv', user: user, activeKios: kios);
      await memStorage.saveKiosList(const [kios]);
      await memStorage.savePaymentMethods(const [tunai]);
      await memStorage.saveProductsForKios('1', const [bayam]);

      final ctrl = PosController(repository: repo, storage: memStorage);
      addTearDown(ctrl.dispose);
      await ctrl.initialize();

      // 1. Cart header shows DB-aligned format (not POS-0001)
      expect(ctrl.currentOrderCode, 'RTL-$ymd (Auto)');

      // 2. Online checkout -> immediately returns official DB no_invoice RTL-YYYYMMDD-00042!
      ctrl.addProductToCart(bayam, qty: 2);
      final onlineTrx = await ctrl.completeSaleAsync(
        method: tunai,
        paidAmount: 10000,
      );
      expect(onlineTrx, isNotNull);
      expect(onlineTrx!.id, 'RTL-$ymd-00042');
      expect(onlineTrx.isUnsynced, isFalse);
      expect(onlineTrx.serverId, 42);

      // 3. Offline checkout -> provisional RTL-YYYYMMDD-OFFxx -> upgrades to RTL-YYYYMMDD-00043 upon sync
      serverOnline = false;
      ctrl.setConnectionStatus(ConnectionStatus.offline);
      ctrl.addProductToCart(bayam, qty: 2);
      final offlineTrx = await ctrl.completeSaleAsync(
        method: tunai,
        paidAmount: 10000,
      );
      expect(offlineTrx, isNotNull);
      expect(offlineTrx!.id, startsWith('RTL-$ymd-OFF'));
      expect(offlineTrx.isUnsynced, isTrue);

      serverOnline = true;
      ctrl.setConnectionStatus(ConnectionStatus.online);
      await ctrl.syncPendingQueueNow(showFeedback: false);

      final upgraded = ctrl.resolveLatestTransaction(offlineTrx);
      expect(upgraded.id, 'RTL-$ymd-00043');
      expect(upgraded.isUnsynced, isFalse);
      expect(upgraded.serverId, 43);
    });

    test('Payment methods always place Cash (Tunai) first and select Cash by default even when server returns Transfer first', () async {
      final memStorage = MemoryLocalStorage();
      await memStorage.savePaymentMethods(const [
        PaymentMethodOption(
          id: '1',
          code: 'TRF',
          name: 'Transfer Bank',
          isCash: false,
          accountNumber: '000-000-0000',
        ),
        PaymentMethodOption(
          id: '2',
          code: 'TUNAI',
          name: 'Tunai',
          isCash: true,
        ),
        PaymentMethodOption(
          id: '3',
          code: 'VA',
          name: 'Virtual Account',
          isCash: false,
        ),
      ]);

      final dio = Dio(BaseOptions(baseUrl: 'https://pos.local/api/v1'))
        ..httpClientAdapter = _FakeHttpAdapter((options) async {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        });
      final repo = ApiPosRepository(
        client: ApiClient(baseUrl: 'https://pos.local/api/v1', dio: dio),
      );
      final ctrl = PosController(repository: repo, storage: memStorage);
      addTearDown(ctrl.dispose);
      await ctrl.initialize();

      // Cash (Tunai) must be first in list AND selected by default
      expect(ctrl.paymentMethods.first.name, 'Tunai');
      expect(ctrl.paymentMethods.first.isCash, isTrue);
      expect(ctrl.selectedPaymentMethod.name, 'Tunai');
      expect(ctrl.selectedPaymentMethod.isCash, isTrue);

      // Even after selecting Transfer Bank, resetting cart defaults back to Cash (Tunai)
      ctrl.setPaymentMethodOption(ctrl.paymentMethods[1]);
      expect(ctrl.selectedPaymentMethod.name, 'Transfer Bank');
      ctrl.resetCurrentCart(silent: true);
      expect(ctrl.selectedPaymentMethod.name, 'Tunai');
    });
  });
}
