import 'package:flutter/foundation.dart';
import '../config/api_config.dart';
import '../data/default_products.dart';
import '../models/api_dtos.dart';
import '../models/pos_models.dart';
import '../services/api_exception.dart';
import 'pos_repository.dart';

/// Deterministic in-memory repository used for tests and offline UI demos.
class MockPosRepository implements PosRepository {
  String _baseUrl;
  String? _token;
  final List<EmployeeUser> _users = List<EmployeeUser>.from(kDemoUsers);
  final List<KiosLocation> _kiosList = List<KiosLocation>.from(kDemoKiosList);
  final List<PaymentMethodOption> _methods =
      List<PaymentMethodOption>.from(kDemoPaymentMethods);
  final List<Customer> _customers = List<Customer>.from(createDemoCustomers());
  final Map<String, List<Product>> _productsByKios = {};
  final List<TransactionRecord> _transactions =
      List<TransactionRecord>.from(createDemoTransactions());
  int _serverIdSeq = 500;
  int _invoiceSeq = 113;

  /// Test hooks to simulate offline network or server rejections.
  bool simulateOffline = false;
  ApiException? nextSaleError;
  int submitSaleCallCount = 0;
  int fetchMasterCallCount = 0;

  MockPosRepository({String baseUrl = ApiConfig.defaultBaseUrl})
      : _baseUrl = ApiConfig.normalizeBaseUrl(baseUrl);

  @override
  bool get isDemoMode => true;

  @override
  String get baseUrl => _baseUrl;

  @override
  void setBaseUrl(String url) => _baseUrl = ApiConfig.normalizeBaseUrl(url);

  @override
  void setAuthToken(String? token) => _token = token;

  @override
  void setOnUnauthorized(VoidCallback? callback) {}

  void _checkOnline() {
    if (simulateOffline) {
      throw const ApiException(
        message: 'Tidak ada koneksi internet (simulasi offline).',
        isNetworkError: true,
      );
    }
  }

  List<Product> _ensureKiosProducts(String kiosId) {
    return _productsByKios.putIfAbsent(
      kiosId,
      () => List<Product>.from(productsForKios(kiosId)),
    );
  }

  @override
  Future<int> pingServer({String? customBaseUrl}) async {
    _checkOnline();
    final target = (customBaseUrl ?? _baseUrl).toLowerCase();
    if (target.contains('offline') || target.contains('error')) {
      throw const ApiException(
        message: 'Server tidak merespons (timeout).',
        isNetworkError: true,
      );
    }
    return 12;
  }

  @override
  Future<AuthSessionResult> login({
    required String email,
    required String password,
  }) async {
    _checkOnline();
    final u = email.trim().toLowerCase();
    final p = password.trim();
    EmployeeUser? matched;
    for (final user in _users) {
      if (user.username.toLowerCase() == u || user.email.toLowerCase() == u) {
        matched = user;
        break;
      }
    }
    if (matched == null || matched.password != p) {
      throw const ApiException(
        statusCode: 422,
        message: 'Username atau password salah.',
      );
    }
    _token = 'mock-token-${matched.id}';
    return AuthSessionResult(
      token: _token!,
      expiresAt: DateTime.now().add(const Duration(hours: 12)),
      user: matched,
    );
  }

  @override
  Future<EmployeeUser> fetchMe() async {
    _checkOnline();
    if (_token == null) {
      throw const ApiException(statusCode: 401, message: 'Belum login.');
    }
    final userId = _token!.replaceFirst('mock-token-', '');
    return _users.firstWhere(
      (u) => u.id == userId,
      orElse: () => _users.first,
    );
  }

