import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:bakul_desktop/models/api_dtos.dart';
import 'package:bakul_desktop/models/pos_models.dart';
import 'package:bakul_desktop/repositories/api_pos_repository.dart';
import 'package:bakul_desktop/repositories/mock_pos_repository.dart';
import 'package:bakul_desktop/services/api_client.dart';
import 'package:bakul_desktop/services/api_exception.dart';
import 'package:bakul_desktop/services/daily_report_exporter.dart';
import 'package:bakul_desktop/services/local_storage.dart';
import 'package:bakul_desktop/services/printer_service.dart';
import 'package:bakul_desktop/state/pos_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
