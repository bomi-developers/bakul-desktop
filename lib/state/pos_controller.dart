import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/default_products.dart';
import '../models/pos_models.dart';
import '../models/shortcut_config.dart';
import '../utils/formatters.dart';

enum ScannerFlashState { idle, success, error }

class PosController extends ChangeNotifier {
  PosController() {
    final isShift1 = DateTime.now().hour < 14;
    _activeShiftId = isShift1 ? 'shift-1' : 'shift-2';
    _products = List<Product>.from(kDefaultProducts);
    _transactions = createDemoTransactions();
    _stockLogs = createDemoStockLogs();
    _warehouseRequests = createDemoWarehouseRequests();
    _shortcuts = Map<PosShortcutAction, ShortcutCombo>.from(_defaultShortcuts);
    _trxCounter = _transactions.length + 1;
    _requestCounter = _warehouseRequests.length + 1;
  }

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

  AppPage _currentPage = AppPage.pos;
  bool _sidebarExpanded = false;
  int _requestCounter = 1;

  int _trxCounter = 1;
  int _toastSeq = 0;
  String _activeShiftId = 'shift-1';
  String _activeCategory = 'all';
  String _searchQuery = '';
  bool _weightedOnly = false;
  bool _scanBeepEnabled = true;
  String _lastScannedCode = '';
  String? _lastAddedProductId;
  int _selectedProductIndex = 0;
  String? _selectedCartProductId;
  ScannerFlashState _scannerFlash = ScannerFlashState.idle;
  String _customerName = '';
  DiscountState _discount = const DiscountState();
  DiscountState _tax = const DiscountState(mode: DiscountMode.pct);
  DiscountState _service = const DiscountState(mode: DiscountMode.pct);
  PaymentMethod _paymentMethod = PaymentMethod.tunai;

  Timer? _flashTimer;
  Timer? _highlightTimer;
  final Map<int, Timer> _toastTimers = {};

  // Getters
  List<Product> get products => List.unmodifiable(_products);
  List<TransactionRecord> get transactions => List.unmodifiable(_transactions);
  List<StockMutationLog> get stockLogs => List.unmodifiable(_stockLogs);
  List<WarehouseRequest> get warehouseRequests =>
      List.unmodifiable(_warehouseRequests);
  List<HeldOrder> get heldOrders => List.unmodifiable(_heldOrders);
  List<CartItem> get cart => List.unmodifiable(_cart);
  List<PosToastMessage> get toasts => List.unmodifiable(_toasts);

  AppPage get currentPage => _currentPage;
  bool get sidebarExpanded => _sidebarExpanded;

  int get lowStockAlertCount => _products
      .where((p) => p.isActive && p.stockStatus != StockStatus.safe)
      .length;

  int get activeWarehouseRequestCount => _warehouseRequests
      .where((r) => r.status != RequestStatus.received)
      .length;

  void setPage(AppPage page) {
    if (_currentPage == page) return;
    _currentPage = page;
    notifyListeners();
  }

  void toggleSidebar() {
    _sidebarExpanded = !_sidebarExpanded;
    notifyListeners();
  }

  ShiftInfo get activeShift => kShifts[_activeShiftId] ?? kShifts['shift-1']!;
  String get cashierName => activeShift.defaultCashier;
  String get activeCategory => _activeCategory;
  String get searchQuery => _searchQuery;
  bool get weightedOnly => _weightedOnly;
  bool get scanBeepEnabled => _scanBeepEnabled;
  String get lastScannedCode => _lastScannedCode;
  String? get lastAddedProductId => _lastAddedProductId;
  int get selectedProductIndex => _selectedProductIndex;
  String? get selectedCartProductId => _selectedCartProductId;
  ScannerFlashState get scannerFlash => _scannerFlash;
  String get customerName => _customerName;
  DiscountState get discount => _discount;
  DiscountState get tax => _tax;
  DiscountState get service => _service;
  PaymentMethod get paymentMethod => _paymentMethod;

