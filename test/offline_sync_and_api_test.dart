import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:bakul_desktop/models/api_dtos.dart';
import 'package:bakul_desktop/models/pos_models.dart';
import 'package:bakul_desktop/repositories/mock_pos_repository.dart';
import 'package:bakul_desktop/services/api_client.dart';
import 'package:bakul_desktop/services/api_exception.dart';
import 'package:bakul_desktop/services/local_storage.dart';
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
    test('BarangDto handles nullable harga_beli and gram->kg weighted conversion', () {
      final dto = BarangDto.fromJson({
        'id': 12,
        'barcode': '8990000000012',
        'nama': 'Tomat Merah Segar',
        'gambar_url': null,
        'satuan_besar': 'kg',
        'satuan_kecil': 'gram',
        'jumlah_per_satuan_besar': 1000,
        'kadaluarsa': false,
        'harga_grosir': 12000,
        'harga_ritel': 14, // Rp 14 / gram => Rp 14.000 / kg
        'stok_minimum': 4000,
        'aktif': true,
        'stok': 12500, // 12.5 kg
      });

      expect(dto.hargaBeli, isNull);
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
}
