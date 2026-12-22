import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/default_products.dart';
import '../models/pos_models.dart';
import '../models/shortcut_config.dart';
import '../utils/formatters.dart';

enum ScannerFlashState { idle, success, error }

class LoginAttemptResult {
  final bool success;
  final bool blockedByRole;
  final String? errorMessage;

  const LoginAttemptResult({
    required this.success,
    this.blockedByRole = false,
    this.errorMessage,
  });
}

class PosController extends ChangeNotifier {
  PosController({
    EmployeeUser? initialUser,
    KiosLocation? initialKios,
  }) {
    _users = List<EmployeeUser>.from(kDemoUsers);
    _kiosList = List<KiosLocation>.from(kDemoKiosList);
    _paymentMethods = List<PaymentMethodOption>.from(kDemoPaymentMethods);
    _customers = createDemoCustomers();
    _products = List<Product>.from(kDefaultProducts);
    _transactions = createDemoTransactions();
    _stockLogs = createDemoStockLogs();
    _warehouseRequests = createDemoWarehouseRequests();
    _shortcuts = Map<PosShortcutAction, ShortcutCombo>.from(_defaultShortcuts);
    _trxCounter = 113;
    _requestCounter = _warehouseRequests.length + 1;
    _selectedPaymentMethodId = _paymentMethods.first.id;

    if (initialUser != null) {
      _currentUser = initialUser;
      _loggedInAt = DateTime.now();
      if (initialKios != null) {
        _activeKios = initialKios;
        _products = productsForKios(initialKios.id);
      } else {
        _needsKiosSelection = true;
      }
    }
  }

  late List<EmployeeUser> _users;
  late List<KiosLocation> _kiosList;
  late List<PaymentMethodOption> _paymentMethods;
  late List<Customer> _customers;
  late List<Product> _products;
  late List<TransactionRecord> _transactions;
  late List<StockMutationLog> _stockLogs;
  late List<WarehouseRequest> _warehouseRequests;
  final Map<PosShortcutAction, ShortcutCombo> _defaultShortcuts =
      createDefaultShortcuts();
  late Map<PosShortcutAction, ShortcutCombo> _shortcuts;
  final List<HeldOrder> _heldOrders = [];
  final List<CartItem> _cart = [];
  final List<PosToastMessage> _toasts = [];

  // Auth, Server URL, Kios & Connection state (in-memory UI prototype)
  String _serverUrl = kDefaultServerUrl;
  EmployeeUser? _currentUser;
  DateTime? _loggedInAt;
  KiosLocation? _activeKios;
  bool _needsKiosSelection = false;
  ConnectionStatus _connectionStatus = ConnectionStatus.online;
  bool _isSyncing = false;
  bool _sessionExpired = false;

  AppPage _currentPage = AppPage.pos;
  int _requestCounter = 4;
  int _trxCounter = 113;
  int _toastSeq = 0;
  String _activeCategory = 'all';
  String _searchQuery = '';
  bool _weightedOnly = false;
  bool _scanBeepEnabled = true;
  String _lastScannedCode = '';
  String? _lastAddedProductId;
  int _selectedProductIndex = 0;
  String? _selectedCartProductId;
  ScannerFlashState _scannerFlash = ScannerFlashState.idle;
  Customer? _selectedCustomer;
  String _transactionNote = '';
  DiscountState _discount = const DiscountState();
  DiscountState _tax = const DiscountState(mode: DiscountMode.pct);
  DiscountState _service = const DiscountState(mode: DiscountMode.pct);
  late String _selectedPaymentMethodId;

  Timer? _flashTimer;
  Timer? _highlightTimer;
  Timer? _syncTimer;
  final Map<int, Timer> _toastTimers = {};

  // Auth & Environment Getters
  String get serverUrl => _serverUrl;
  EmployeeUser? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  DateTime? get loggedInAt => _loggedInAt;
  KiosLocation? get activeKios => _activeKios;
  bool get needsKiosSelection => _needsKiosSelection;
  ConnectionStatus get connectionStatus => _connectionStatus;
  bool get isSyncing => _isSyncing;
  bool get sessionExpired => _sessionExpired;
  List<EmployeeUser> get demoUsers => List.unmodifiable(_users);
  List<KiosLocation> get kiosList => List.unmodifiable(_kiosList);
  List<Customer> get customers => List.unmodifiable(_customers);
  List<PaymentMethodOption> get paymentMethods =>
      List.unmodifiable(_paymentMethods);

  String get cashierName => _currentUser?.name ?? 'Kasir';
  String get cashierId => _currentUser?.id ?? 'u-kasir-1';
  UserRole get currentRole => _currentUser?.role ?? UserRole.kasir;
  bool get isAdmin => currentRole.isAdmin;

  // Existing Data Getters
  List<Product> get products => List.unmodifiable(_products);
  List<TransactionRecord> get transactions => List.unmodifiable(_transactions);
  List<StockMutationLog> get stockLogs => List.unmodifiable(_stockLogs);
  List<WarehouseRequest> get warehouseRequests =>
      List.unmodifiable(_warehouseRequests);
  List<HeldOrder> get heldOrders => List.unmodifiable(
        _activeKios == null
            ? _heldOrders
            : _heldOrders.where((h) => h.kiosId == _activeKios!.id),
      );
  List<CartItem> get cart => List.unmodifiable(_cart);
  List<PosToastMessage> get toasts => List.unmodifiable(_toasts);