  String get currentOrderCode => '#TRX-${_trxCounter.toString().padLeft(3, '0')}';

  CartTotals computeTotalsFor({
    DiscountState? discountOverride,
    DiscountState? taxOverride,
    DiscountState? serviceOverride,
  }) {
    final disc = discountOverride ?? _discount;
    final tx = taxOverride ?? _tax;
    final svc = serviceOverride ?? _service;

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

    final afterDiscount = (subtotal - discountAmount).clamp(0, 999999999);

    int serviceAmount = 0;
    if (svc.enabled && svc.value > 0 && subtotal > 0) {
      if (svc.mode == DiscountMode.pct) {
        final pct = svc.value.clamp(0, 100);
        serviceAmount = ((afterDiscount * pct) / 100).round();
      } else {
        serviceAmount = svc.value.round().clamp(0, 999999999);
      }
    }

    final taxBase = afterDiscount + serviceAmount;
    int taxAmount = 0;
    if (tx.enabled && tx.value > 0 && subtotal > 0) {
      if (tx.mode == DiscountMode.pct) {
        final pct = tx.value.clamp(0, 100);
        taxAmount = ((taxBase * pct) / 100).round();
      } else {
        taxAmount = tx.value.round().clamp(0, 999999999);
      }
    }

    final total =
        (afterDiscount + serviceAmount + taxAmount).clamp(0, 999999999);
    return CartTotals(
      subtotal: subtotal,
      discountAmount: discountAmount,
      serviceAmount: serviceAmount,
      taxAmount: taxAmount,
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

  // Shift switcher (for interactive UI testing)
  void toggleShift() {
    _activeShiftId = _activeShiftId == 'shift-1' ? 'shift-2' : 'shift-1';
    notifyListeners();
    showToast('Beralih ke ${activeShift.fullLabel} • Kasir ${activeShift.defaultCashier}');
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

  void toggleDiscountMode() {
    if (!_discount.enabled) {
      enableDiscount();
      return;
    }
    setDiscountMode(
      _discount.mode == DiscountMode.rp ? DiscountMode.pct : DiscountMode.rp,
    );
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

  // Customer & payment & discount
  void setCustomerName(String name) {
    _customerName = name;
    notifyListeners();
  }

  void setPaymentMethod(PaymentMethod method) {
    if (_paymentMethod == method) return;
    _paymentMethod = method;
    notifyListeners();
  }

  void enableDiscount() {
    _discount = _discount.copyWith(enabled: true);
    notifyListeners();
  }

  void setDiscountMode(DiscountMode mode) {
    _discount = _discount.copyWith(mode: mode);
    notifyListeners();
  }

  void setDiscountValue(double value) {
    _discount = _discount.copyWith(value: value < 0 ? 0 : value);
    notifyListeners();
  }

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
    switch (tab) {
      case ChargeTab.discount:
        _discount = next;
        break;
      case ChargeTab.tax:
        _tax = next;
        break;
      case ChargeTab.service:
        _service = next;
        break;
    }
    notifyListeners();
  }

  void removeCharge(ChargeTab tab) {
    switch (tab) {
      case ChargeTab.discount:
        _discount = const DiscountState();
        break;
      case ChargeTab.tax:
        _tax = const DiscountState(mode: DiscountMode.pct);
        break;
      case ChargeTab.service:
        _service = const DiscountState(mode: DiscountMode.pct);
        break;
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
    _customerName = '';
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
    showToast(
      'Barcode "$code" belum terdaftar',
      isError: true,
      duration: const Duration(milliseconds: 4500),
      actionLabel: onUnknownBarcodeRegister != null ? 'Daftarkan Produk' : null,
      onAction: onUnknownBarcodeRegister != null
          ? () => onUnknownBarcodeRegister(code)
          : null,
    );
    return false;
  }

  // Checkout (in-memory only)
  TransactionRecord? completeSale({
    required int paidAmount,
    String transferReference = '',
  }) {
    if (_cart.isEmpty) return null;
    final t = totals;
    final isCash = _paymentMethod == PaymentMethod.tunai;
    final finalPaid = isCash ? paidAmount : t.total;

    if (isCash && finalPaid < t.total) {
      showToast('Uang diterima masih kurang dari total tagihan', isError: true);
      return null;
    }

    final shift = activeShift;
    final trx = TransactionRecord(
      id: currentOrderCode,
      timestamp: DateTime.now(),
      cashierName: cashierName,
      shiftId: shift.id,
      shiftLabel: shift.fullLabel,
      customerName:
          _customerName.trim().isEmpty ? 'Pelanggan Umum' : _customerName.trim(),
      items: List<CartItem>.from(_cart),
      subtotal: t.subtotal,
      discountAmount: t.discountAmount,
      serviceAmount: t.serviceAmount,
      taxAmount: t.taxAmount,
      total: t.total,
      paymentMethod: _paymentMethod,
      paidAmount: finalPaid,
      changeAmount: isCash ? finalPaid - t.total : 0,
      reference: _paymentMethod == PaymentMethod.transfer
          ? transferReference.trim()
          : '',
    );

    _transactions.insert(0, trx);
    _trxCounter += 1;

    // Deduct sold quantities from in-memory stock & log mutation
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

  // Hold & Resume orders (in-memory)
  void holdCurrentOrder() {
    if (_cart.isEmpty) {
      showToast('Keranjang masih kosong, tidak ada pesanan untuk ditahan');
      return;
    }

    final draft = HeldOrder(
      id: 'HOLD-${DateTime.now().millisecondsSinceEpoch}',
      savedAt: DateTime.now(),
      customerName:
          _customerName.trim().isEmpty ? 'Pelanggan Umum' : _customerName.trim(),
      items: List<CartItem>.from(_cart),
      discount: _discount,
      tax: _tax,
      service: _service,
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
    _customerName =
        draft.customerName == 'Pelanggan Umum' ? '' : draft.customerName;
    _discount = draft.discount;
    _tax = draft.tax;
    _service = draft.service;
    notifyListeners();
    showToast('Melanjutkan pesanan ${draft.customerName}');
  }

  void deleteHeldOrder(String draftId) {
    _heldOrders.removeWhere((d) => d.id == draftId);
    notifyListeners();
  }

  // Add / Edit product (in-memory)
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
    final cleanUnit =
        saleType == SaleType.weight ? 'kg' : (unit.trim().isEmpty ? 'pcs' : unit.trim());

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
    showToast('Produk "$name" berhasil ditambahkan (sementara)');
  }

  void toggleProductActive(String productId) {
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
    final idx = _products.indexWhere((p) => p.id == productId);
    if (idx == -1) return;
    final removed = _products.removeAt(idx);
    _cart.removeWhere((c) => c.productId == productId);
    notifyListeners();
    showToast('Produk "${removed.name}" dihapus dari daftar');
  }

  void adjustStock({
    required String productId,
    required StockMutationType type,
    required double value,
    String note = '',
  }) {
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
    _stockLogs.clear();
    notifyListeners();
    showToast('Riwayat mutasi stok dibersihkan');
  }

  // Warehouse Request & Warehouse Stock Actions (in-memory)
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
            ? 'Permintaan pengisian stok toko dari $cashierName'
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

    // Apply received goods: store stock increases, warehouse stock decreases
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
    showToast('${req.id} diterima! Stok toko bertambah otomatis');
  }

  void cancelWarehouseRequest(String requestId) {
    final idx = _warehouseRequests.indexWhere((r) => r.id == requestId);
    if (idx == -1) return;
    final removed = _warehouseRequests.removeAt(idx);
    notifyListeners();
    showToast('Permintaan ${removed.id} dibatalkan');
  }

  void addWarehouseStock(String productId, double delta) {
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
    for (final timer in _toastTimers.values) {
      timer.cancel();
    }
    _toastTimers.clear();
    super.dispose();
  }
}
