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
  final List<WarehouseLocation> _warehouses = const [
    WarehouseLocation(
      id: 'gudang-1',
      name: 'Gudang Utama',
      address: 'Jl. Distribusi Raya No. 1',
    ),
    WarehouseLocation(
      id: 'gudang-2',
      name: 'Gudang Utara',
      address: 'Jl. Logistik Utara No. 9',
    ),
  ];
  final List<ExpenseCategory> _expenseCategories = const [
    ExpenseCategory(id: 'kat-1', name: 'Plastik & Kemasan'),
    ExpenseCategory(id: 'kat-2', name: 'Es Batu & Pendingin'),
    ExpenseCategory(id: 'kat-3', name: 'Transportasi / Parkir'),
    ExpenseCategory(id: 'kat-4', name: 'Operasional Lainnya'),
  ];
  final List<CashExpenseRecord> _expenses = [];
  final List<ShiftRecord> _shifts = [];
  final List<OpnameRecord> _opnames = [];
  final List<WarehouseRequest> _requests =
      List<WarehouseRequest>.from(createDemoWarehouseRequests());
  ShiftRecord? _activeShift;
  int _serverIdSeq = 500;
  int _invoiceSeq = 113;
  int _shiftSeq = 1;
  int _expenseSeq = 1;
  int _opnameSeq = 1;
  int _requestSeq = 4;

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
  Future<EmployeeUser> verifySuperAdmin({
    required String email,
    required String password,
    String? customBaseUrl,
  }) async {
    _checkOnline();
    final u = email.trim().toLowerCase();
    final p = password.trim();
    if ((u == 'developer@bakul.test' || u == 'superadmin') &&
        (p == 'password' || p == '123')) {
      return const EmployeeUser(
        id: 'u-super-admin',
        name: 'Developer',
        username: 'developer',
        email: 'developer@bakul.test',
        phone: '-',
        role: UserRole.admin,
        password: '',
        roleName: 'Super Admin',
      );
    }
    for (final user in _users) {
      if ((user.username.toLowerCase() == u || user.email.toLowerCase() == u) &&
          user.password == p) {
        return user;
      }
    }
    throw const ApiException(
      statusCode: 422,
      message: 'Email atau password salah.',
    );
  }

  @override
  Future<MasterDataSnapshot> fetchMasterData({String? activeKiosId}) async {
    _checkOnline();
    fetchMasterCallCount++;
    final effectiveKios = activeKiosId ?? _kiosList.first.id;
    return MasterDataSnapshot(
      kiosList: List<KiosLocation>.from(_kiosList),
      warehouseList: List<WarehouseLocation>.from(_warehouses),
      paymentMethods: List<PaymentMethodOption>.from(_methods),
      customers: List<Customer>.from(_customers),
      products: List<Product>.from(_ensureKiosProducts(effectiveKios)),
      expenseCategories: List<ExpenseCategory>.from(_expenseCategories),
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
  Future<void> deleteCustomer(String id) async {
    _checkOnline();
    _customers.removeWhere((c) => c.id == id);
  }

  @override
  Future<TransactionRecord> cancelSale(
    int serverId, {
    required String reason,
    int? refundMethodId,
    required List<PaymentMethodOption> knownMethods,
  }) async {
    _checkOnline();
    final idx = _transactions.indexWhere((t) => t.serverId == serverId);
    if (idx == -1) {
      throw const ApiException(statusCode: 404, message: 'Transaksi tidak ditemukan.');
    }
    final updated = _transactions[idx].copyWith(
      isCancelled: true,
      cancelReason: reason,
    );
    _transactions[idx] = updated;
    return updated;
  }

  @override
  Future<TransactionRecord> returnSale(
    int serverId, {
    required String reason,
    int? refundMethodId,
    required List<Map<String, dynamic>> items,
    required List<PaymentMethodOption> knownMethods,
  }) async {
    _checkOnline();
    final idx = _transactions.indexWhere((t) => t.serverId == serverId);
    if (idx == -1) {
      throw const ApiException(statusCode: 404, message: 'Transaksi tidak ditemukan.');
    }
    final tx = _transactions[idx];
    int addedReturnVal = 0;
    final updatedItems = tx.items.map((ci) {
      for (final r in items) {
        if (r['id_penjualan_detail'] == ci.detailId) {
          final qty = (r['jumlah'] as num).toInt();
          addedReturnVal += ci.isWeighted
              ? (ci.price * qty / 1000).round()
              : ci.price * qty;
          return ci.copyWith(returnedApiQty: ci.returnedApiQty + qty);
        }
      }
      return ci;
    }).toList();
    final updated = tx.copyWith(
      items: updatedItems,
      totalReturned: tx.totalReturned + addedReturnVal,
    );
    _transactions[idx] = updated;
    return updated;
  }

  @override
  Future<ShiftRecord?> fetchActiveShift() async {
    _checkOnline();
    return _activeShift;
  }

  @override
  Future<ShiftRecord> openShift({
    int? lokasiId,
    required int openingCash,
  }) async {
    _checkOnline();
    final me = await fetchMe();
    final kios = _kiosList.first;
    final shift = ShiftRecord(
      id: _shiftSeq++,
      userId: me.id,
      userName: me.name,
      lokasiId: lokasiId?.toString() ?? kios.id,
      lokasiName: kios.name,
      openedAt: DateTime.now(),
      openingCash: openingCash,
    );
    _activeShift = shift;
    _shifts.insert(0, shift);
    return shift;
  }

  @override
  Future<ShiftRecord> closeShift(
    int shiftId, {
    required int actualCash,
    String? note,
  }) async {
    _checkOnline();
    final target = _activeShift ??
        _shifts.firstWhere(
          (s) => s.id == shiftId,
          orElse: () => throw const ApiException(
            statusCode: 404,
            message: 'Shift tidak ditemukan.',
          ),
        );
    final expected = target.openingCash;
    final closed = ShiftRecord(
      id: target.id,
      userId: target.userId,
      userName: target.userName,
      lokasiId: target.lokasiId,
      lokasiName: target.lokasiName,
      openedAt: target.openedAt,
      openingCash: target.openingCash,
      closedAt: DateTime.now(),
      closedByName: target.userName,
      expectedCash: expected,
      actualCash: actualCash,
      difference: actualCash - expected,
      note: note,
      recap: ShiftRecap(
        perMethod: const [],
        transactionCount: 0,
        cashIn: 0,
        cashOut: 0,
        cashExpenses: 0,
        expectedCash: expected,
      ),
    );
    if (_activeShift?.id == shiftId) _activeShift = null;
    final idx = _shifts.indexWhere((s) => s.id == shiftId);
    if (idx != -1) _shifts[idx] = closed;
    return closed;
  }

  @override
  Future<List<ShiftRecord>> fetchShiftHistory({int? lokasiId}) async {
    _checkOnline();
    return List<ShiftRecord>.from(_shifts);
  }

  @override
  Future<ShiftRecord> fetchShiftDetail(int shiftId) async {
    _checkOnline();
    return _shifts.firstWhere(
      (s) => s.id == shiftId,
      orElse: () => throw const ApiException(
        statusCode: 404,
        message: 'Shift tidak ditemukan.',
      ),
    );
  }

  @override
  Future<List<WarehouseRequest>> fetchWarehouseRequests({
    int? lokasiId,
    String? status,
    String? updatedSince,
  }) async {
    _checkOnline();
    return List<WarehouseRequest>.from(_requests);
  }

  @override
  Future<WarehouseRequest> createWarehouseRequest(WarehouseRequest draft) async {
    _checkOnline();
    final created = draft.copyWith(
      id: '#REQ-${(_requestSeq++).toString().padLeft(3, '0')}',
      serverId: 100 + _requestSeq,
      isPendingSync: false,
    );
    _requests.insert(0, created);
    return created;
  }

  @override
  Future<WarehouseRequest> cancelWarehouseRequest(
    int serverId, {
    String? reason,
  }) async {
    _checkOnline();
    final idx = _requests.indexWhere((r) => r.serverId == serverId);
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Permintaan tidak ditemukan.',
      );
    }
    final cancelled = _requests[idx].copyWith(
      status: RequestStatus.cancelled,
      reason: reason,
    );
    _requests[idx] = cancelled;
    return cancelled;
  }

  @override
  Future<List<WarehouseLocation>> fetchWarehouses() async {
    _checkOnline();
    return List<WarehouseLocation>.from(_warehouses);
  }

  @override
  Future<Map<String, double>> fetchWarehouseStockMap(String warehouseId) async {
    _checkOnline();
    final factor = warehouseId == 'gudang-2' ? 0.6 : 1.0;
    return {
      for (final p in kDefaultProducts)
        p.id: double.parse((p.warehouseStock * factor).toStringAsFixed(2)),
    };
  }

  @override
  Future<List<OpnameBatchItem>> fetchOpnameBatches(int lokasiId) async {
    _checkOnline();
    final prods = _ensureKiosProducts(_kiosList.first.id);
    return prods
        .where((p) => p.stock > 0)
        .map(
          (p) => OpnameBatchItem(
            barangId: int.tryParse(p.id) ?? p.id.hashCode.abs() % 10000,
            barcode: p.barcode,
            barangName: p.name,
            satuanKecil: p.isWeighted ? 'gram' : p.unit,
            isWeighted: p.isWeighted,
            systemStock:
                p.isWeighted ? (p.stock * 1000).round() : p.stock.round(),
          ),
        )
        .toList();
  }

  @override
  Future<List<OpnameRecord>> fetchOpnameHistory({int? lokasiId}) async {
    _checkOnline();
    return List<OpnameRecord>.from(_opnames);
  }

  @override
  Future<OpnameRecord> submitOpname({
    required int lokasiId,
    String? note,
    required List<Map<String, dynamic>> items,
  }) async {
    _checkOnline();
    final record = OpnameRecord(
      id: _opnameSeq++,
      noOpname: 'OPN-2026-${_opnameSeq.toString().padLeft(4, '0')}',
      date: DateTime.now(),
      lokasiName: _kiosList.first.name,
      userName: 'Admin',
      note: note ?? '',
      valueDiff: 0,
    );
    _opnames.insert(0, record);
    return record;
  }

  @override
  Future<List<ExpenseCategory>> fetchExpenseCategories() async {
    _checkOnline();
    return List<ExpenseCategory>.from(_expenseCategories);
  }

  @override
  Future<List<CashExpenseRecord>> fetchCashExpenses({int? lokasiId}) async {
    _checkOnline();
    return List<CashExpenseRecord>.from(_expenses);
  }

  @override
  Future<CashExpenseRecord> createCashExpense({
    required String date,
    required int categoryId,
    int? lokasiId,
    required int amount,
    String? description,
    required int paymentMethodId,
  }) async {
    _checkOnline();
    final cat = _expenseCategories.firstWhere(
      (c) => c.id == categoryId.toString(),
      orElse: () => _expenseCategories.first,
    );
    final rec = CashExpenseRecord(
      id: _expenseSeq++,
      date: date,
      categoryId: cat.id,
      categoryName: cat.name,
      lokasiName: _kiosList.first.name,
      amount: amount,
      description: description ?? '',
      paymentMethodName: 'Tunai',
      fromCashDrawer: true,
      userName: 'Kasir',
      recordedAt: DateTime.now(),
    );
    _expenses.insert(0, rec);
    return rec;
  }

  @override
  Future<CashExpenseRecord> cancelCashExpense(
    int id, {
    required String reason,
  }) async {
    _checkOnline();
    final idx = _expenses.indexWhere((e) => e.id == id);
    if (idx == -1) {
      throw const ApiException(statusCode: 404, message: 'Biaya tidak ditemukan.');
    }
    final old = _expenses[idx];
    final updated = CashExpenseRecord(
      id: old.id,
      date: old.date,
      categoryId: old.categoryId,
      categoryName: old.categoryName,
      lokasiName: old.lokasiName,
      amount: old.amount,
      description: old.description,
      paymentMethodName: old.paymentMethodName,
      fromCashDrawer: old.fromCashDrawer,
      userName: old.userName,
      recordedAt: old.recordedAt,
      isCancelled: true,
      cancelReason: reason,
      canCancel: false,
    );
    _expenses[idx] = updated;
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
    final now = DateTime.now();
    final ymd =
        '${now.year.toString().padLeft(4, '0')}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final inv = 'RTL-$ymd-${(_invoiceSeq++).toString().padLeft(5, '0')}';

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