  AppPage get currentPage => _currentPage;
  String get activeCategory => _activeCategory;
  String get searchQuery => _searchQuery;
  bool get weightedOnly => _weightedOnly;
  bool get scanBeepEnabled => _scanBeepEnabled;
  String get lastScannedCode => _lastScannedCode;
  String? get lastAddedProductId => _lastAddedProductId;
  int get selectedProductIndex => _selectedProductIndex;
  String? get selectedCartProductId => _selectedCartProductId;
  ScannerFlashState get scannerFlash => _scannerFlash;

  Customer? get selectedCustomer => _selectedCustomer;
  String get customerName => _selectedCustomer?.name ?? '';
  String get customerDisplayName =>
      _selectedCustomer?.name ?? 'Pelanggan Umum';
  String get transactionNote => _transactionNote;

  DiscountState get discount => _discount;
  DiscountState get tax => _tax;
  DiscountState get service => _service;

  PaymentMethodOption get selectedPaymentMethod {
    for (final m in _paymentMethods) {
      if (m.id == _selectedPaymentMethodId) return m;
    }
    return _paymentMethods.first;
  }

  int get lowStockAlertCount => _products
      .where((p) => p.isActive && p.stockStatus != StockStatus.safe)
      .length;

  int get activeWarehouseRequestCount => _warehouseRequests
      .where((r) => r.status != RequestStatus.received)
      .length;

  String get currentOrderCode =>
      'INV-2026-${_trxCounter.toString().padLeft(4, '0')}';

  // Unique cashiers for Admin filter in Daily Report
  List<({String id, String name})> get knownCashiers {
    final map = <String, String>{};
    for (final u in _users) {
      if (u.role.canAccessPos) {
        map[u.id] = u.name;
      }
    }
    for (final t in _transactions) {
      map[t.cashierId] = t.cashierName;
    }
    return map.entries.map((e) => (id: e.key, name: e.value)).toList();
  }

  // Server URL settings (in-memory UI)
  void setServerUrl(String url) {
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (clean.isEmpty) return;
    _serverUrl = clean;
    notifyListeners();
    showToast('Server URL diperbarui ke $_serverUrl');
  }

  // Auth Actions (in-memory UI prototype)
  LoginAttemptResult login({
    required String username,
    required String password,
  }) {
    final u = username.trim().toLowerCase();
    final p = password.trim();

    if (u.isEmpty || p.isEmpty) {
      return const LoginAttemptResult(
        success: false,
        errorMessage: 'Username dan password wajib diisi.',
      );
    }

    EmployeeUser? matched;
    for (final user in _users) {
      if (user.username.toLowerCase() == u || user.email.toLowerCase() == u) {
        matched = user;
        break;
      }
    }

    if (matched == null || matched.password != p) {
      return const LoginAttemptResult(
        success: false,
        errorMessage: 'Username atau password salah. Coba akun demo di bawah.',
      );
    }

    // Role Guard: Gudang accounts are forbidden from entering POS Cashier mode
    if (!matched.role.canAccessPos) {
      return const LoginAttemptResult(
        success: false,
        blockedByRole: true,
        errorMessage:
            'Akses ditolak: Akun dengan role Gudang tidak dapat masuk ke mode Kasir Kios. Silakan gunakan Web Backoffice (bakul-backend-web).',
      );
    }

    _currentUser = matched;
    _loggedInAt = DateTime.now();
    _sessionExpired = false;
    _connectionStatus = ConnectionStatus.online;
    _currentPage = AppPage.pos;
    _activeKios = null;
    _needsKiosSelection = true;
    resetCurrentCart(silent: true);
    notifyListeners();
    return const LoginAttemptResult(success: true);
  }