  @override
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    _checkOnline();
    final me = await fetchMe();
    if (oldPassword.trim() != me.password) {
      throw const ApiException(
        statusCode: 422,
        message: 'Password lama tidak sesuai.',
      );
    }
    if (newPassword.trim().length < 3) {
      throw const ApiException(
        statusCode: 422,
        message: 'Password baru minimal 3 karakter.',
      );
    }
    if (newPassword.trim() != confirmPassword.trim()) {
      throw const ApiException(
        statusCode: 422,
        message: 'Konfirmasi password baru tidak cocok.',
      );
    }
    final idx = _users.indexWhere((u) => u.id == me.id);
    if (idx != -1) {
      _users[idx] = me.copyWith(password: newPassword.trim());
    }
  }

  @override
  Future<void> logout() async {
    _token = null;
  }

  @override
  Future<MasterDataSnapshot> fetchMasterData({String? activeKiosId}) async {
    _checkOnline();
    fetchMasterCallCount++;
    final effectiveKios = activeKiosId ?? _kiosList.first.id;
    return MasterDataSnapshot(
      kiosList: List<KiosLocation>.from(_kiosList),
      paymentMethods: List<PaymentMethodOption>.from(_methods),
      customers: List<Customer>.from(_customers),
      products: List<Product>.from(_ensureKiosProducts(effectiveKios)),
      fetchedAt: DateTime.now(),
    );
  }

  @override
  Future<List<Product>> fetchProductsForKios(String kiosId) async {
    _checkOnline();
    return List<Product>.from(_ensureKiosProducts(kiosId));
  }

  @override
  Future<Product?> fetchProductByBarcode(
    String barcode, {
    required String kiosId,
  }) async {
    _checkOnline();
    final list = _ensureKiosProducts(kiosId);
    final lower = barcode.trim().toLowerCase();
    for (final p in list) {
      if (p.barcode.toLowerCase() == lower) return p;
    }
    return null;
  }

  @override
  Future<Customer> createCustomer({
    required String name,
    String phone = '',
    String address = '',
  }) async {
    _checkOnline();
    final created = Customer(
      id: 'cust-${DateTime.now().millisecondsSinceEpoch}-${_customers.length + 1}',
      name: name.trim(),
      phone: phone.trim(),
      address: address.trim(),
    );
    _customers.insert(0, created);
    return created;
  }

  @override
  Future<Customer> updateCustomer({
    required String id,
    required String name,
    String phone = '',
    String address = '',
  }) async {
    _checkOnline();
    final idx = _customers.indexWhere((c) => c.id == id);
    final updated = Customer(
      id: id,
      name: name.trim(),
      phone: phone.trim(),
      address: address.trim(),
    );
    if (idx != -1) {
      _customers[idx] = updated;
    }
    return updated;
  }

  @override
  Future<TransactionRecord> submitSale(
    TransactionRecord draft, {
    required List<PaymentMethodOption> knownMethods,
  }) async {
    _checkOnline();
    submitSaleCallCount++;
    if (nextSaleError != null) {
      final err = nextSaleError!;
      nextSaleError = null;
      throw err;
    }
    final serverId = ++_serverIdSeq;
    final inv = 'INV-2026-${(_invoiceSeq++).toString().padLeft(4, '0')}';

    // Deduct mock server stock
    final list = _ensureKiosProducts(draft.kiosId);
    for (final sold in draft.items) {
      final idx = list.indexWhere((p) => p.id == sold.productId);
      if (idx != -1) {
        final next = double.parse(
          (list[idx].stock - sold.qty).clamp(0, 999999).toStringAsFixed(3),
        );
        list[idx] = list[idx].copyWith(stock: next);
      }
    }

    final confirmed = draft.copyWith(
      id: inv,
      serverId: serverId,
      syncStatus: TransactionSyncStatus.synced,
      clearSyncError: true,
    );
    _transactions.insert(0, confirmed);
    return confirmed;
  }

  @override
  Future<List<TransactionRecord>> fetchSalesHistory({
    String? dari,
    String? sampai,
    String? query,
    int page = 1,
    int perPage = 50,
    required List<PaymentMethodOption> knownMethods,
  }) async {
    _checkOnline();
    return List<TransactionRecord>.from(_transactions);
  }

  @override
  Future<TransactionRecord> fetchSaleDetail(
    int serverId, {
    required List<PaymentMethodOption> knownMethods,
  }) async {
    _checkOnline();
    return _transactions.firstWhere(
      (t) => t.serverId == serverId,
      orElse: () => throw const ApiException(
        statusCode: 404,
        message: 'Transaksi tidak ditemukan.',
      ),
    );
  }

  @override
  Future<LaporanKasirHarianDto?> fetchDailyReport({
    required String tanggal,
    int? idUser,
  }) async {
    _checkOnline();
    return null; // Mock mode uses local transactions directly
  }

  @override
  Future<Product> createProduct(
    Product product, {
    String? localImagePath,
  }) async {
    _checkOnline();
    for (final list in _productsByKios.values) {
      list.insert(0, product);
    }
    return product;
  }

  @override
  Future<Product> updateProduct(
    Product product, {
    String? localImagePath,
  }) async {
    _checkOnline();
    for (final list in _productsByKios.values) {
      final idx = list.indexWhere((p) => p.id == product.id);
      if (idx != -1) list[idx] = product;
    }
    return product;
  }

  @override
  Future<void> deleteProduct(String productId) async {
    _checkOnline();
    for (final list in _productsByKios.values) {
      list.removeWhere((p) => p.id == productId);
    }
  }
}