  String? changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) {
    final user = _currentUser;
    if (user == null) return 'Sesi tidak ditemukan.';
    if (oldPassword.trim() != user.password) {
      return 'Password lama tidak sesuai.';
    }
    if (newPassword.trim().length < 3) {
      return 'Password baru minimal 3 karakter.';
    }
    if (newPassword.trim() != confirmPassword.trim()) {
      return 'Konfirmasi password baru tidak cocok.';
    }
    final updated = user.copyWith(password: newPassword.trim());
    _currentUser = updated;
    final idx = _users.indexWhere((u) => u.id == user.id);
    if (idx != -1) {
      _users[idx] = updated;
    }
    notifyListeners();
    showToast('Password berhasil diperbarui (simulasi UI)');
    return null;
  }

  void logout({bool showNotice = true}) {
    _currentUser = null;
    _loggedInAt = null;
    _activeKios = null;
    _needsKiosSelection = false;
    _sessionExpired = false;
    _currentPage = AppPage.pos;
    resetCurrentCart(silent: true);
    notifyListeners();
    if (showNotice) {
      showToast('Anda telah keluar dari sesi kasir');
    }
  }

  // Kios selection
  void selectKios(KiosLocation kios) {
    final changed = _activeKios?.id != kios.id;
    _activeKios = kios;
    _needsKiosSelection = false;
    if (changed) {
      _products = productsForKios(kios.id);
      _activeCategory = 'all';
      _searchQuery = '';
      _selectedProductIndex = 0;
      resetCurrentCart(silent: true);
    }
    notifyListeners();
    showToast('Kios aktif: ${kios.name} (${kios.code})');
  }

  // Connection & UI State Simulators (no real network)
  void simulateRefresh({String? label}) {
    _syncTimer?.cancel();
    _isSyncing = true;
    _connectionStatus = ConnectionStatus.loading;
    notifyListeners();
    _syncTimer = Timer(const Duration(milliseconds: 550), () {
      _isSyncing = false;
      _connectionStatus = ConnectionStatus.online;
      notifyListeners();
      if (label != null) {
        showToast(label);
      }
    });
  }

  void setConnectionStatus(ConnectionStatus status) {
    _syncTimer?.cancel();
    _isSyncing = status == ConnectionStatus.loading;
    _connectionStatus = status;
    if (status == ConnectionStatus.sessionExpired) {
      _sessionExpired = true;
    }
    notifyListeners();
  }

  void triggerSessionExpired() {
    _syncTimer?.cancel();
    _isSyncing = false;
    _connectionStatus = ConnectionStatus.sessionExpired;
    _sessionExpired = true;
    notifyListeners();
  }

  void resolveSessionExpiredToLogin() {
    _sessionExpired = false;
    _connectionStatus = ConnectionStatus.online;
    logout(showNotice: false);
  }

  // Navigation (6 pages: Kasir, Produk, Stok Kios, Permintaan Gudang, Stok Gudang, Laporan)
  void setPage(AppPage page) {
    if (_currentPage == page) return;
    _currentPage = page;
    notifyListeners();
  }

  // Totals (API v1 supports Discount only; Tax & Service kept 0)
  CartTotals computeTotalsFor({
    DiscountState? discountOverride,
    DiscountState? taxOverride,
    DiscountState? serviceOverride,
  }) {
    final disc = discountOverride ?? _discount;
    final subtotal = _cart.fold<int>(0, (sum, item) => sum + item.subtotal);
    int discountAmount = 0;
    if (disc.enabled && disc.value > 0) {
      if (disc.mode == DiscountMode.pct) {
        final pct = disc.value.clamp(0, 100);
        discountAmount = ((subtotal * pct) / 100).round();
      } else {
        discountAmount = disc.value.round().clamp(0, subtotal);
      }
    }

    final total = (subtotal - discountAmount).clamp(0, 999999999);
    return CartTotals(
      subtotal: subtotal,
      discountAmount: discountAmount,
      serviceAmount: 0,
      taxAmount: 0,
      total: total,
    );
  }

  CartTotals get totals => computeTotalsFor();

  int countForCategory(String categoryId) {
    final active = _products.where((p) => p.isActive);
    if (categoryId == 'all') return active.length;
    return active.where((p) => p.category == categoryId).length;
  }

  List<Product> get filteredProducts {
    final q = _searchQuery.trim().toLowerCase();
    return _products.where((p) {
      if (!p.isActive) return false;
      if (_activeCategory != 'all' && p.category != _activeCategory) {
        return false;
      }
      if (_weightedOnly && !p.isWeighted) return false;
      if (q.isNotEmpty) {
        return p.name.toLowerCase().contains(q) ||
            p.sku.toLowerCase().contains(q) ||
            p.barcode.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  CartItem? findCartItem(String productId) {
    for (final item in _cart) {
      if (item.productId == productId) return item;
    }
    return null;
  }

  Product? findProduct(String productId) {
    for (final p in _products) {
      if (p.id == productId) return p;
    }
    return null;
  }

  // Customer Management (in-memory UI)
  void selectCustomer(Customer? customer) {
    _selectedCustomer = customer;
    notifyListeners();
  }

  Customer saveCustomer({
    String? editId,
    required String name,
    String phone = '',
    String address = '',
    String note = '',
    bool selectAfterSave = true,
  }) {
    final cleanName = name.trim();
    if (editId != null && editId.isNotEmpty) {
      final idx = _customers.indexWhere((c) => c.id == editId);
      if (idx != -1) {
        final updated = _customers[idx].copyWith(
          name: cleanName,
          phone: phone.trim(),
          address: address.trim(),
          note: note.trim(),
        );
        _customers[idx] = updated;
        if (_selectedCustomer?.id == editId || selectAfterSave) {
          _selectedCustomer = updated;
        }
        notifyListeners();
        showToast('Data pelanggan "$cleanName" diperbarui');
        return updated;
      }
    }

    final created = Customer(
      id: 'cust-${DateTime.now().millisecondsSinceEpoch}',
      name: cleanName,
      phone: phone.trim(),
      address: address.trim(),
      note: note.trim(),
    );
    _customers.insert(0, created);
    if (selectAfterSave) {
      _selectedCustomer = created;
    }
    notifyListeners();
    showToast('Pelanggan "$cleanName" ditambahkan');
    return created;
  }

  void setTransactionNote(String note) {
    if (_transactionNote == note) return;
    _transactionNote = note;
    notifyListeners();
  }

  void setPaymentMethodOption(PaymentMethodOption option) {
    if (_selectedPaymentMethodId == option.id) return;
    _selectedPaymentMethodId = option.id;
    notifyListeners();
  }

  void selectPaymentMethodByIndex(int index) {
    if (index < 0 || index >= _paymentMethods.length) return;
    final opt = _paymentMethods[index];
    setPaymentMethodOption(opt);
    showToast('Metode bayar: ${opt.name}');
  }

  // Customizable keyboard shortcuts
  ShortcutCombo shortcutFor(PosShortcutAction action) =>
      _shortcuts[action] ?? _defaultShortcuts[action]!;

  String shortcutLabel(PosShortcutAction action) =>
      shortcutFor(action).displayLabel;

  bool isShortcutCustomized(PosShortcutAction action) =>
      !shortcutFor(action).sameBinding(_defaultShortcuts[action]!);

  int get customizedShortcutCount =>
      PosShortcutAction.values.where(isShortcutCustomized).length;

  PosShortcutAction? findShortcutConflict(
    PosShortcutAction target,
    ShortcutCombo combo,
  ) {
    for (final entry in _shortcuts.entries) {
      if (entry.key != target && entry.value.sameBinding(combo)) {
        return entry.key;
      }
    }
    return null;
  }

  String? updateShortcut(PosShortcutAction action, ShortcutCombo combo) {
    final conflict = findShortcutConflict(action, combo);
    if (conflict != null) {
      return 'Tombol "${combo.displayLabel}" sudah dipakai untuk "${conflict.label}"';
    }
    _shortcuts[action] = combo;
    notifyListeners();
    showToast('Shortcut "${action.label}" diubah ke ${combo.displayLabel}');
    return null;
  }

  void resetShortcut(PosShortcutAction action) {
    final def = _defaultShortcuts[action]!;
    _shortcuts[action] = def;
    notifyListeners();
    showToast('Shortcut "${action.label}" dikembalikan ke ${def.displayLabel}');
  }

  void resetAllShortcuts() {
    _shortcuts = Map<PosShortcutAction, ShortcutCombo>.from(_defaultShortcuts);
    notifyListeners();
    showToast('Semua pintasan keyboard dikembalikan ke default');
  }

  // Catalog keyboard selection
  Product? get selectedCatalogProduct {
    final list = filteredProducts;
    if (list.isEmpty) return null;
    final idx = _selectedProductIndex.clamp(0, list.length - 1);
    return list[idx];
  }

  void setSelectedProductIndex(int index) {
    final list = filteredProducts;
    if (list.isEmpty) {
      _selectedProductIndex = 0;
      return;
    }
    final clamped = index.clamp(0, list.length - 1);
    if (_selectedProductIndex == clamped) return;
    _selectedProductIndex = clamped;
    notifyListeners();
  }

  void moveCatalogSelection(int delta) {
    final list = filteredProducts;
    if (list.isEmpty) return;
    final current = _selectedProductIndex.clamp(0, list.length - 1);
    final next = (current + delta).clamp(0, list.length - 1);
    if (next != _selectedProductIndex) {
      _selectedProductIndex = next;
      notifyListeners();
    }
  }

  // Cart keyboard selection
  CartItem? get selectedCartItem {
    if (_cart.isEmpty) return null;
    if (_selectedCartProductId != null) {
      for (final item in _cart) {
        if (item.productId == _selectedCartProductId) return item;
      }
    }
    return _cart.last;
  }

  void selectCartProduct(String productId) {
    if (_selectedCartProductId == productId) return;
    _selectedCartProductId = productId;
    notifyListeners();
  }

  void moveCartSelection(int delta) {
    if (_cart.isEmpty) return;
    final currentIdx = _cart.indexWhere(
      (c) => c.productId == selectedCartItem?.productId,
    );
    final base = currentIdx == -1 ? _cart.length - 1 : currentIdx;
    final next = (base + delta).clamp(0, _cart.length - 1);
    _selectedCartProductId = _cart[next].productId;
    notifyListeners();
  }

  void stepSelectedCartItem(int sign) {
    final item = selectedCartItem;
    if (item == null) return;
    if (item.isWeighted) {
      adjustWeightQty(item.productId, sign > 0 ? 0.25 : -0.25);
    } else {
      adjustUnitQty(item.productId, sign > 0 ? 1 : -1);
    }
  }

  void removeSelectedCartItem() {
    final item = selectedCartItem;
    if (item == null) return;
    removeCartItem(item.productId);
  }

  // Catalog filters
  void setCategory(String categoryId) {
    if (_activeCategory == categoryId) return;
    _activeCategory = categoryId;
    _selectedProductIndex = 0;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _selectedProductIndex = 0;
    notifyListeners();
  }

  void setWeightedOnly(bool value) {
    if (_weightedOnly == value) return;
    _weightedOnly = value;
    _selectedProductIndex = 0;
    notifyListeners();
  }

  void resetFilters() {
    _activeCategory = 'all';
    _searchQuery = '';
    _weightedOnly = false;
    _selectedProductIndex = 0;
    notifyListeners();
  }

  void setScanBeepEnabled(bool value) {
    _scanBeepEnabled = value;
    notifyListeners();
  }

  // Discount only (API v1)
  void removeDiscount() {
    _discount = const DiscountState();
    notifyListeners();
  }

  void setCharge(
    ChargeTab tab, {
    required bool enabled,
    required DiscountMode mode,
    required double value,
  }) {
    final safeVal = value < 0 ? 0.0 : value;
    final next = DiscountState(
      enabled: enabled && safeVal > 0,
      mode: mode,
      value: enabled ? safeVal : 0,
    );
    if (tab == ChargeTab.discount) {
      _discount = next;
    }
    notifyListeners();
  }

  void removeCharge(ChargeTab tab) {
    if (tab == ChargeTab.discount) {
      _discount = const DiscountState();
    }
    notifyListeners();
  }

  // Cart actions
  void addProductToCart(
    Product product, {
    double qty = 1,
    int? subtotalOverride,
    bool fromScan = false,
  }) {
    final addedSubtotal = subtotalOverride ?? (qty * product.price).round();
    final idx = _cart.indexWhere((c) => c.productId == product.id);
    if (idx != -1) {
      final existing = _cart[idx];
      final nextQty = product.isWeighted
          ? double.parse((existing.qty + qty).toStringAsFixed(4))
          : existing.qty + qty;
      final nextSubtotal = product.isWeighted
          ? existing.subtotal + addedSubtotal
          : (nextQty * existing.price).round();
      _cart[idx] = existing.copyWith(
        name: product.name,
        category: product.category,
        image: product.image,
        price: product.price,
        qty: nextQty,
        subtotal: nextSubtotal,
      );
    } else {
      _cart.add(
        CartItem(
          productId: product.id,
          name: product.name,
          category: product.category,
          image: product.image,
          saleType: product.saleType,
          unit: product.unit,
          price: product.price,
          qty: product.isWeighted ? double.parse(qty.toStringAsFixed(4)) : qty,
          subtotal: addedSubtotal,
        ),
      );
    }

    _selectedCartProductId = product.id;
    _triggerCartHighlight(product.id);
    notifyListeners();

    if (fromScan) {
      _triggerScannerFlash(ScannerFlashState.success);
      final qtyLabel = product.isWeighted
          ? '${formatCleanDecimal(qty)} kg'
          : '${qty.round()} ${product.unit}';
      showToast('Scan berhasil: ${product.name} (+$qtyLabel)');
    }
  }

  void setWeightedCartItem({
    required Product product,
    required double kg,
    required int subtotal,
    required bool editingExisting,
  }) {
    final idx = _cart.indexWhere((c) => c.productId == product.id);
    if (idx != -1) {
      final existing = _cart[idx];
      if (editingExisting) {
        _cart[idx] = existing.copyWith(
          qty: double.parse(kg.toStringAsFixed(4)),
          subtotal: subtotal,
        );
      } else {
        _cart[idx] = existing.copyWith(
          qty: double.parse((existing.qty + kg).toStringAsFixed(4)),
          subtotal: existing.subtotal + subtotal,
        );
      }
      _triggerCartHighlight(product.id);
      notifyListeners();
    } else {
      addProductToCart(product, qty: kg, subtotalOverride: subtotal);
    }
    showToast('${product.name} (${formatCleanDecimal(kg)} kg) diperbarui');
  }

  void adjustUnitQty(String productId, int delta) {
    final idx = _cart.indexWhere((c) => c.productId == productId);
    if (idx == -1) return;
    final item = _cart[idx];
    final nextQty = item.qty.round() + delta;
    if (nextQty <= 0) {
      _cart.removeAt(idx);
    } else {
      _cart[idx] = item.copyWith(
        qty: nextQty.toDouble(),
        subtotal: nextQty * item.price,
      );
    }
    notifyListeners();
  }

  void adjustWeightQty(String productId, double deltaKg) {
    final idx = _cart.indexWhere((c) => c.productId == productId);
    if (idx == -1) return;
    final item = _cart[idx];
    final nextQty = double.parse((item.qty + deltaKg).toStringAsFixed(4));
    if (nextQty <= 0) {
      _cart.removeAt(idx);
    } else {
      _cart[idx] = item.copyWith(
        qty: nextQty,
        subtotal: (nextQty * item.price).round(),
      );
    }
    notifyListeners();
  }

  void removeCartItem(String productId) {
    _cart.removeWhere((c) => c.productId == productId);
    if (_selectedCartProductId == productId) {
      _selectedCartProductId = _cart.isNotEmpty ? _cart.last.productId : null;
    }
    notifyListeners();
  }

  void resetCurrentCart({bool silent = true}) {
    _cart.clear();
    _selectedCartProductId = null;
    _selectedCustomer = null;
    _transactionNote = '';
    _discount = const DiscountState();
    _tax = const DiscountState(mode: DiscountMode.pct);
    _service = const DiscountState(mode: DiscountMode.pct);
    notifyListeners();
    if (!silent) {
      showToast('Keranjang dikosongkan');
    }
  }

  // Barcode Parsing (Standard EAN/UPC/SKU + Digital Scale 20/21/22)
  BarcodeMatchResult? parseAndFindBarcode(String rawCode) {
    final clean = rawCode.trim();
    if (clean.isEmpty) return null;
    final lower = clean.toLowerCase();

    for (final p in _products) {
      if (p.barcode.toLowerCase() == lower || p.sku.toLowerCase() == lower) {
        return BarcodeMatchResult(product: p, qty: 1);
      }
    }

    if (RegExp(r'^(20|21|22)\d{11}$').hasMatch(clean)) {
      final prefix = clean.substring(0, 2);
      final plu = clean.substring(2, 7);
      final valueNum = int.tryParse(clean.substring(7, 12)) ?? 0;

      Product? matched;
      for (final p in _products) {
        final skuDigits = p.sku.replaceAll(RegExp(r'\D'), '').padLeft(5, '0');
        if (p.plu == plu || p.barcode.endsWith(plu) || skuDigits == plu) {
          matched = p;
          break;
        }
      }

      if (matched != null && valueNum > 0) {
        if (prefix == '22') {
          final kg = valueNum / matched.price;
          return BarcodeMatchResult(
            product: matched,
            qty: kg,
            subtotalOverride: valueNum,
          );
        }
        final kg = valueNum / 1000.0;
        return BarcodeMatchResult(
          product: matched,
          qty: kg,
          subtotalOverride: (kg * matched.price).round(),
        );
      }
    }

    return null;
  }

  bool processBarcodeScan(
    String rawCode, {
    void Function(String unknownCode)? onUnknownBarcodeRegister,
  }) {
    final code = rawCode.trim();
    if (code.isEmpty) return false;

    _lastScannedCode = code;
    final match = parseAndFindBarcode(code);
    if (match != null) {
      addProductToCart(
        match.product,
        qty: match.qty,
        subtotalOverride: match.subtotalOverride,
        fromScan: true,
      );
      return true;
    }

    _triggerScannerFlash(ScannerFlashState.error);
    notifyListeners();
    final allowRegister = isAdmin && onUnknownBarcodeRegister != null;
    showToast(
      allowRegister
          ? 'Barcode "$code" belum terdaftar'
          : 'Barcode "$code" tidak ditemukan di katalog kios',
      isError: true,
      duration: const Duration(milliseconds: 4000),
      actionLabel: allowRegister ? 'Daftarkan Produk' : null,
      onAction: allowRegister ? () => onUnknownBarcodeRegister(code) : null,
    );
    return false;
  }

  // Checkout (in-memory UI prototype)
  TransactionRecord? completeSale({
    required PaymentMethodOption method,
    required int paidAmount,
    String transferReference = '',
  }) {
    if (_cart.isEmpty) return null;
    if (_connectionStatus == ConnectionStatus.offline) {
      showToast(
        'Sedang offline — aktifkan koneksi terlebih dahulu untuk menyelesaikan transaksi',
        isError: true,
      );
      return null;
    }

    final t = totals;
    final isCash = method.isCash;
    final finalPaid = isCash ? paidAmount : t.total;

    if (isCash && finalPaid < t.total) {
      showToast('Uang diterima masih kurang dari total tagihan', isError: true);
      return null;
    }

    final kios = _activeKios ?? _kiosList.first;
    final trx = TransactionRecord(
      id: currentOrderCode,
      timestamp: DateTime.now(),
      kiosId: kios.id,
      kiosName: kios.name,
      cashierId: cashierId,
      cashierName: cashierName,
      customerId: _selectedCustomer?.id,
      customerName: customerDisplayName,
      note: _transactionNote.trim(),
      items: List<CartItem>.from(_cart),
      subtotal: t.subtotal,
      discountAmount: t.discountAmount,
      total: t.total,
      paymentMethodId: method.id,
      paymentMethodName: method.name,
      paymentAccountNumber: method.accountNumber,
      isCashPayment: isCash,
      paidAmount: finalPaid,
      changeAmount: isCash ? finalPaid - t.total : 0,
      reference: !isCash ? transferReference.trim() : '',
    );

    _transactions.insert(0, trx);
    _trxCounter += 1;

    // Update visible in-memory stock after sale
    for (final sold in trx.items) {
      final pIdx = _products.indexWhere((p) => p.id == sold.productId);
      if (pIdx != -1) {
        final prod = _products[pIdx];
        final nextStock = double.parse(
          (prod.stock - sold.qty).clamp(0, 999999).toStringAsFixed(3),
        );
        final delta = double.parse((nextStock - prod.stock).toStringAsFixed(3));
        _products[pIdx] = prod.copyWith(stock: nextStock);
        _stockLogs.insert(
          0,
          StockMutationLog(
            id: 'LOG-${DateTime.now().millisecondsSinceEpoch}-${sold.productId}',
            timestamp: trx.timestamp,
            productId: prod.id,
            productName: prod.name,
            unit: prod.unit,
            isWeighted: prod.isWeighted,
            type: StockMutationType.sale,
            delta: delta,
            afterStock: nextStock,
            note: 'Penjualan ${trx.id} (${trx.cashierName})',
          ),
        );
      }
    }

    resetCurrentCart(silent: true);
    return trx;
  }

  // Hold & Resume orders (in-memory, scoped per kios)
  void holdCurrentOrder() {
    if (_cart.isEmpty) {
      showToast('Keranjang masih kosong, tidak ada pesanan untuk ditahan');
      return;
    }

    final kiosId = _activeKios?.id ?? _kiosList.first.id;
    final draft = HeldOrder(
      id: 'HOLD-${DateTime.now().millisecondsSinceEpoch}',
      savedAt: DateTime.now(),
      kiosId: kiosId,
      customerId: _selectedCustomer?.id,
      customerName: customerDisplayName,
      note: _transactionNote.trim(),
      items: List<CartItem>.from(_cart),
      discount: _discount,
      total: totals.total,
    );

    _heldOrders.insert(0, draft);
    resetCurrentCart(silent: true);
    showToast('Pesanan ${draft.customerName} disimpan ke Draft');
  }

  void resumeHeldOrder(String draftId) {
    final idx = _heldOrders.indexWhere((d) => d.id == draftId);
    if (idx == -1) return;
    final draft = _heldOrders.removeAt(idx);

    _cart
      ..clear()
      ..addAll(draft.items);
    if (draft.customerId != null) {
      _selectedCustomer = _customers.cast<Customer?>().firstWhere(
            (c) => c?.id == draft.customerId,
            orElse: () => null,
          );
    } else {
      _selectedCustomer = null;
    }
    _transactionNote = draft.note;
    _discount = draft.discount;
    notifyListeners();
    showToast('Melanjutkan pesanan ${draft.customerName}');
  }

  void deleteHeldOrder(String draftId) {
    _heldOrders.removeWhere((d) => d.id == draftId);
    notifyListeners();
  }

  // Admin-only Add / Edit / Toggle / Delete product (in-memory)
  void saveProduct({
    String? editId,
    required String name,
    required String category,
    required SaleType saleType,
    required String unit,
    required int price,
    String barcode = '',
    String sku = '',
    String image = '',
  }) {
    if (!isAdmin) {
      showToast('Hanya role Admin yang dapat mengelola master produk', isError: true);
      return;
    }
    final cleanUnit = saleType == SaleType.weight
        ? 'kg'
        : (unit.trim().isEmpty ? 'pcs' : unit.trim());

    if (editId != null && editId.isNotEmpty) {
      final idx = _products.indexWhere((p) => p.id == editId);
      if (idx != -1) {
        final existing = _products[idx];
        final updated = existing.copyWith(
          barcode: barcode.trim().isEmpty ? existing.barcode : barcode.trim(),
          sku: sku.trim().isEmpty ? existing.sku : sku.trim(),
          name: name.trim(),
          category: category,
          saleType: saleType,
          unit: cleanUnit,
          price: price,
          image: image.trim(),
        );
        _products[idx] = updated;

        final cartIdx = _cart.indexWhere((c) => c.productId == updated.id);
        if (cartIdx != -1) {
          final ci = _cart[cartIdx];
          _cart[cartIdx] = ci.copyWith(
            name: updated.name,
            category: updated.category,
            image: updated.image,
            saleType: updated.saleType,
            unit: updated.unit,
            price: updated.price,
            subtotal: (ci.qty * updated.price).round(),
          );
        }
      }
      notifyListeners();
      showToast('Produk "$name" berhasil diperbarui');
      return;
    }

    final nextNum = _products.length + 1;
    final padded3 = nextNum.toString().padLeft(3, '0');
    final padded5 = nextNum.toString().padLeft(5, '0');
    final newProduct = Product(
      id: 'p-custom-${DateTime.now().millisecondsSinceEpoch}',
      sku: sku.trim().isEmpty ? 'BRG-$padded3' : sku.trim(),
      barcode: barcode.trim().isEmpty ? '8991001$padded5' : barcode.trim(),
      plu: padded5,
      name: name.trim(),
      category: category,
      saleType: saleType,
      unit: cleanUnit,
      price: price,
      image: image.trim(),
    );

    _products.insert(0, newProduct);
    notifyListeners();
    showToast('Produk "$name" berhasil ditambahkan');
  }

  void toggleProductActive(String productId) {
    if (!isAdmin) return;
    final idx = _products.indexWhere((p) => p.id == productId);
    if (idx == -1) return;
    final p = _products[idx];
    final nextActive = !p.isActive;
    _products[idx] = p.copyWith(isActive: nextActive);
    notifyListeners();
    showToast(
      nextActive
          ? '"${p.name}" diaktifkan di katalog Kasir'
          : '"${p.name}" dinonaktifkan dari katalog Kasir',
    );
  }

  void deleteProduct(String productId) {
    if (!isAdmin) return;
    final idx = _products.indexWhere((p) => p.id == productId);
    if (idx == -1) return;
    final removed = _products.removeAt(idx);
    _cart.removeWhere((c) => c.productId == productId);
    notifyListeners();
    showToast('Produk "${removed.name}" dihapus dari master produk');
  }

  // Admin-only Kios Stock Adjustment (in-memory)
  void adjustStock({
    required String productId,
    required StockMutationType type,
    required double value,
    String note = '',
  }) {
    if (!isAdmin) {
      showToast('Hanya role Admin yang dapat mengubah stok kios', isError: true);
      return;
    }
    final idx = _products.indexWhere((p) => p.id == productId);
    if (idx == -1) return;
    final prod = _products[idx];
    double nextStock;
    double delta;

    switch (type) {
      case StockMutationType.restock:
        delta = value.abs();
        nextStock = prod.stock + delta;
        break;
      case StockMutationType.shrink:
        nextStock = (prod.stock - value.abs()).clamp(0, 999999);
        delta = nextStock - prod.stock;
        break;
      case StockMutationType.opname:
        nextStock = value.clamp(0, 999999);
        delta = nextStock - prod.stock;
        break;
      case StockMutationType.sale:
        nextStock = (prod.stock - value.abs()).clamp(0, 999999);
        delta = nextStock - prod.stock;
        break;
    }

    nextStock = double.parse(nextStock.toStringAsFixed(3));
    delta = double.parse(delta.toStringAsFixed(3));

    _products[idx] = prod.copyWith(stock: nextStock);
    _stockLogs.insert(
      0,
      StockMutationLog(
        id: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
        timestamp: DateTime.now(),
        productId: prod.id,
        productName: prod.name,
        unit: prod.unit,
        isWeighted: prod.isWeighted,
        type: type,
        delta: delta,
        afterStock: nextStock,
        note: note.trim().isEmpty ? '${type.label} oleh $cashierName' : note.trim(),
      ),
    );
    notifyListeners();
    showToast(
      'Stok "${prod.name}" diperbarui menjadi ${formatCleanDecimal(nextStock)} ${prod.unit}',
    );
  }

  void clearStockLogs() {
    if (!isAdmin) return;
    _stockLogs.clear();
    notifyListeners();
    showToast('Riwayat mutasi stok dibersihkan');
  }

  // Warehouse Request & Warehouse Stock Actions (in-memory; Kasir & Admin can request)
  void createWarehouseRequest({
    required List<WarehouseRequestItem> items,
    required RequestPriority priority,
    String note = '',
  }) {
    if (items.isEmpty) return;
    final code = '#REQ-${_requestCounter.toString().padLeft(3, '0')}';
    _requestCounter += 1;

    _warehouseRequests.insert(
      0,
      WarehouseRequest(
        id: code,
        createdAt: DateTime.now(),
        requestedBy: cashierName,
        priority: priority,
        status: RequestStatus.pending,
        items: List<WarehouseRequestItem>.from(items),
        note: note.trim().isEmpty
            ? 'Permintaan pengisian stok kios dari $cashierName'
            : note.trim(),
      ),
    );
    notifyListeners();
    showToast('Permintaan $code (${items.length} item) dikirim ke gudang');
  }

  void markRequestShipped(String requestId) {
    final idx = _warehouseRequests.indexWhere((r) => r.id == requestId);
    if (idx == -1) return;
    final req = _warehouseRequests[idx];
    _warehouseRequests[idx] = req.copyWith(status: RequestStatus.shipped);
    notifyListeners();
    showToast('Permintaan ${req.id} berstatus Dalam Pengiriman');
  }

  void receiveWarehouseRequest(String requestId) {
    final idx = _warehouseRequests.indexWhere((r) => r.id == requestId);
    if (idx == -1) return;
    final req = _warehouseRequests[idx];
    if (req.status == RequestStatus.received) return;

    _warehouseRequests[idx] = req.copyWith(status: RequestStatus.received);

    for (final item in req.items) {
      final pIdx = _products.indexWhere((p) => p.id == item.productId);
      if (pIdx != -1) {
        final prod = _products[pIdx];
        final nextStoreStock = double.parse(
          (prod.stock + item.qty).toStringAsFixed(3),
        );
        final nextWarehouseStock = double.parse(
          (prod.warehouseStock - item.qty)
              .clamp(0, 999999)
              .toStringAsFixed(3),
        );
        _products[pIdx] = prod.copyWith(
          stock: nextStoreStock,
          warehouseStock: nextWarehouseStock,
        );
        _stockLogs.insert(
          0,
          StockMutationLog(
            id: 'LOG-${DateTime.now().millisecondsSinceEpoch}-${prod.id}',
            timestamp: DateTime.now(),
            productId: prod.id,
            productName: prod.name,
            unit: prod.unit,
            isWeighted: prod.isWeighted,
            type: StockMutationType.restock,
            delta: item.qty,
            afterStock: nextStoreStock,
            note: 'Diterima dari Gudang (${req.id})',
          ),
        );
      }
    }

    notifyListeners();
    showToast('${req.id} diterima! Stok kios bertambah otomatis');
  }

  void cancelWarehouseRequest(String requestId) {
    final idx = _warehouseRequests.indexWhere((r) => r.id == requestId);
    if (idx == -1) return;
    final removed = _warehouseRequests.removeAt(idx);
    notifyListeners();
    showToast('Permintaan ${removed.id} dibatalkan');
  }

  void addWarehouseStock(String productId, double delta) {
    if (!isAdmin) return;
    final idx = _products.indexWhere((p) => p.id == productId);
    if (idx == -1) return;
    final prod = _products[idx];
    final nextWh = double.parse(
      (prod.warehouseStock + delta).clamp(0, 999999).toStringAsFixed(3),
    );
    _products[idx] = prod.copyWith(warehouseStock: nextWh);
    notifyListeners();
    showToast(
      'Stok gudang "${prod.name}" diperbarui: ${formatCleanDecimal(nextWh)} ${prod.unit}',
    );
  }

  // Toast notifications
  void showToast(
    String message, {
    bool isError = false,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(milliseconds: 2400),
  }) {
    final id = ++_toastSeq;
    _toasts.add(
      PosToastMessage(
        id: id,
        message: message,
        isError: isError,
        actionLabel: actionLabel,
        onAction: onAction,
      ),
    );
    if (_toasts.length > 3) {
      _toasts.removeAt(0);
    }
    notifyListeners();

    _toastTimers[id] = Timer(duration, () {
      _toastTimers.remove(id);
      dismissToast(id);
    });
  }

  void dismissToast(int id) {
    _toastTimers.remove(id)?.cancel();
    final before = _toasts.length;
    _toasts.removeWhere((t) => t.id == id);
    if (_toasts.length != before) {
      notifyListeners();
    }
  }

  void _triggerScannerFlash(ScannerFlashState state) {
    _scannerFlash = state;
    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(milliseconds: 550), () {
      _scannerFlash = ScannerFlashState.idle;
      notifyListeners();
    });
  }

  void _triggerCartHighlight(String productId) {
    _lastAddedProductId = productId;
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(milliseconds: 550), () {
      _lastAddedProductId = null;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _highlightTimer?.cancel();
    _syncTimer?.cancel();
    for (final timer in _toastTimers.values) {
      timer.cancel();
    }
    _toastTimers.clear();
    super.dispose();
  }
}
