import 'dart:async';
import 'package:flutter/foundation.dart';
import '../config/api_config.dart';
import '../data/default_products.dart';
import '../models/api_dtos.dart';
import '../models/pos_models.dart';
import '../models/shortcut_config.dart';
import '../repositories/api_pos_repository.dart';
import '../repositories/mock_pos_repository.dart';
import '../repositories/pos_repository.dart';
import '../services/api_exception.dart';
import '../services/daily_report_exporter.dart';
import '../services/local_storage.dart';
import '../services/printer_service.dart';
import '../services/product_image_cache_service.dart';
import '../services/sync_engine.dart';
import '../utils/formatters.dart';

enum ScannerFlashState { idle, success, error }

class LoginAttemptResult {
  final bool success;
  final bool blockedByRole;
  final String? errorMessage;
  final int? retryAfterSeconds;
  final Map<String, String> fieldErrors;

  const LoginAttemptResult({
    required this.success,
    this.blockedByRole = false,
    this.errorMessage,
    this.retryAfterSeconds,
    this.fieldErrors = const {},
  });
}

class PosController extends ChangeNotifier {
  final PosRepository repository;
  final LocalStorage storage;
  late final SyncEngine syncEngine;

  PosController({
    PosRepository? repository,
    LocalStorage? storage,
    EmployeeUser? initialUser,
    KiosLocation? initialKios,
    bool autoInitialize = true,
  })  : repository = repository ?? ApiPosRepository(),
        storage = storage ?? DiskLocalStorage() {
    _initDefaults(initialUser: initialUser, initialKios: initialKios);
    _setupSyncEngine();
    if (autoInitialize) {
      unawaited(initialize());
    }
  }

  /// Deterministic in-memory demo/test factory (no live server required).
  factory PosController.demo({
    MockPosRepository? repository,
    MemoryLocalStorage? storage,
    EmployeeUser? initialUser,
    KiosLocation? initialKios,
  }) {
    return PosController(
      repository: repository ?? MockPosRepository(),
      storage: storage ?? MemoryLocalStorage(),
      initialUser: initialUser,
      initialKios: initialKios,
      autoInitialize: false,
    );
  }

  void _initDefaults({
    EmployeeUser? initialUser,
    KiosLocation? initialKios,
  }) {
    _shortcuts = Map<PosShortcutAction, ShortcutCombo>.from(_defaultShortcuts);
    _serverUrl = repository.baseUrl;

    if (repository.isDemoMode) {
      _users = List<EmployeeUser>.from(kDemoUsers);
      _kiosList = List<KiosLocation>.from(kDemoKiosList);
      _warehouseList = const [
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
      _selectedWarehouse = _warehouseList.first;
      _expenseCategories = const [
        ExpenseCategory(id: 'kat-1', name: 'Plastik & Kemasan'),
        ExpenseCategory(id: 'kat-2', name: 'Es Batu & Pendingin'),
        ExpenseCategory(id: 'kat-3', name: 'Transportasi / Parkir'),
        ExpenseCategory(id: 'kat-4', name: 'Operasional Lainnya'),
      ];
      _paymentMethods = _sortPaymentMethodsCashFirst(kDemoPaymentMethods);
      _customers = List<Customer>.from(createDemoCustomers());
      _products = List<Product>.from(kDefaultProducts);
      _syncedTransactions = List<TransactionRecord>.from(createDemoTransactions());
      _stockLogs = List<StockMutationLog>.from(createDemoStockLogs());
      _warehouseRequests = List<WarehouseRequest>.from(createDemoWarehouseRequests());
      _trxCounter = 113;
      _requestCounter = _warehouseRequests.length + 1;
      _selectedPaymentMethodId = _defaultPaymentMethodId;
      _connectionStatus = ConnectionStatus.online;
    } else {
      _users = [];
      _kiosList = [];
      _warehouseList = [];
      _expenseCategories = [];
      _paymentMethods = [
        const PaymentMethodOption(
          id: '1',
          code: 'TUNAI',
          name: 'Tunai',
          isCash: true,
          description: 'Pembayaran uang tunai langsung di kasir',
        ),
      ];
      _customers = [];
      _products = [];
      _syncedTransactions = [];
      _stockLogs = [];
      _warehouseRequests = [];
      _trxCounter = 1;
      _requestCounter = 1;
      _selectedPaymentMethodId = _paymentMethods.first.id;
      _connectionStatus = ConnectionStatus.loading;
    }

    if (initialUser != null) {
      _currentUser = initialUser;
      _loggedInAt = DateTime.now();
      if (initialKios != null) {
        _activeKios = initialKios;
        if (repository.isDemoMode) {
          _products = productsForKios(initialKios.id);
        }
      } else if (initialUser.isUnassignedLocation) {
        _activeKios = null;
        _needsKiosSelection = false;
      } else if (initialUser.isBoundToKios &&
          initialUser.boundLocationId != null) {
        final boundId = initialUser.boundLocationId!;
        _activeKios = _kiosList.firstWhere(
          (k) => k.id == boundId,
          orElse: () => KiosLocation(
            id: boundId,
            code: 'KIOS-${boundId.padLeft(2, '0')}',
            name: initialUser.boundLocationName ?? 'Kios Aktif',
            address: '-',
            phone: '-',
          ),
        );
        _needsKiosSelection = false;
        if (repository.isDemoMode) {
          _products = productsForKios(_activeKios!.id);
        }
      } else if (initialUser.isBoundToGudang &&
          initialUser.boundLocationId != null) {
        final boundId = initialUser.boundLocationId!;
        _selectedWarehouse = _warehouseList.firstWhere(
          (w) => w.id == boundId,
          orElse: () => WarehouseLocation(
            id: boundId,
            name: initialUser.boundLocationName ?? 'Gudang Aktif',
            address: '-',
          ),
        );
        _activeKios = KiosLocation(
          id: _selectedWarehouse!.id,
          code: 'GDG-${boundId.padLeft(2, '0')}',
          name: _selectedWarehouse!.name,
          address: _selectedWarehouse!.address,
          phone: '-',
        );
        _needsKiosSelection = false;
      } else {
        _needsKiosSelection = true;
      }
    }
  }

  void _setupSyncEngine() {
    repository.setOnUnauthorized(() {
      if (_currentUser != null && !_sessionExpired) {
        triggerSessionExpired();
      }
    });

    syncEngine = SyncEngine(
      repository: repository,
      storage: storage,
      onMasterDataRefreshed: _handleMasterDataRefreshed,
      onTransactionSynced: _handleTransactionSynced,
      onTransactionFailed: _handleTransactionFailed,
      onCustomerSynced: _handleCustomerSynced,
      onRequestSynced: _handleRequestSynced,
      onConnectivityChanged: _handleConnectivityChanged,
      onUnauthorized: () {
        if (_currentUser != null && !_sessionExpired) {
          triggerSessionExpired();
        }
      },
      onQueueChanged: () {
        if (!_disposed) notifyListeners();
      },
    );

    if (_currentUser != null) {
      syncEngine.updateContext(
        isAuthenticated: true,
        activeKiosId: _activeKios?.id,
        knownMethods: _paymentMethods,
      );
    }
  }

  late List<EmployeeUser> _users;
  late List<KiosLocation> _kiosList;
  late List<WarehouseLocation> _warehouseList;
  late List<ExpenseCategory> _expenseCategories;
  late List<PaymentMethodOption> _paymentMethods;
  late List<Customer> _customers;
  late List<Product> _products;
  late List<TransactionRecord> _syncedTransactions;
  late List<StockMutationLog> _stockLogs;
  late List<WarehouseRequest> _warehouseRequests;
  List<ShiftRecord> _shiftHistory = [];
  List<CashExpenseRecord> _cashExpenses = [];
  List<OpnameRecord> _opnameHistory = [];
  List<RecentLoginAccount> _recentLogins = [];
  PrinterSettings _printerSettings = const PrinterSettings();
  ShiftRecord? _activeShift;
  WarehouseLocation? _selectedWarehouse;
  Map<String, double> _warehouseStockMap = {};
  final Map<PosShortcutAction, ShortcutCombo> _defaultShortcuts =
      createDefaultShortcuts();
  late Map<PosShortcutAction, ShortcutCombo> _shortcuts;
  final List<HeldOrder> _heldOrders = [];
  final List<CartItem> _cart = [];
  final List<PosToastMessage> _toasts = [];

  String _serverUrl = ApiConfig.defaultBaseUrl;
  String? _authToken;
  EmployeeUser? _currentUser;
  DateTime? _loggedInAt;
  KiosLocation? _activeKios;
  bool _needsKiosSelection = false;
  ConnectionStatus _connectionStatus = ConnectionStatus.online;
  bool _isSyncing = false;
  bool _isInitializing = false;
  bool _sessionExpired = false;
  bool _disposed = false;

  AppPage _currentPage = AppPage.pos;
  int _requestCounter = 4;
  int _trxCounter = 113;
  int _localOffSeq = 1;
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
  bool _hasUserChosenPaymentMethod = false;

  static List<PaymentMethodOption> _sortPaymentMethodsCashFirst(
    Iterable<PaymentMethodOption> methods,
  ) {
    final cash = <PaymentMethodOption>[];
    final nonCash = <PaymentMethodOption>[];
    for (final m in methods) {
      if (m.isCash) {
        cash.add(m);
      } else {
        nonCash.add(m);
      }
    }
    return [...cash, ...nonCash];
  }

  String get _defaultPaymentMethodId {
    for (final m in _paymentMethods) {
      if (m.isCash) return m.id;
    }
    return _paymentMethods.first.id;
  }

  // Cached remote daily report snapshot (keyed by YYYY-MM-DD|cashierId)
  LaporanKasirHarianDto? _remoteDailyReport;
  String? _remoteDailyReportKey;

  Timer? _flashTimer;
  Timer? _highlightTimer;
  Timer? _syncTimer;
  final Map<int, Timer> _toastTimers = {};

  // ==================== INITIALIZATION ====================

  /// Hydrates local session, master data cache, and pending offline queues from disk,
  /// then validates connectivity and refreshes stale master data in the background.
  Future<void> initialize() async {
    if (_disposed) return;
    _isInitializing = true;
    notifyListeners();

    try {
      await syncEngine.init();
      _serverUrl = await storage.loadServerUrl();
      repository.setBaseUrl(_serverUrl);
      ProductImageCacheService.instance.setApiBaseUrl(_serverUrl);
      await ProductImageCacheService.instance.init();

      final savedHeld = await storage.loadHeldOrders();
      if (savedHeld.isNotEmpty) {
        _heldOrders
          ..clear()
          ..addAll(savedHeld);
      }

      _recentLogins = await storage.loadRecentLogins();
      _printerSettings = await storage.loadPrinterSettings();
      final savedShortcuts = await storage.loadCustomShortcuts();
      if (savedShortcuts.isNotEmpty) {
        _shortcuts = Map<PosShortcutAction, ShortcutCombo>.from(
          _defaultShortcuts,
        )..addAll(savedShortcuts);
      }

      if (!repository.isDemoMode) {
        final cachedKios = await storage.loadKiosList();
        if (cachedKios.isNotEmpty) _kiosList = cachedKios;

        final cachedWarehouses = await storage.loadWarehouseList();
        if (cachedWarehouses.isNotEmpty) {
          _warehouseList = cachedWarehouses;
          _selectedWarehouse ??= _warehouseList.first;
        }

        final cachedExpCats = await storage.loadExpenseCategories();
        if (cachedExpCats.isNotEmpty) _expenseCategories = cachedExpCats;

        final cachedReqs = await storage.loadWarehouseRequests();
        if (cachedReqs.isNotEmpty) _warehouseRequests = cachedReqs;

        _activeShift = await storage.loadActiveShift();

        final cachedMethods = await storage.loadPaymentMethods();
        if (cachedMethods.isNotEmpty) {
          _paymentMethods = _sortPaymentMethodsCashFirst(cachedMethods);
          _selectedPaymentMethodId = _defaultPaymentMethodId;
        }

        final cachedCustomers = await storage.loadCustomers();
        if (cachedCustomers.isNotEmpty) _customers = cachedCustomers;

        final cachedTx = await storage.loadCachedTransactions();
        if (cachedTx.isNotEmpty) _syncedTransactions = cachedTx;

        final cachedStockLogs = await storage.loadStockLogs();
        if (cachedStockLogs.isNotEmpty) _stockLogs = cachedStockLogs;

        final cachedShifts = await storage.loadShiftHistory();
        if (cachedShifts.isNotEmpty) _shiftHistory = cachedShifts;

        final cachedExpenses = await storage.loadCashExpenses();
        if (cachedExpenses.isNotEmpty) _cashExpenses = cachedExpenses;

        final cachedOpnames = await storage.loadOpnameHistory();
        if (cachedOpnames.isNotEmpty) _opnameHistory = cachedOpnames;

        final cachedReport = await storage.loadCachedDailyReport();
        if (cachedReport != null) {
          _remoteDailyReportKey = cachedReport.key;
          _remoteDailyReport = cachedReport.report;
        }

        final session = await storage.loadSession();
        if (session.hasSession) {
          _authToken = session.token;
          repository.setAuthToken(session.token);
          _currentUser = session.user;
          _loggedInAt = DateTime.now();
          _activeKios = session.activeKios;
          _needsKiosSelection = session.activeKios == null;

          // Enforce user's bound kios/gudang ID from backend AkunDto immediately
          await _applyUserLocationBinding(session.user!, persist: false);

          if (_selectedWarehouse != null) {
            final cachedWhStock =
                await storage.loadWarehouseStock(_selectedWarehouse!.id);
            if (cachedWhStock.isNotEmpty) {
              _warehouseStockMap = cachedWhStock;
            }
          }

          if (_activeKios != null) {
            final cachedProducts =
                await storage.loadProductsForKios(_activeKios!.id);
            if (cachedProducts.isNotEmpty) {
              _products = _applyWarehouseStockMap(
                syncEngine.applyPendingStockDeductions(
                  cachedProducts,
                  _activeKios!.id,
                ),
              );
            }
          }

          // Restore active cashier draft cart saved on disk before shutdown/restart
          final savedDraft = await storage.loadDraftCart();
          if (savedDraft != null &&
              !savedDraft.isEmpty &&
              (savedDraft.kiosId == null ||
                  _activeKios == null ||
                  savedDraft.kiosId == _activeKios!.id)) {
            _cart
              ..clear()
              ..addAll(savedDraft.items);
            _selectedCustomer = savedDraft.customer;
            _discount = savedDraft.discount;
            _tax = savedDraft.tax;
            _service = savedDraft.service;
            _transactionNote = savedDraft.note;
            if (savedDraft.paymentMethodId != null &&
                _paymentMethods.any((m) => m.id == savedDraft.paymentMethodId)) {
              _selectedPaymentMethodId = savedDraft.paymentMethodId!;
              _hasUserChosenPaymentMethod = true;
            }
            if (_cart.isNotEmpty) {
              _selectedCartProductId = _cart.last.productId;
            }
          }

          syncEngine.updateContext(
            isAuthenticated: true,
            activeKiosId: _activeKios?.id,
            knownMethods: _paymentMethods,
          );
        }
      }
    } finally {
      _isInitializing = false;
      if (!_disposed) notifyListeners();
    }

    // Background network check & sync without blocking startup UI
    if (!repository.isDemoMode && !_disposed) {
      if (_currentUser != null) {
        unawaited(_verifySessionAndSyncOnStartup());
      } else {
        unawaited(checkServerConnection());
      }
    }
  }

  Future<void> _verifySessionAndSyncOnStartup() async {
    if (_disposed || _currentUser == null) return;
    try {
      final freshUser = await repository.fetchMe();
      if (_disposed) return;
      final locationChanged = await _syncBoundUserProfile(freshUser);
      _connectionStatus = ConnectionStatus.online;
      ProductImageCacheService.instance.setOffline(false);
      if (_authToken != null) {
        await storage.saveSession(
          token: _authToken!,
          user: freshUser,
          activeKios: _activeKios,
        );
      }
      notifyListeners();
      if (_products.isNotEmpty && !repository.isDemoMode) {
        unawaited(
          ProductImageCacheService.instance.prefetchUrls(
            _products.map((p) => p.image),
          ),
        );
      }

      // Flush offline queue first, then refresh master data if stale, empty, or bound location changed
      if (syncEngine.pendingCount > 0 ||
          syncEngine.pendingCustomers.isNotEmpty ||
          syncEngine.pendingRequests.isNotEmpty) {
        await syncEngine.flushQueue();
      }
      if (locationChanged ||
          _products.isEmpty ||
          _kiosList.isEmpty ||
          syncEngine.isMasterDataStale()) {
        await syncEngine.refreshMasterData(silent: true);
      }
      unawaited(refreshActiveShift());
      unawaited(refreshWarehouseRequests());
      if (_selectedWarehouse != null) {
        unawaited(refreshWarehouseStock());
      }
    } on ApiException catch (e) {
      if (_disposed) return;
      if (e.isUnauthorized) {
        triggerSessionExpired();
      } else if (e.isRetryable) {
        // Stay logged in offline using cached local master data!
        _connectionStatus = ConnectionStatus.offline;
        ProductImageCacheService.instance.setOffline(true);
        notifyListeners();
      }
    }
  }

  /// Refreshes the logged-in user's profile (`GET /auth/me`) so changes to assigned
  /// Kios/Gudang or permissions made by admin on the web take effect immediately.
  Future<bool> refreshUserProfile({bool showFeedback = true}) async {
    if (_disposed || _currentUser == null) return false;
    try {
      final freshUser = await repository.fetchMe();
      if (_disposed) return false;
      final locationChanged = await _syncBoundUserProfile(freshUser);
      _connectionStatus = ConnectionStatus.online;
      ProductImageCacheService.instance.setOffline(false);
      if (_authToken != null) {
        await storage.saveSession(
          token: _authToken!,
          user: freshUser,
          activeKios: _activeKios,
        );
      }
      notifyListeners();
      if (_products.isNotEmpty && !repository.isDemoMode) {
        unawaited(
          ProductImageCacheService.instance.prefetchUrls(
            _products.map((p) => p.image),
          ),
        );
      }
      if (locationChanged && !repository.isDemoMode) {
        unawaited(syncEngine.refreshMasterData(silent: true));
        unawaited(refreshActiveShift());
        unawaited(refreshWarehouseRequests());
        if (_selectedWarehouse != null) {
          unawaited(refreshWarehouseStock());
        }
      }
      if (showFeedback) {
        if (freshUser.isUnassignedLocation) {
          showToast(unassignedLocationMessage, isError: true);
        } else if (freshUser.boundLocationName != null) {
          showToast(
            'Profil diperbarui — Penempatan: ${freshUser.boundLocationName}',
          );
        } else {
          showToast('Profil akun berhasil diperbarui');
        }
      }
      return true;
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        triggerSessionExpired();
      } else if (showFeedback) {
        showToast(e.detailedMessage, isError: true);
      }
      return false;
    }
  }

  Future<bool> _syncBoundUserProfile(EmployeeUser freshUser) async {
    final prevKiosId = _activeKios?.id;
    final prevWarehouseId = _selectedWarehouse?.id;
    _currentUser = freshUser;
    await _applyUserLocationBinding(freshUser, persist: true);
    final changed =
        prevKiosId != _activeKios?.id || prevWarehouseId != _selectedWarehouse?.id;
    if (changed) {
      resetCurrentCart(silent: true);
      syncEngine.updateContext(
        isAuthenticated: isAuthenticated,
        activeKiosId: _activeKios?.id,
        knownMethods: _paymentMethods,
      );
    }
    return changed;
  }

  /// Aligns `_activeKios` and `_selectedWarehouse` with backend user location binding:
  /// - Kasir (`role.tipe_lokasi == 'kios'`): auto-locks `_activeKios` to `user.lokasi.id`.
  /// - Gudang (`role.tipe_lokasi == 'gudang'`): auto-locks `_selectedWarehouse` (and active location) to `user.lokasi.id`.
  /// - Unassigned (`role.tipe_lokasi != null && lokasi == null`): clears active location and blocks picking.
  /// - Unbound (Admin / Super Admin): freely picks Kios and Warehouse.
  Future<void> _applyUserLocationBinding(
    EmployeeUser user, {
    bool persist = true,
  }) async {
    if (user.isUnassignedLocation) {
      _activeKios = null;
      _needsKiosSelection = false;
      if (user.isBoundToGudang) {
        _selectedWarehouse = null;
      }
      if (persist) await storage.saveActiveKios(null);
      return;
    }

    if (user.isBoundToKios && user.boundLocationId != null) {
      final boundId = user.boundLocationId!;
      final boundKios = _kiosList.firstWhere(
        (k) => k.id == boundId,
        orElse: () => KiosLocation(
          id: boundId,
          code: 'KIOS-${boundId.padLeft(2, '0')}',
          name: user.boundLocationName ?? 'Kios Aktif',
          address: '-',
          phone: '-',
        ),
      );
      _activeKios = boundKios;
      _needsKiosSelection = false;
      if (persist) await storage.saveActiveKios(boundKios);
      if (repository.isDemoMode) {
        _products = syncEngine.applyPendingStockDeductions(
          productsForKios(boundKios.id),
          boundKios.id,
        );
      }
      return;
    }

    if (user.isBoundToGudang && user.boundLocationId != null) {
      final boundId = user.boundLocationId!;
      final boundWh = _warehouseList.firstWhere(
        (w) => w.id == boundId,
        orElse: () => WarehouseLocation(
          id: boundId,
          name: user.boundLocationName ?? 'Gudang Aktif',
          address: '-',
        ),
      );
      _selectedWarehouse = boundWh;
      final boundAsLocation = KiosLocation(
        id: boundWh.id,
        code: 'GDG-${boundId.padLeft(2, '0')}',
        name: boundWh.name,
        address: boundWh.address,
        phone: '-',
      );
      _activeKios = boundAsLocation;
      _needsKiosSelection = false;
      if (persist) await storage.saveActiveKios(boundAsLocation);
      return;
    }

    // Unbound account (Admin / Super Admin)
    _needsKiosSelection = _activeKios == null;
  }

  // ==================== SYNC ENGINE CALLBACKS ====================

  void _handleMasterDataRefreshed(MasterDataSnapshot snapshot) {
    if (_disposed) return;
    if (snapshot.kiosList.isNotEmpty) {
      _kiosList = List<KiosLocation>.from(snapshot.kiosList);
      if (_activeKios != null) {
        final match = _kiosList.where((k) => k.id == _activeKios!.id);
        if (match.isNotEmpty) {
          _activeKios = match.first;
          unawaited(storage.saveActiveKios(_activeKios));
        }
      }
    }
    if (snapshot.warehouseList.isNotEmpty) {
      _warehouseList = List<WarehouseLocation>.from(snapshot.warehouseList);
      if (isBoundToGudang && currentUser?.boundLocationId != null) {
        final match = _warehouseList.where(
          (w) => w.id == currentUser!.boundLocationId,
        );
        if (match.isNotEmpty) {
          _selectedWarehouse = match.first;
        }
      } else if (_selectedWarehouse != null) {
        final match = _warehouseList.where(
          (w) => w.id == _selectedWarehouse!.id,
        );
        _selectedWarehouse =
            match.isNotEmpty ? match.first : _warehouseList.first;
      } else {
        _selectedWarehouse = _warehouseList.first;
      }
    }
    if (snapshot.expenseCategories.isNotEmpty) {
      _expenseCategories = List<ExpenseCategory>.from(snapshot.expenseCategories);
    }
    if (snapshot.paymentMethods.isNotEmpty) {
      _paymentMethods = _sortPaymentMethodsCashFirst(snapshot.paymentMethods);
      if (!_hasUserChosenPaymentMethod ||
          !_paymentMethods.any((m) => m.id == _selectedPaymentMethodId)) {
        _selectedPaymentMethodId = _defaultPaymentMethodId;
      }
    }

    // Merge server customers with any still-pending offline-created customers
    final pendingLocalCustomers =
        _customers.where((c) => c.isPendingSync).toList();
    _customers = [...pendingLocalCustomers, ...snapshot.customers];

    if (_activeKios != null && snapshot.products.isNotEmpty) {
      _products = _applyWarehouseStockMap(
        syncEngine.applyPendingStockDeductions(
          snapshot.products,
          _activeKios!.id,
        ),
      );
      if (!repository.isDemoMode) {
        unawaited(
          ProductImageCacheService.instance.prefetchUrls(
            _products.map((p) => p.image),
          ),
        );
      }
    }
    notifyListeners();
  }

  List<Product> _applyWarehouseStockMap(List<Product> source) {
    if (_warehouseStockMap.isEmpty) return source;
    return source.map((p) {
      final whStock = _warehouseStockMap[p.id];
      if (whStock == null) return p;
      return p.copyWith(warehouseStock: whStock);
    }).toList();
  }

  void _handleRequestSynced(String localRef, WarehouseRequest syncedRequest) {
    if (_disposed) return;
    _warehouseRequests.removeWhere(
      (r) => r.ref == localRef || r.id == localRef || r.serverId == syncedRequest.serverId,
    );
    _warehouseRequests.insert(0, syncedRequest);
    unawaited(storage.saveWarehouseRequests(_warehouseRequests));
    showToast('Permintaan ${syncedRequest.id} berhasil dikirim ke gudang');
    notifyListeners();
  }

  void _handleTransactionSynced(TransactionRecord synced, String? localId) {
    if (_disposed) return;
    final normalized = (synced.localId == null && localId != null)
        ? synced.copyWith(localId: localId)
        : synced;

    // Remove any previous copy with same serverId or localId
    String? oldProvisionalId;
    for (final t in _syncedTransactions) {
      if (localId != null && (t.localId == localId || t.id == localId)) {
        oldProvisionalId = t.id;
      }
    }
    _syncedTransactions.removeWhere(
      (t) =>
          (normalized.serverId != null && t.serverId == normalized.serverId) ||
          (localId != null && (t.localId == localId || t.id == localId)),
    );
    _syncedTransactions.insert(0, normalized);
    unawaited(storage.saveCachedTransactions(_syncedTransactions));

    // Sync provisional invoice codes inside local stock mutation logs to official server no_invoice
    if (localId != null || oldProvisionalId != null) {
      var logsUpdated = false;
      for (var i = 0; i < _stockLogs.length; i++) {
        final log = _stockLogs[i];
        var updatedNote = log.note;
        if (oldProvisionalId != null &&
            oldProvisionalId != normalized.id &&
            updatedNote.contains(oldProvisionalId)) {
          updatedNote = updatedNote.replaceAll(oldProvisionalId, normalized.id);
        }
        if (localId != null && updatedNote.contains(localId)) {
          updatedNote = updatedNote.replaceAll(localId, normalized.id);
        }
        if (updatedNote != log.note) {
          _stockLogs[i] = StockMutationLog(
            id: log.id,
            timestamp: log.timestamp,
            productId: log.productId,
            productName: log.productName,
            unit: log.unit,
            isWeighted: log.isWeighted,
            type: log.type,
            delta: log.delta,
            afterStock: log.afterStock,
            note: updatedNote,
          );
          logsUpdated = true;
        }
      }
      if (logsUpdated) {
        _persistStockLogs();
      }
    }

    notifyListeners();
  }

  /// Resolves the latest state of a transaction (e.g. upgrading an offline provisional
  /// invoice code to the official database `no_invoice` `RTL-YYYYMMDD-00000` once synced).
  TransactionRecord resolveLatestTransaction(TransactionRecord trx) {
    final key = trx.localId;
    if (key != null && key.isNotEmpty) {
      for (final s in _syncedTransactions) {
        if (s.localId == key) return s;
      }
      for (final p in syncEngine.pendingTransactions) {
        if (p.localId == key) return p;
      }
    }
    if (trx.serverId != null) {
      for (final s in _syncedTransactions) {
        if (s.serverId == trx.serverId) return s;
      }
    }
    return trx;
  }

  void _handleTransactionFailed(TransactionRecord failed) {
    if (_disposed) return;
    showToast(
      'Transaksi ${failed.id} gagal sinkron: ${failed.syncError ?? 'Ditolak server'}',
      isError: true,
      duration: const Duration(milliseconds: 4500),
    );
    notifyListeners();
  }

  void _handleCustomerSynced(String localCustomerId, Customer syncedCustomer) {
    if (_disposed) return;
    final idx = _customers.indexWhere((c) => c.id == localCustomerId);
    if (idx != -1) {
      _customers[idx] = syncedCustomer;
    } else if (!_customers.any((c) => c.id == syncedCustomer.id)) {
      _customers.insert(0, syncedCustomer);
    }
    if (_selectedCustomer?.id == localCustomerId) {
      _selectedCustomer = syncedCustomer;
    }
    unawaited(storage.saveCustomers(_customers));
    notifyListeners();
  }

  void _handleConnectivityChanged(bool isOnline) {
    if (_disposed || _sessionExpired) return;
    ProductImageCacheService.instance.setOffline(!isOnline);
    final next = isOnline ? ConnectionStatus.online : ConnectionStatus.offline;
    if (_connectionStatus != next) {
      _connectionStatus = next;
      notifyListeners();
    }
    if (isOnline && !repository.isDemoMode && _products.isNotEmpty) {
      unawaited(
        ProductImageCacheService.instance.prefetchUrls(
          _products.map((p) => p.image),
        ),
      );
    }
  }

  // ==================== GETTERS ====================

  bool get isDemoMode => repository.isDemoMode;
  bool get isInitializing => _isInitializing;
  String get serverUrl => _serverUrl;
  EmployeeUser? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  DateTime? get loggedInAt => _loggedInAt;
  KiosLocation? get activeKios => _activeKios;
  bool get needsKiosSelection => _needsKiosSelection;
  ConnectionStatus get connectionStatus =>
      (syncEngine.isFlushing || syncEngine.isRefreshingMaster || _isSyncing)
          ? ConnectionStatus.loading
          : _connectionStatus;
  bool get isOffline => _connectionStatus == ConnectionStatus.offline;
  bool get isSyncing =>
      _isSyncing || syncEngine.isFlushing || syncEngine.isRefreshingMaster;
  bool get sessionExpired => _sessionExpired;

  List<EmployeeUser> get demoUsers => List.unmodifiable(_users);
  List<KiosLocation> get kiosList => List.unmodifiable(_kiosList);
  List<WarehouseLocation> get warehouseList => List.unmodifiable(_warehouseList);
  WarehouseLocation? get selectedWarehouse => _selectedWarehouse;
  List<ExpenseCategory> get expenseCategories =>
      List.unmodifiable(_expenseCategories);
  List<CashExpenseRecord> get cashExpenses => List.unmodifiable(_cashExpenses);
  List<OpnameRecord> get opnameHistory => List.unmodifiable(_opnameHistory);
  ShiftRecord? get activeShift => _activeShift;
  List<ShiftRecord> get shiftHistory => List.unmodifiable(_shiftHistory);
  List<RecentLoginAccount> get recentLogins => List.unmodifiable(_recentLogins);
  PrinterSettings get printerSettings => _printerSettings;
  List<Customer> get customers => List.unmodifiable(_customers);
  List<PaymentMethodOption> get paymentMethods =>
      List.unmodifiable(_paymentMethods);

  // Permission & Shift/Location Guards
  bool get isSuperAdmin => currentUser?.isSuperAdmin ?? false;
  bool get isBoundToKios => currentUser?.isBoundToKios ?? false;
  bool get isBoundToGudang => currentUser?.isBoundToGudang ?? false;
  bool get isUnassignedLocation => currentUser?.isUnassignedLocation ?? false;
  bool get canSwitchKios => !(currentUser?.isBoundToLocation ?? false);
  bool get canSwitchWarehouse => !isBoundToGudang;

  String get unassignedLocationMessage {
    final locType = currentUser?.roleLocationType ?? 'lokasi';
    return 'Akun Anda belum ditempatkan di $locType mana pun. Minta admin mengaturnya di menu User.';
  }

  /// Kios options allowed for this account (mirrors backend `useLokasi().kiosKerja`).
  List<KiosLocation> get accessibleKiosList {
    final user = currentUser;
    if (user == null || !user.isBoundToLocation) return kiosList;
    if (user.isUnassignedLocation || !user.isBoundToKios) return const [];
    final matched =
        _kiosList.where((k) => k.id == user.boundLocationId).toList();
    if (matched.isNotEmpty) return List.unmodifiable(matched);
    if (_activeKios != null && _activeKios!.id == user.boundLocationId) {
      return List.unmodifiable([_activeKios!]);
    }
    return const [];
  }

  /// Warehouse options allowed for this account (mirrors backend `useLokasi().gudangKerja`).
  List<WarehouseLocation> get accessibleWarehouseList {
    final user = currentUser;
    if (user == null || !user.isBoundToGudang) return warehouseList;
    if (user.isUnassignedLocation) return const [];
    final matched =
        _warehouseList.where((w) => w.id == user.boundLocationId).toList();
    if (matched.isNotEmpty) return List.unmodifiable(matched);
    if (_selectedWarehouse != null &&
        _selectedWarehouse!.id == user.boundLocationId) {
      return List.unmodifiable([_selectedWarehouse!]);
    }
    return const [];
  }

  bool get requiresOpenShift =>
      !isDemoMode && (currentUser?.requiresOpenShift ?? false);
  bool get needsOpenShift =>
      requiresOpenShift &&
      isAuthenticated &&
      !isUnassignedLocation &&
      _activeShift == null;
  bool get canOpname =>
      isAdmin ||
      (currentUser?.hasPermission('opname.tambah') ?? false) ||
      (currentUser?.hasPermission('opname.lihat') ?? false);
  bool get canCreateOpname =>
      isAdmin || (currentUser?.hasPermission('opname.tambah') ?? false);
  bool get canCancelSale =>
      isAdmin || (currentUser?.hasPermission('penjualan.batal') ?? false);
  bool get canReturnSale =>
      isAdmin || (currentUser?.hasPermission('penjualan.retur') ?? false);
  bool get canRecordExpense =>
      isAdmin || (currentUser?.hasPermission('biaya.tambah') ?? false);
  bool get canCancelExpense =>
      isAdmin || (currentUser?.hasPermission('biaya.batal') ?? false);
  bool get canDeleteCustomer =>
      isAdmin || (currentUser?.hasPermission('customer.hapus') ?? false);

  // Sync & Queue Getters
  List<TransactionRecord> get pendingTransactions =>
      syncEngine.pendingTransactions;
  int get pendingTransactionCount => syncEngine.pendingCount;
  int get failedTransactionCount => syncEngine.failedCount;
  int get totalUnsyncedCount => syncEngine.totalUnsyncedCount;
  int get masterRefreshMinutes => syncEngine.masterRefreshMinutes;
  DateTime? get lastMasterRefreshAt => syncEngine.lastMasterRefreshAt;
  DateTime? get nextScheduledRefreshAt => syncEngine.nextScheduledRefreshAt;
  LaporanKasirHarianDto? get remoteDailyReport => _remoteDailyReport;

  String get cashierName => _currentUser?.name ?? 'Kasir';
  String get cashierId => _currentUser?.id ?? 'u-kasir-1';
  UserRole get currentRole => _currentUser?.role ?? UserRole.kasir;
  bool get isAdmin => currentRole.isAdmin;

  List<Product> get products => List.unmodifiable(_products);

  /// Combined view: unsynced local queued transactions (newest first) + synced history.
  List<TransactionRecord> get transactions {
    final pendingReversed = syncEngine.pendingTransactions.reversed.toList();
    return List.unmodifiable([...pendingReversed, ..._syncedTransactions]);
  }

  List<StockMutationLog> get stockLogs => List.unmodifiable(_stockLogs);
  List<WarehouseRequest> get warehouseRequests {
    final pendingReqs = syncEngine.pendingRequests.reversed.toList();
    final pendingRefs = pendingReqs.map((r) => r.ref ?? r.id).toSet();
    final synced = _warehouseRequests
        .where((r) => !pendingRefs.contains(r.ref ?? r.id))
        .toList();
    return List.unmodifiable([...pendingReqs, ...synced]);
  }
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

  int get activeWarehouseRequestCount => warehouseRequests
      .where(
        (r) =>
            r.status == RequestStatus.pending ||
            r.status == RequestStatus.shipped,
      )
      .length;

  String _formatCompactYmd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

  /// Preview code shown in Cart & Payment header, matching backend DB format
  /// (`PenjualanService::buat`: `RTL-YYYYMMDD-00000`, 5-digit server auto-increment ID).
  String get currentOrderCode {
    final ymd = _formatCompactYmd(DateTime.now());
    return repository.isDemoMode
        ? 'RTL-$ymd-${_trxCounter.toString().padLeft(5, '0')}'
        : 'RTL-$ymd (Auto)';
  }

  List<({String id, String name})> get knownCashiers {
    final map = <String, String>{};
    if (_remoteDailyReport != null) {
      for (final c in _remoteDailyReport!.pilihanKasir) {
        map[c.id.toString()] = c.nama;
      }
    }
    for (final u in _users) {
      if (u.role.canAccessPos) {
        map[u.id] = u.name;
      }
    }
    for (final t in transactions) {
      map[t.cashierId] = t.cashierName;
    }
    return map.entries.map((e) => (id: e.key, name: e.value)).toList();
  }

  // ==================== SERVER & SYNC CONTROLS ====================

  Future<void> setServerUrl(String url) async {
    final clean = ApiConfig.normalizeBaseUrl(url);
    _serverUrl = clean;
    repository.setBaseUrl(clean);
    ProductImageCacheService.instance.setApiBaseUrl(clean);
    await storage.saveServerUrl(clean);
    notifyListeners();
    showToast('Server URL diperbarui ke $_serverUrl');
    if (!repository.isDemoMode) {
      unawaited(checkServerConnection());
    }
  }

  Future<({bool ok, int? latencyMs, String message})> testServerConnection(
    String rawUrl,
  ) async {
    try {
      final ms = await repository.pingServer(customBaseUrl: rawUrl);
      return (
        ok: true,
        latencyMs: ms,
        message: 'Terhubung ke server API ($ms ms).',
      );
    } on ApiException catch (e) {
      return (ok: false, latencyMs: null, message: e.detailedMessage);
    }
  }

  /// Verifies that [email] & [password] belong to a Super Admin account.
  Future<({bool ok, bool isNetworkError, String message})>
      verifySuperAdminCredentials({
    required String email,
    required String password,
    String? customBaseUrl,
  }) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty || password.isEmpty) {
      return (
        ok: false,
        isNetworkError: false,
        message: 'Email dan password Super Admin wajib diisi.',
      );
    }
    try {
      final user = await repository.verifySuperAdmin(
        email: cleanEmail,
        password: password,
        customBaseUrl: customBaseUrl,
      );
      if (!user.isSuperAdmin) {
        return (
          ok: false,
          isNetworkError: false,
          message:
              'Akses ditolak: Akun "${user.name}" bukan Super Admin. Hanya Super Admin yang dapat mengubah Base URL.',
        );
      }
      return (
        ok: true,
        isNetworkError: false,
        message: 'Terverifikasi sebagai Super Admin (${user.name}).',
      );
    } on ApiException catch (e) {
      return (
        ok: false,
        isNetworkError: e.isNetworkError,
        message: e.detailedMessage,
      );
    }
  }

  Future<void> _recordRecentLogin(
    EmployeeUser user,
    String loginIdentifier,
  ) async {
    final id = user.email.trim().isNotEmpty
        ? user.email.trim()
        : loginIdentifier.trim();
    if (id.isEmpty) return;
    _recentLogins.removeWhere(
      (r) => r.identifier.toLowerCase() == id.toLowerCase(),
    );
    _recentLogins.insert(
      0,
      RecentLoginAccount(
        identifier: id,
        name: user.name,
        roleLabel: user.roleName ?? user.role.label,
        lastLoginAt: DateTime.now(),
      ),
    );
    if (_recentLogins.length > 5) {
      _recentLogins = _recentLogins.take(5).toList();
    }
    await storage.saveRecentLogins(_recentLogins);
  }

  Future<void> removeRecentLogin(String identifier) async {
    _recentLogins.removeWhere(
      (r) => r.identifier.toLowerCase() == identifier.toLowerCase(),
    );
    await storage.saveRecentLogins(_recentLogins);
    notifyListeners();
  }

  // ==================== PRINTER SETTINGS & PRINTING (macOS & Windows) ====================

  Future<void> savePrinterSettings(PrinterSettings settings) async {
    _printerSettings = settings;
    await storage.savePrinterSettings(settings);
    notifyListeners();
    showToast(
      'Pengaturan printer disimpan (${settings.activeReceiptPrinterLabel} • ${settings.paperSize.shortLabel})',
    );
  }

  Future<List<SystemPrinterInfo>> discoverSystemPrinters() async {
    if (repository.isDemoMode) {
      return const [
        SystemPrinterInfo(
          url: 'cups://EPSON_TM_T82_Thermal',
          name: 'EPSON TM-T82 Thermal 80mm',
          model: 'Thermal Receipt Printer',
          location: 'USB Kasir',
          isDefault: true,
          isAvailable: true,
        ),
        SystemPrinterInfo(
          url: 'cups://Xprinter_XP_58IIH',
          name: 'Xprinter XP-58IIH 58mm',
          model: 'Thermal 58mm',
          location: 'USB Port 2',
          isDefault: false,
          isAvailable: true,
        ),
        SystemPrinterInfo(
          url: 'cups://Canon_PIXMA_A4',
          name: 'Canon PIXMA G2020 (A4)',
          model: 'Inkjet A4 Document',
          location: 'Meja Admin',
          isDefault: false,
          isAvailable: true,
        ),
      ];
    }
    return PrinterService.listSystemPrinters();
  }

  Future<PrintExecutionResult> testNetworkPrinter(String host, int port) {
    if (repository.isDemoMode) {
      final clean = host.trim();
      if (clean.isEmpty) {
        return Future.value(
          const PrintExecutionResult(
            ok: false,
            message: 'Masukkan alamat IP printer LAN terlebih dahulu.',
          ),
        );
      }
      return Future.value(
        PrintExecutionResult(
          ok: true,
          message: 'Simulasi: Printer LAN $clean:$port merespons (8 ms).',
        ),
      );
    }
    return PrinterService.testNetworkPrinter(host, port);
  }

  Future<PrintExecutionResult> printReceiptAsync(
    TransactionRecord trx, {
    PrinterSettings? overrideSettings,
  }) async {
    final settings = overrideSettings ?? _printerSettings;
    final res = await PrinterService.printReceipt(
      trx,
      settings,
      isDemoMode: repository.isDemoMode,
    );
    showToast(res.message, isError: !res.ok);
    return res;
  }

  Future<PrintExecutionResult> printTestReceiptAsync({
    PrinterSettings? overrideSettings,
  }) async {
    final settings = overrideSettings ?? _printerSettings;
    final res = await PrinterService.printTestReceipt(
      settings,
      kiosName: _activeKios?.name ?? 'Kios Sayur Segar',
      cashierName: cashierName,
      isDemoMode: repository.isDemoMode,
    );
    showToast(res.message, isError: !res.ok);
    return res;
  }

  Future<PrintExecutionResult> printDailyReportAsync(
    DailyReportExportData data, {
    ReportPrintOptions options = const ReportPrintOptions(),
  }) async {
    final res = await PrinterService.printDailyReport(
      data,
      _printerSettings,
      options: options,
      isDemoMode: repository.isDemoMode,
    );
    showToast(res.message, isError: !res.ok);
    return res;
  }

  Future<bool> checkServerConnection() async {
    try {
      await repository.pingServer();
      if (!_disposed && !_sessionExpired) {
        _connectionStatus = ConnectionStatus.online;
        ProductImageCacheService.instance.setOffline(false);
        notifyListeners();
      }
      return true;
    } on ApiException {
      if (!_disposed && !_sessionExpired) {
        _connectionStatus = ConnectionStatus.offline;
        ProductImageCacheService.instance.setOffline(true);
        notifyListeners();
      }
      return false;
    }
  }

  Future<void> setMasterRefreshMinutes(int minutes) async {
    await syncEngine.setMasterRefreshInterval(minutes);
    showToast('Interval refresh master diatur ke $minutes menit');
    notifyListeners();
  }

  Future<void> refreshMasterDataNow({String? successLabel}) async {
    if (!isAuthenticated) return;
    final snap = await syncEngine.refreshMasterData();
    if (_disposed) return;
    if (snap != null) {
      showToast(successLabel ?? 'Data master & stok kios berhasil diperbarui');
    } else if (_connectionStatus == ConnectionStatus.offline) {
      showToast(
        'Server offline — menampilkan data master dari cache lokal',
        isError: true,
      );
    }
  }

  /// Refreshes active cashier workspace immediately (flushes offline queue,
  /// reloads fresh server-authoritative kios stock/prices, and updates requests).
  Future<void> refreshKasirDataNow() async {
    if (!isAuthenticated) return;
    if (repository.isDemoMode) {
      simulateRefresh(label: 'Katalog & stok kios berhasil diperbarui');
      return;
    }
    if (syncEngine.pendingCount > 0 ||
        syncEngine.pendingCustomers.isNotEmpty ||
        syncEngine.pendingRequests.isNotEmpty) {
      await syncEngine.flushQueue();
    }
    final snap = await syncEngine.refreshMasterData();
    if (_disposed) return;
    unawaited(refreshWarehouseRequests());
    unawaited(refreshActiveShift());
    if (snap != null) {
      showToast('Katalog & stok kios terbaru berhasil dimuat');
    } else if (_connectionStatus == ConnectionStatus.offline) {
      showToast(
        'Server offline — menampilkan data stok dari cache lokal',
        isError: true,
      );
    }
  }

  Future<SyncFlushResult> syncPendingQueueNow({bool showFeedback = true}) async {
    if (!isAuthenticated) return const SyncFlushResult();
    final res = await syncEngine.flushQueue();
    if (_disposed) return res;
    if (showFeedback) {
      if (res.syncedTransactions > 0) {
        showToast(
          '${res.syncedTransactions} transaksi offline berhasil disinkronkan ke server',
        );
      } else if (res.offlineDetected) {
        showToast(
          'Belum ada koneksi internet — ${res.remainingPending} transaksi tetap aman di antrean lokal',
          isError: true,
        );
      } else if (res.failedTransactions > 0) {
        showToast(
          '${res.failedTransactions} transaksi gagal validasi server — periksa detail antrean',
          isError: true,
        );
      } else if (res.remainingPending == 0) {
        showToast('Semua transaksi sudah tersinkron dengan server');
      }
    }
    return res;
  }

  Future<void> retryFailedTransaction(String localId) async {
    final res = await syncEngine.retryFailedTransaction(localId);
    if (_disposed) return;
    if (res.syncedTransactions > 0) {
      showToast('Transaksi berhasil dikirim ulang ke server');
    }
  }

  Future<void> retryAllFailedTransactions() async {
    final res = await syncEngine.retryAllFailed();
    if (_disposed) return;
    if (res.syncedTransactions > 0) {
      showToast('${res.syncedTransactions} transaksi gagal berhasil disinkronkan');
    }
  }

  Future<void> discardQueuedTransaction(String localId) async {
    await syncEngine.discardQueuedTransaction(localId);
    showToast('Transaksi dihapus dari antrean lokal');
    notifyListeners();
  }

  // ==================== AUTH ACTIONS ====================

  /// Asynchronous login against backend API (or MockPosRepository in demo mode).
  Future<LoginAttemptResult> loginAsync({
    required String username,
    required String password,
  }) async {
    final u = username.trim();
    final p = password.trim();

    if (u.isEmpty || p.isEmpty) {
      final errs = <String, String>{};
      if (u.isEmpty) errs['email'] = 'Email / username wajib diisi.';
      if (p.isEmpty) errs['password'] = 'Password wajib diisi.';
      return LoginAttemptResult(
        success: false,
        errorMessage: 'Email / username dan password wajib diisi.',
        fieldErrors: errs,
      );
    }

    if (repository is MockPosRepository &&
        _connectionStatus == ConnectionStatus.offline) {
      return const LoginAttemptResult(
        success: false,
        errorMessage:
            'Tidak terhubung ke server & jaringan (Disconnected). Periksa koneksi lalu coba lagi.',
      );
    }

    try {
      final session = await repository.login(email: u, password: p);

      // Role / Permission Guard: block Gudang or accounts without retail POS permission
      if (!session.user.canAccessPos) {
        unawaited(repository.logout().catchError((_) {}));
        return const LoginAttemptResult(
          success: false,
          blockedByRole: true,
          errorMessage:
              'Akses ditolak: Akun dengan role Gudang tidak dapat masuk ke mode Kasir Kios. Silakan gunakan Web Backoffice (bakul-backend-web).',
        );
      }

      _authToken = session.token;
      _currentUser = session.user;
      _loggedInAt = DateTime.now();
      _sessionExpired = false;
      _connectionStatus = ConnectionStatus.online;
      _currentPage = AppPage.pos;
      _activeKios = null;
      _needsKiosSelection = true;
      resetCurrentCart(silent: true);

      // Immediately enforce backend-assigned Kios/Gudang ID BEFORE notifying listeners
      // so bound users never flash KiosPickerModal.
      await _applyUserLocationBinding(session.user, persist: true);

      await storage.saveSession(
        token: session.token,
        expiresAt: session.expiresAt,
        user: session.user,
        activeKios: _activeKios,
      );
      await _recordRecentLogin(session.user, u);

      syncEngine.updateContext(
        isAuthenticated: true,
        activeKiosId: _activeKios?.id,
        knownMethods: _paymentMethods,
      );

      // Fetch initial master data (kios, payment methods, customers, gudang, kategori biaya)
      if (!repository.isDemoMode) {
        await syncEngine.refreshMasterData(silent: true);
        // Re-apply binding after master data arrives to hydrate full address/metadata
        await _applyUserLocationBinding(session.user, persist: true);
        if (!session.user.isUnassignedLocation) {
          await refreshActiveShift();
          unawaited(refreshSalesHistory());
          unawaited(refreshWarehouseRequests());
          if (_selectedWarehouse != null) {
            unawaited(refreshWarehouseStock());
          }
        }
      }

      notifyListeners();
      return const LoginAttemptResult(success: true);
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        _connectionStatus = ConnectionStatus.offline;
        notifyListeners();
      }
      return LoginAttemptResult(
        success: false,
        errorMessage: e.detailedMessage,
        retryAfterSeconds: e.retryAfterSeconds,
        fieldErrors: e.flatFieldErrors,
      );
    }
  }

  Future<String?> changePasswordAsync({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (_currentUser == null) return 'Sesi tidak ditemukan.';
    if (oldPassword.trim().isEmpty || newPassword.trim().isEmpty) {
      return 'Password lama dan password baru wajib diisi.';
    }
    if (newPassword.trim() != confirmPassword.trim()) {
      return 'Konfirmasi password baru tidak cocok.';
    }
    try {
      await repository.changePassword(
        oldPassword: oldPassword.trim(),
        newPassword: newPassword.trim(),
        confirmPassword: confirmPassword.trim(),
      );
      showToast('Password berhasil diperbarui');
      return null;
    } on ApiException catch (e) {
      return e.detailedMessage;
    }
  }

  Future<void> logout({bool showNotice = true}) async {
    if (_authToken != null || repository.isDemoMode) {
      try {
        await repository.logout();
      } catch (_) {
        // Ignore network errors on logout; always clear local session
      }
    }
    repository.setAuthToken(null);
    await storage.clearSession();
    await storage.saveDraftCart(null);
    await storage.saveCachedDailyReport(null);
    syncEngine.updateContext(isAuthenticated: false, activeKiosId: null);

    _authToken = null;
    _currentUser = null;
    _loggedInAt = null;
    _activeKios = null;
    _activeShift = null;
    _needsKiosSelection = false;
    _sessionExpired = false;
    _currentPage = AppPage.pos;
    _remoteDailyReport = null;
    _remoteDailyReportKey = null;
    _shiftHistory = [];
    _cashExpenses = [];
    _opnameHistory = [];
    resetCurrentCart(silent: true);
    notifyListeners();
    if (showNotice) {
      showToast('Anda telah keluar dari sesi kasir');
    }
  }

  // ==================== KIOS SELECTION ====================

  Future<void> selectKios(KiosLocation kios) async {
    if (isUnassignedLocation) {
      showToast(unassignedLocationMessage, isError: true);
      return;
    }
    if (!canSwitchKios &&
        currentUser?.boundLocationId != null &&
        kios.id != currentUser!.boundLocationId) {
      showToast(
        'Anda hanya dapat bertugas di ${currentUser!.boundLocationName ?? 'lokasi penempatan Anda'}.',
        isError: true,
      );
      return;
    }

    final changed = _activeKios?.id != kios.id;
    _activeKios = kios;
    _needsKiosSelection = false;
    await storage.saveActiveKios(kios);

    if (changed) {
      _activeCategory = 'all';
      _searchQuery = '';
      _selectedProductIndex = 0;
      resetCurrentCart(silent: true);

      if (repository.isDemoMode) {
        _products = syncEngine.applyPendingStockDeductions(
          productsForKios(kios.id),
          kios.id,
        );
      } else {
        // Hydrate immediately from local cache for this kios (instant offline support)
        final cached = await storage.loadProductsForKios(kios.id);
        if (cached.isNotEmpty) {
          _products = syncEngine.applyPendingStockDeductions(cached, kios.id);
        }
      }
    }

    syncEngine.updateContext(
      isAuthenticated: isAuthenticated,
      activeKiosId: kios.id,
      knownMethods: _paymentMethods,
    );
    notifyListeners();
    showToast('Kios aktif: ${kios.name} (${kios.code})');

    if (!repository.isDemoMode) {
      // Refresh products & master data for selected kios asynchronously
      unawaited(syncEngine.refreshMasterData(silent: true));
      unawaited(refreshSalesHistory());
      unawaited(refreshWarehouseRequests());
      if (_selectedWarehouse != null) {
        unawaited(refreshWarehouseStock());
      }
    }
  }

  // ==================== SHIFT KASIR ====================

  Future<void> refreshActiveShift() async {
    if (!isAuthenticated) return;
    try {
      final shift = await repository.fetchActiveShift();
      if (_disposed) return;
      _activeShift = shift;
      await storage.saveActiveShift(shift);
      notifyListeners();
    } on ApiException catch (e) {
      if (e.isRetryable && !_disposed) {
        _connectionStatus = ConnectionStatus.offline;
        notifyListeners();
      }
    }
  }

  Future<ShiftRecord?> openShiftAsync({required int openingCash}) async {
    if (!isAuthenticated) return null;
    if (isUnassignedLocation) {
      showToast(unassignedLocationMessage, isError: true);
      throw ApiException(statusCode: 403, message: unassignedLocationMessage);
    }
    final boundOrActiveId = isBoundToKios
        ? currentUser?.boundLocationId
        : _activeKios?.id;
    final kiosId = boundOrActiveId != null ? int.tryParse(boundOrActiveId) : null;
    try {
      final shift = await repository.openShift(
        lokasiId: kiosId,
        openingCash: openingCash,
      );
      if (_disposed) return shift;
      _activeShift = shift;
      await storage.saveActiveShift(shift);
      _shiftHistory.insert(0, shift);
      if (_shiftHistory.length > 100) {
        _shiftHistory = _shiftHistory.take(100).toList();
      }
      unawaited(storage.saveShiftHistory(_shiftHistory));
      notifyListeners();
      showToast('Shift dibuka di ${shift.lokasiName} (Modal ${formatRupiah(openingCash)})');
      return shift;
    } on ApiException catch (e) {
      showToast(e.detailedMessage, isError: true);
      rethrow;
    }
  }

  Future<ShiftRecord?> closeShiftAsync({
    required int actualCash,
    String? note,
  }) async {
    final current = _activeShift;
    if (current == null) return null;
    try {
      final closed = await repository.closeShift(
        current.id,
        actualCash: actualCash,
        note: note,
      );
      if (_disposed) return closed;
      _activeShift = null;
      await storage.saveActiveShift(null);
      final idx = _shiftHistory.indexWhere((s) => s.id == closed.id);
      if (idx != -1) {
        _shiftHistory[idx] = closed;
      } else {
        _shiftHistory.insert(0, closed);
      }
      if (_shiftHistory.length > 100) {
        _shiftHistory = _shiftHistory.take(100).toList();
      }
      unawaited(storage.saveShiftHistory(_shiftHistory));
      notifyListeners();
      showToast('Shift ditutup. Selisih: ${formatRupiah(closed.difference ?? 0)}');
      return closed;
    } on ApiException catch (e) {
      showToast(e.detailedMessage, isError: true);
      rethrow;
    }
  }

  Future<void> refreshShiftHistory() async {
    if (!isAuthenticated) return;
    try {
      final kiosId = _activeKios != null ? int.tryParse(_activeKios!.id) : null;
      final list = await repository.fetchShiftHistory(lokasiId: kiosId);
      if (_disposed) return;
      _shiftHistory = list.take(100).toList();
      unawaited(storage.saveShiftHistory(_shiftHistory));
      notifyListeners();
    } on ApiException catch (e) {
      if (e.isRetryable && !_disposed) {
        _connectionStatus = ConnectionStatus.offline;
        notifyListeners();
      }
    }
  }

  Future<ShiftRecord?> loadShiftDetail(int shiftId) async {
    try {
      return await repository.fetchShiftDetail(shiftId);
    } on ApiException catch (e) {
      showToast(e.detailedMessage, isError: true);
      return null;
    }
  }

  // ==================== PANTAU STOK GUDANG PUSAT ====================

  Future<void> selectWarehouse(WarehouseLocation warehouse) async {
    if (isBoundToGudang &&
        currentUser?.boundLocationId != null &&
        warehouse.id != currentUser!.boundLocationId) {
      showToast(
        'Akun Anda terikat pada ${currentUser!.boundLocationName ?? 'gudang penempatan Anda'}.',
        isError: true,
      );
      return;
    }
    _selectedWarehouse = warehouse;
    if (!repository.isDemoMode) {
      final cachedMap = await storage.loadWarehouseStock(warehouse.id);
      if (cachedMap.isNotEmpty) {
        _warehouseStockMap = cachedMap;
        _products = _applyWarehouseStockMap(_products);
      }
    }
    notifyListeners();
    await refreshWarehouseStock();
  }

  Future<void> refreshWarehouseStock() async {
    final wh = _selectedWarehouse ??
        (_warehouseList.isNotEmpty ? _warehouseList.first : null);
    if (wh == null || !isAuthenticated) return;
    _selectedWarehouse = wh;
    try {
      final map = await repository.fetchWarehouseStockMap(wh.id);
      if (_disposed) return;
      _warehouseStockMap = map;
      _products = _applyWarehouseStockMap(_products);
      if (!repository.isDemoMode) {
        unawaited(storage.saveWarehouseStock(wh.id, _warehouseStockMap));
      }
      notifyListeners();
    } on ApiException catch (e) {
      if (e.isRetryable && !_disposed) {
        _connectionStatus = ConnectionStatus.offline;
        notifyListeners();
      }
    }
  }

  // ==================== STOK OPNAME KIOS ====================

  Future<List<OpnameBatchItem>> loadOpnameBatches() async {
    final kiosId = _activeKios != null ? int.tryParse(_activeKios!.id) : null;
    if (kiosId == null && !repository.isDemoMode) return const [];
    return repository.fetchOpnameBatches(kiosId ?? 1);
  }

  Future<void> refreshOpnameHistory() async {
    if (!isAuthenticated) return;
    try {
      final kiosId = _activeKios != null ? int.tryParse(_activeKios!.id) : null;
      final list = await repository.fetchOpnameHistory(lokasiId: kiosId);
      if (_disposed) return;
      _opnameHistory = list.take(100).toList();
      unawaited(storage.saveOpnameHistory(_opnameHistory));
      notifyListeners();
    } on ApiException catch (e) {
      if (e.isRetryable && !_disposed) {
        _connectionStatus = ConnectionStatus.offline;
        notifyListeners();
      }
    }
  }

  Future<OpnameRecord> submitOpnameAsync({
    String? note,
    required List<Map<String, dynamic>> items,
  }) async {
    if (isUnassignedLocation) {
      showToast(unassignedLocationMessage, isError: true);
      throw ApiException(statusCode: 403, message: unassignedLocationMessage);
    }
    final kiosId = _activeKios != null ? int.tryParse(_activeKios!.id) : null;
    final record = await repository.submitOpname(
      lokasiId: kiosId ?? 1,
      note: note,
      items: items,
    );
    if (!_disposed) {
      _opnameHistory.insert(0, record);
      if (_opnameHistory.length > 100) {
        _opnameHistory = _opnameHistory.take(100).toList();
      }
      unawaited(storage.saveOpnameHistory(_opnameHistory));
      notifyListeners();
      showToast('Stok opname ${record.noOpname} berhasil dicatat');
      unawaited(syncEngine.refreshMasterData(silent: true));
    }
    return record;
  }

  // ==================== BATAL & RETUR PENJUALAN ====================

  Future<TransactionRecord> cancelSaleAsync(
    TransactionRecord trx, {
    required String reason,
    int? refundMethodId,
  }) async {
    if (trx.serverId == null) {
      throw const ApiException(
        statusCode: 422,
        message: 'Transaksi belum tersinkron ke server.',
      );
    }
    final updated = await repository.cancelSale(
      trx.serverId!,
      reason: reason,
      refundMethodId: refundMethodId,
      knownMethods: _paymentMethods,
    );
    if (!_disposed) {
      final idx = _syncedTransactions.indexWhere(
        (t) => t.serverId == updated.serverId,
      );
      if (idx != -1) {
        _syncedTransactions[idx] = updated;
        unawaited(storage.saveCachedTransactions(_syncedTransactions));
      }
      notifyListeners();
      showToast('Transaksi ${updated.id} berhasil dibatalkan');
      unawaited(syncEngine.refreshMasterData(silent: true));
    }
    return updated;
  }

  Future<TransactionRecord> returnSaleAsync(
    TransactionRecord trx, {
    required String reason,
    int? refundMethodId,
    required List<Map<String, dynamic>> items,
  }) async {
    if (trx.serverId == null) {
      throw const ApiException(
        statusCode: 422,
        message: 'Transaksi belum tersinkron ke server.',
      );
    }
    final updated = await repository.returnSale(
      trx.serverId!,
      reason: reason,
      refundMethodId: refundMethodId,
      items: items,
      knownMethods: _paymentMethods,
    );
    if (!_disposed) {
      final idx = _syncedTransactions.indexWhere(
        (t) => t.serverId == updated.serverId,
      );
      if (idx != -1) {
        _syncedTransactions[idx] = updated;
        unawaited(storage.saveCachedTransactions(_syncedTransactions));
      }
      notifyListeners();
      showToast('Retur transaksi ${updated.id} berhasil diproses');
      unawaited(syncEngine.refreshMasterData(silent: true));
    }
    return updated;
  }

  // ==================== BIAYA / PENGELUARAN LACI KASIR ====================

  Future<void> refreshCashExpenses() async {
    if (!isAuthenticated) return;
    try {
      final kiosId = _activeKios != null ? int.tryParse(_activeKios!.id) : null;
      final list = await repository.fetchCashExpenses(lokasiId: kiosId);
      if (_disposed) return;
      _cashExpenses = list.take(200).toList();
      unawaited(storage.saveCashExpenses(_cashExpenses));
      notifyListeners();
    } on ApiException catch (e) {
      if (e.isRetryable && !_disposed) {
        _connectionStatus = ConnectionStatus.offline;
        notifyListeners();
      }
    }
  }

  Future<CashExpenseRecord> createCashExpenseAsync({
    required DateTime date,
    required int categoryId,
    required int amount,
    String? description,
    required int paymentMethodId,
  }) async {
    if (isUnassignedLocation) {
      showToast(unassignedLocationMessage, isError: true);
      throw ApiException(statusCode: 403, message: unassignedLocationMessage);
    }
    final kiosId = _activeKios != null ? int.tryParse(_activeKios!.id) : null;
    final rec = await repository.createCashExpense(
      date: _formatIsoDate(date),
      categoryId: categoryId,
      lokasiId: kiosId,
      amount: amount,
      description: description,
      paymentMethodId: paymentMethodId,
    );
    if (!_disposed) {
      _cashExpenses.insert(0, rec);
      if (_cashExpenses.length > 200) {
        _cashExpenses = _cashExpenses.take(200).toList();
      }
      unawaited(storage.saveCashExpenses(_cashExpenses));
      notifyListeners();
      showToast('Pengeluaran ${formatRupiah(amount)} (${rec.categoryName}) dicatat');
    }
    return rec;
  }

  Future<void> cancelCashExpenseAsync(
    int expenseId, {
    required String reason,
  }) async {
    final updated = await repository.cancelCashExpense(
      expenseId,
      reason: reason,
    );
    if (!_disposed) {
      final idx = _cashExpenses.indexWhere((e) => e.id == updated.id);
      if (idx != -1) {
        _cashExpenses[idx] = updated;
      }
      unawaited(storage.saveCashExpenses(_cashExpenses));
      notifyListeners();
      showToast('Pengeluaran dibatalkan');
    }
  }

  // ==================== HAPUS CUSTOMER ====================

  Future<bool> deleteCustomerAsync(Customer customer) async {
    try {
      if (!customer.isPendingSync) {
        await repository.deleteCustomer(customer.id);
      }
      _customers.removeWhere((c) => c.id == customer.id);
      if (_selectedCustomer?.id == customer.id) {
        _selectedCustomer = null;
      }
      unawaited(storage.saveCustomers(_customers));
      notifyListeners();
      showToast('Pelanggan "${customer.name}" dihapus');
      return true;
    } on ApiException catch (e) {
      showToast(e.detailedMessage, isError: true);
      return false;
    }
  }

  // ==================== CONNECTION STATUS HELPERS ====================

  void simulateRefresh({String? label}) {
    if (!repository.isDemoMode) {
      unawaited(
        Future.wait([
          syncPendingQueueNow(showFeedback: false),
          refreshMasterDataNow(successLabel: label),
        ]),
      );
      return;
    }

    _syncTimer?.cancel();
    _isSyncing = true;
    _connectionStatus = ConnectionStatus.loading;
    notifyListeners();
    _syncTimer = Timer(const Duration(milliseconds: 350), () {
      if (_disposed) return;
      _isSyncing = false;
      _connectionStatus = ConnectionStatus.online;
      if (repository is MockPosRepository) {
        (repository as MockPosRepository).simulateOffline = false;
      }
      notifyListeners();
      unawaited(syncEngine.flushQueue());
      if (label != null) {
        showToast(label);
      }
    });
  }

  void setConnectionStatus(ConnectionStatus status) {
    _syncTimer?.cancel();
    _isSyncing = status == ConnectionStatus.loading;
    _connectionStatus = status;
    ProductImageCacheService.instance.setOffline(
      status == ConnectionStatus.offline,
    );
    if (repository is MockPosRepository) {
      (repository as MockPosRepository).simulateOffline =
          status == ConnectionStatus.offline;
    }
    if (status == ConnectionStatus.sessionExpired) {
      _sessionExpired = true;
    } else if (status == ConnectionStatus.online && isAuthenticated) {
      // Automatically flush queued offline transactions when connectivity returns!
      unawaited(syncEngine.flushQueue());
      if (!repository.isDemoMode && _products.isNotEmpty) {
        unawaited(
          ProductImageCacheService.instance.prefetchUrls(
            _products.map((p) => p.image),
          ),
        );
      }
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
    unawaited(logout(showNotice: false));
  }

  // ==================== NAVIGATION & TOTALS ====================

  void setPage(AppPage page) {
    if (_currentPage == page) return;
    _currentPage = page;
    notifyListeners();
    if (page == AppPage.pos &&
        isAuthenticated &&
        !repository.isDemoMode &&
        !isOffline) {
      final last = lastMasterRefreshAt;
      final shouldRefresh = last == null ||
          DateTime.now().difference(last).inSeconds >= 30;
      if (shouldRefresh) {
        unawaited(syncEngine.refreshMasterData(silent: true));
      }
    }
  }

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

  // ==================== CUSTOMERS ====================

  void _persistDraftCart() {
    if (_disposed || repository.isDemoMode) return;
    if (_cart.isEmpty &&
        _selectedCustomer == null &&
        _discount.value == 0 &&
        _tax.value == 0 &&
        _service.value == 0 &&
        _transactionNote.trim().isEmpty) {
      unawaited(storage.saveDraftCart(null));
      return;
    }
    unawaited(
      storage.saveDraftCart(
        DraftCartSnapshot(
          kiosId: _activeKios?.id,
          items: List<CartItem>.from(_cart),
          customer: _selectedCustomer,
          discount: _discount,
          tax: _tax,
          service: _service,
          note: _transactionNote,
          paymentMethodId: _selectedPaymentMethodId,
          savedAt: DateTime.now(),
        ),
      ),
    );
  }

  void _persistStockLogs() {
    if (_stockLogs.length > 200) {
      _stockLogs = _stockLogs.take(200).toList();
    }
    if (!repository.isDemoMode) {
      unawaited(storage.saveStockLogs(_stockLogs));
    }
  }

  /// Persistent disk storage directory path for JSON caches (`bakul_pos_cache`).
  String get localStorageDirectoryPath => storage.storageDirectoryPath;

  /// Clears ONLY product image disk & RAM cache; never touches offline queues or session.
  Future<int> clearProductImageCacheAsync() async {
    final removed = await ProductImageCacheService.instance.clearDiskCache();
    showToast(
      removed > 0
          ? 'Cache gambar dibersihkan ($removed file). Data transaksi & antrean tetap aman.'
          : 'Cache gambar sudah bersih.',
    );
    return removed;
  }

  void selectCustomer(Customer? customer) {
    _selectedCustomer = customer;
    _persistDraftCart();
    notifyListeners();
  }

  /// Creates or updates customer: hits API when online, or queues locally when offline!
  Future<Customer> saveCustomerAsync({
    String? editId,
    required String name,
    String phone = '',
    String address = '',
    String note = '',
    bool selectAfterSave = true,
  }) async {
    final cleanName = name.trim();
    final cleanPhone = phone.trim();
    final cleanAddress = address.trim();

    if (editId != null && editId.isNotEmpty) {
      Customer? result;
      try {
        result = await repository.updateCustomer(
          id: editId,
          name: cleanName,
          phone: cleanPhone,
          address: cleanAddress,
        );
      } on ApiException catch (e) {
        if (!e.isRetryable) {
          showToast(e.detailedMessage, isError: true);
          rethrow;
        }
        // Fallback local update when offline
        result = Customer(
          id: editId,
          name: cleanName,
          phone: cleanPhone,
          address: cleanAddress,
          note: note.trim(),
        );
      }

      final idx = _customers.indexWhere((c) => c.id == editId);
      if (idx != -1) {
        _customers[idx] = result;
      }
      if (_selectedCustomer?.id == editId || selectAfterSave) {
        _selectedCustomer = result;
      }
      unawaited(storage.saveCustomers(_customers));
      notifyListeners();
      showToast('Data pelanggan "$cleanName" diperbarui');
      return result;
    }

    // Creating a new customer
    try {
      final created = await repository.createCustomer(
        name: cleanName,
        phone: cleanPhone,
        address: cleanAddress,
      );
      _customers.insert(0, created);
      if (selectAfterSave) _selectedCustomer = created;
      unawaited(storage.saveCustomers(_customers));
      notifyListeners();
      showToast('Pelanggan "$cleanName" ditambahkan');
      return created;
    } on ApiException catch (e) {
      if (!e.isRetryable) {
        showToast(e.detailedMessage, isError: true);
        rethrow;
      }
      // Offline mode: create local pending customer and enqueue for sync!
      final localId = 'local-cust-${DateTime.now().millisecondsSinceEpoch}';
      final localCust = Customer(
        id: localId,
        name: cleanName,
        phone: cleanPhone,
        address: cleanAddress,
        note: note.trim(),
        isPendingSync: true,
      );
      _customers.insert(0, localCust);
      if (selectAfterSave) _selectedCustomer = localCust;
      unawaited(storage.saveCustomers(_customers));
      await syncEngine.enqueueOfflineCustomer(
        PendingCustomerMutation(
          localId: localId,
          name: cleanName,
          phone: cleanPhone,
          address: cleanAddress,
          createdAt: DateTime.now(),
        ),
      );
      _connectionStatus = ConnectionStatus.offline;
      notifyListeners();
      showToast('Pelanggan "$cleanName" disimpan lokal (menunggu internet)');
      return localCust;
    }
  }

  void setTransactionNote(String note) {
    if (_transactionNote == note) return;
    _transactionNote = note;
    _persistDraftCart();
    notifyListeners();
  }

  void setPaymentMethodOption(PaymentMethodOption option) {
    _hasUserChosenPaymentMethod = true;
    if (_selectedPaymentMethodId == option.id) return;
    _selectedPaymentMethodId = option.id;
    _persistDraftCart();
    notifyListeners();
  }

  void selectPaymentMethodByIndex(int index) {
    if (index < 0 || index >= _paymentMethods.length) return;
    final opt = _paymentMethods[index];
    setPaymentMethodOption(opt);
    showToast('Metode bayar: ${opt.name}');
  }

  // ==================== SHORTCUTS ====================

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

  void _persistCustomShortcuts() {
    final overrides = <PosShortcutAction, ShortcutCombo>{};
    for (final entry in _shortcuts.entries) {
      final def = _defaultShortcuts[entry.key];
      if (def == null || !entry.value.sameBinding(def)) {
        overrides[entry.key] = entry.value;
      }
    }
    unawaited(storage.saveCustomShortcuts(overrides));
  }

  String? updateShortcut(PosShortcutAction action, ShortcutCombo combo) {
    final conflict = findShortcutConflict(action, combo);
    if (conflict != null) {
      return 'Tombol "${combo.displayLabel}" sudah dipakai untuk "${conflict.label}"';
    }
    _shortcuts[action] = combo;
    _persistCustomShortcuts();
    notifyListeners();
    showToast('Shortcut "${action.label}" diubah ke ${combo.displayLabel}');
    return null;
  }

  void resetShortcut(PosShortcutAction action) {
    final def = _defaultShortcuts[action]!;
    _shortcuts[action] = def;
    _persistCustomShortcuts();
    notifyListeners();
    showToast('Shortcut "${action.label}" dikembalikan ke ${def.displayLabel}');
  }

  void resetAllShortcuts() {
    _shortcuts = Map<PosShortcutAction, ShortcutCombo>.from(_defaultShortcuts);
    _persistCustomShortcuts();
    notifyListeners();
    showToast('Semua pintasan keyboard dikembalikan ke default');
  }

  // ==================== CATALOG & CART SELECTION ====================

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

  void removeDiscount() {
    _discount = const DiscountState();
    _persistDraftCart();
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
    _persistDraftCart();
    notifyListeners();
  }

  void removeCharge(ChargeTab tab) {
    if (tab == ChargeTab.discount) {
      _discount = const DiscountState();
    }
    _persistDraftCart();
    notifyListeners();
  }

  // ==================== CART ACTIONS ====================

  bool _exceedsProductStock(Product product, double targetQty) {
    if (product.isWeighted) {
      return (targetQty * 1000).round() > (product.stock * 1000).round();
    }
    return targetQty > product.stock.floor() + 0.0001;
  }

  bool addProductToCart(
    Product product, {
    double qty = 1,
    int? subtotalOverride,
    bool fromScan = false,
  }) {
    final effectiveProduct = findProduct(product.id) ?? product;
    final hasStock = effectiveProduct.isWeighted
        ? (effectiveProduct.stock * 1000).round() > 0
        : effectiveProduct.stock.floor() > 0;
    if (!hasStock) {
      if (fromScan) _triggerScannerFlash(ScannerFlashState.error);
      showToast(
        'Stok "${effectiveProduct.name}" habis di kios ini',
        isError: true,
      );
      return false;
    }

    if (qty <= 0 ||
        (effectiveProduct.isWeighted && (qty * 1000).round() < 1)) {
      showToast('Jumlah pembelian harus lebih dari 0', isError: true);
      return false;
    }

    final addedSubtotal =
        subtotalOverride ?? (qty * effectiveProduct.price).round();
    final idx = _cart.indexWhere((c) => c.productId == effectiveProduct.id);
    final existingQty = idx != -1 ? _cart[idx].qty : 0.0;
    final nextQty = effectiveProduct.isWeighted
        ? double.parse((existingQty + qty).toStringAsFixed(4))
        : existingQty + qty;

    if (_exceedsProductStock(effectiveProduct, nextQty)) {
      if (fromScan) _triggerScannerFlash(ScannerFlashState.error);
      showToast(
        'Stok "${effectiveProduct.name}" hanya tersedia ${formatCleanDecimal(effectiveProduct.stock)} ${effectiveProduct.unit}',
        isError: true,
      );
      return false;
    }

    if (idx != -1) {
      final existing = _cart[idx];
      final nextSubtotal = effectiveProduct.isWeighted
          ? existing.subtotal + addedSubtotal
          : (nextQty * existing.price).round();
      _cart[idx] = existing.copyWith(
        name: effectiveProduct.name,
        category: effectiveProduct.category,
        image: effectiveProduct.image,
        price: effectiveProduct.price,
        qty: nextQty,
        subtotal: nextSubtotal,
        weightUnitFactor: effectiveProduct.weightUnitFactor,
      );
    } else {
      _cart.add(
        CartItem(
          productId: effectiveProduct.id,
          name: effectiveProduct.name,
          category: effectiveProduct.category,
          image: effectiveProduct.image,
          saleType: effectiveProduct.saleType,
          unit: effectiveProduct.unit,
          price: effectiveProduct.price,
          qty: effectiveProduct.isWeighted
              ? double.parse(qty.toStringAsFixed(4))
              : qty,
          subtotal: addedSubtotal,
          weightUnitFactor: effectiveProduct.weightUnitFactor,
        ),
      );
    }

    _selectedCartProductId = effectiveProduct.id;
    _triggerCartHighlight(effectiveProduct.id);
    _persistDraftCart();
    notifyListeners();

    if (fromScan) {
      _triggerScannerFlash(ScannerFlashState.success);
      final qtyLabel = effectiveProduct.isWeighted
          ? '${formatCleanDecimal(qty)} kg'
          : '${qty.round()} ${effectiveProduct.unit}';
      showToast('Scan berhasil: ${effectiveProduct.name} (+$qtyLabel)');
    }
    return true;
  }

  bool setWeightedCartItem({
    required Product product,
    required double kg,
    required int subtotal,
    required bool editingExisting,
  }) {
    final effectiveProduct = findProduct(product.id) ?? product;
    if ((effectiveProduct.stock * 1000).round() <= 0) {
      showToast(
        'Stok "${effectiveProduct.name}" habis di kios ini',
        isError: true,
      );
      return false;
    }
    if (kg <= 0 || (kg * 1000).round() < 1 || subtotal <= 0) {
      showToast('Berat harus lebih dari 0 (minimal 1 gram)', isError: true);
      return false;
    }

    final idx = _cart.indexWhere((c) => c.productId == effectiveProduct.id);
    final targetQty = (idx != -1 && !editingExisting)
        ? double.parse((_cart[idx].qty + kg).toStringAsFixed(4))
        : double.parse(kg.toStringAsFixed(4));

    if (_exceedsProductStock(effectiveProduct, targetQty)) {
      showToast(
        'Berat "${effectiveProduct.name}" melebihi stok kios (${formatCleanDecimal(effectiveProduct.stock)} ${effectiveProduct.unit})',
        isError: true,
      );
      return false;
    }

    if (idx != -1) {
      final existing = _cart[idx];
      if (editingExisting) {
        _cart[idx] = existing.copyWith(
          qty: targetQty,
          subtotal: subtotal,
        );
      } else {
        _cart[idx] = existing.copyWith(
          qty: targetQty,
          subtotal: existing.subtotal + subtotal,
        );
      }
      _triggerCartHighlight(effectiveProduct.id);
      _persistDraftCart();
      notifyListeners();
    } else {
      final added = addProductToCart(
        effectiveProduct,
        qty: kg,
        subtotalOverride: subtotal,
      );
      if (!added) return false;
    }
    showToast(
      '${effectiveProduct.name} (${formatCleanDecimal(targetQty)} kg) diperbarui',
    );
    return true;
  }

  void adjustUnitQty(String productId, int delta) {
    final idx = _cart.indexWhere((c) => c.productId == productId);
    if (idx == -1) return;
    final item = _cart[idx];
    final nextQty = item.qty.round() + delta;
    if (nextQty <= 0) {
      _cart.removeAt(idx);
    } else {
      if (delta > 0) {
        final prod = findProduct(productId);
        if (prod != null && nextQty > prod.stock.floor()) {
          showToast(
            'Stok "${prod.name}" maksimal ${formatCleanDecimal(prod.stock)} ${prod.unit}',
            isError: true,
          );
          return;
        }
      }
      _cart[idx] = item.copyWith(
        qty: nextQty.toDouble(),
        subtotal: nextQty * item.price,
      );
    }
    _persistDraftCart();
    notifyListeners();
  }

  void adjustWeightQty(String productId, double deltaKg) {
    final idx = _cart.indexWhere((c) => c.productId == productId);
    if (idx == -1) return;
    final item = _cart[idx];
    var nextQty = double.parse((item.qty + deltaKg).toStringAsFixed(4));
    if (nextQty <= 0) {
      _cart.removeAt(idx);
    } else {
      if (deltaKg > 0) {
        final prod = findProduct(productId);
        if (prod != null) {
          final maxGrams = (prod.stock * 1000).round();
          final currentGrams = (item.qty * 1000).round();
          final nextGrams = (nextQty * 1000).round();
          if (currentGrams >= maxGrams) {
            showToast(
              'Stok "${prod.name}" maksimal ${formatCleanDecimal(prod.stock)} ${prod.unit}',
              isError: true,
            );
            return;
          }
          if (nextGrams > maxGrams) {
            nextQty = double.parse(prod.stock.toStringAsFixed(4));
            showToast(
              'Mencapai batas stok "${prod.name}" (${formatCleanDecimal(prod.stock)} ${prod.unit})',
              isError: true,
            );
          }
        }
      }
      _cart[idx] = item.copyWith(
        qty: nextQty,
        subtotal: (nextQty * item.price).round(),
      );
    }
    _persistDraftCart();
    notifyListeners();
  }

  void removeCartItem(String productId) {
    _cart.removeWhere((c) => c.productId == productId);
    if (_selectedCartProductId == productId) {
      _selectedCartProductId = _cart.isNotEmpty ? _cart.last.productId : null;
    }
    _persistDraftCart();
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
    _hasUserChosenPaymentMethod = false;
    _selectedPaymentMethodId = _defaultPaymentMethodId;
    _persistDraftCart();
    notifyListeners();
    if (!silent) {
      showToast('Keranjang dikosongkan');
    }
  }

  // ==================== BARCODE SCANNING ====================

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

    // If online in API mode, asynchronously check server fallback GET /barang/barcode/{code}
    if (!repository.isDemoMode &&
        _activeKios != null &&
        _connectionStatus != ConnectionStatus.offline) {
      unawaited(
        _lookupBarcodeFromServer(
          code,
          kiosId: _activeKios!.id,
          onUnknownBarcodeRegister: onUnknownBarcodeRegister,
        ),
      );
      return false;
    }

    _notifyUnknownBarcode(code, onUnknownBarcodeRegister);
    return false;
  }

  Future<void> _lookupBarcodeFromServer(
    String code, {
    required String kiosId,
    void Function(String unknownCode)? onUnknownBarcodeRegister,
  }) async {
    try {
      final found = await repository.fetchProductByBarcode(
        code,
        kiosId: kiosId,
      );
      if (_disposed) return;
      if (found != null) {
        final idx = _products.indexWhere((p) => p.id == found.id);
        if (idx == -1) {
          _products.insert(0, found);
        } else {
          _products[idx] = found;
        }
        unawaited(storage.saveProductsForKios(kiosId, _products));
        addProductToCart(found, fromScan: true);
        return;
      }
    } on ApiException catch (e) {
      if (e.isRetryable) {
        _connectionStatus = ConnectionStatus.offline;
      }
    }
    if (!_disposed) {
      _notifyUnknownBarcode(code, onUnknownBarcodeRegister);
    }
  }

  void _notifyUnknownBarcode(
    String code,
    void Function(String unknownCode)? onUnknownBarcodeRegister,
  ) {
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
  }

  // ==================== ASYNC OFFLINE-FIRST CHECKOUT ====================

  /// Saves every sale immediately to the local durable queue (works 100% offline!),
  /// updates local stock optimistically, clears the cart, and triggers background API sync.
  /// Builds and persists local sale draft (optimistic stock deduction + cart reset).
  TransactionRecord? _createLocalSaleDraft({
    required PaymentMethodOption method,
    required int paidAmount,
    String transferReference = '',
  }) {
    if (_cart.isEmpty) return null;
    if (isUnassignedLocation) {
      showToast(unassignedLocationMessage, isError: true);
      return null;
    }

    final t = totals;
    final isCash = method.isCash;
    final finalPaid = isCash ? paidAmount : t.total;

    if (isCash && finalPaid < t.total) {
      showToast('Uang diterima masih kurang dari total tagihan', isError: true);
      return null;
    }

    final kios = _activeKios ??
        (_kiosList.isNotEmpty
            ? _kiosList.first
            : const KiosLocation(
                id: '1',
                code: 'KIOS-01',
                name: 'Kios Aktif',
                address: '-',
                phone: '-',
              ));
    final now = DateTime.now();
    final ymd = _formatCompactYmd(now);
    final seq = _localOffSeq++;
    final localId =
        'RTL-$ymd-OFF-${now.millisecondsSinceEpoch % 100000}-$seq';
    // Provisional code uses the same `RTL-YYYYMMDD-...` convention as backend DB
    // (`PenjualanService::buat`) until server returns the official 5-digit DB ID.
    final provisionalCode = repository.isDemoMode
        ? 'RTL-$ymd-${_trxCounter.toString().padLeft(5, '0')}'
        : 'RTL-$ymd-OFF${seq.toString().padLeft(2, '0')}';

    final trx = TransactionRecord(
      id: provisionalCode,
      localId: localId,
      syncStatus: TransactionSyncStatus.pending,
      timestamp: now,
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

    if (repository.isDemoMode) {
      _trxCounter += 1;
    }

    // Optimistically update local cached stock so cashier sees real remaining stock offline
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
            id: 'LOG-${now.millisecondsSinceEpoch}-${sold.productId}',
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

    _persistStockLogs();
    if (_activeKios != null && !repository.isDemoMode) {
      unawaited(storage.saveProductsForKios(_activeKios!.id, _products));
    }

    resetCurrentCart(silent: true);
    return trx;
  }

  /// Synchronous offline-first checkout (used by unit tests & fire-and-forget callers).
  TransactionRecord? completeSale({
    required PaymentMethodOption method,
    required int paidAmount,
    String transferReference = '',
  }) {
    final trx = _createLocalSaleDraft(
      method: method,
      paidAmount: paidAmount,
      transferReference: transferReference,
    );
    if (trx == null) return null;

    // Enqueue to durable local queue & trigger asynchronous background upload!
    unawaited(
      syncEngine.enqueueTransaction(
        trx,
        triggerImmediateFlush: _connectionStatus != ConnectionStatus.offline,
      ),
    );

    if (_connectionStatus == ConnectionStatus.offline) {
      showToast(
        'Transaksi ${trx.id} disimpan lokal — akan dikirim otomatis saat internet aktif',
      );
    }

    if (_printerSettings.autoPrintOnCheckout) {
      unawaited(printReceiptAsync(trx));
    }

    return trx;
  }

  /// Online-first checkout with durable offline fallback:
  /// - Persists to local queue immediately (power-loss safe).
  /// - When online, awaits server `POST /api/v1/penjualan` so the receipt & printer
  ///   receive the EXACT official database `no_invoice` (`RTL-YYYYMMDD-00000`) that
  ///   appears in Laporan Kasir Harian & Web.
  /// - When offline/unreachable, returns the durable local draft (`RTL-YYYYMMDD-OFFxx`)
  ///   and auto-syncs once connectivity returns.
  Future<TransactionRecord?> completeSaleAsync({
    required PaymentMethodOption method,
    required int paidAmount,
    String transferReference = '',
  }) async {
    final trx = _createLocalSaleDraft(
      method: method,
      paidAmount: paidAmount,
      transferReference: transferReference,
    );
    if (trx == null) return null;

    await syncEngine.enqueueTransaction(
      trx,
      triggerImmediateFlush: false,
    );

    if (_connectionStatus != ConnectionStatus.offline) {
      await syncEngine.flushQueue();
    }

    final resolved = resolveLatestTransaction(trx);

    if (resolved.isUnsynced) {
      showToast(
        'Transaksi ${resolved.id} disimpan lokal — nomor invoice server akan diperbarui otomatis saat internet aktif',
      );
    }

    if (_printerSettings.autoPrintOnCheckout) {
      unawaited(printReceiptAsync(resolved));
    }

    return resolved;
  }

  // ==================== HISTORY & DAILY REPORT (API + LOCAL FALLBACK) ====================

  Future<void> refreshSalesHistory({
    DateTime? date,
    String? query,
  }) async {
    if (!isAuthenticated || repository.isDemoMode) return;
    try {
      String? dateStr;
      if (date != null) {
        dateStr = _formatIsoDate(date);
      }
      final remote = await repository.fetchSalesHistory(
        dari: dateStr,
        sampai: dateStr,
        query: query,
        perPage: 100,
        knownMethods: _paymentMethods,
      );
      if (_disposed) return;

      // Preserve detailed items we already have cached locally for the same serverId
      final existingByServerId = <int, TransactionRecord>{};
      for (final t in _syncedTransactions) {
        if (t.serverId != null && t.items.isNotEmpty) {
          existingByServerId[t.serverId!] = t;
        }
      }

      final merged = remote.map((r) {
        if (r.serverId != null && r.items.isEmpty) {
          final cached = existingByServerId[r.serverId!];
          if (cached != null) return cached;
        }
        return r;
      }).toList();

      if (date == null && (query == null || query.trim().isEmpty)) {
        _syncedTransactions = merged;
        unawaited(storage.saveCachedTransactions(_syncedTransactions));
      } else {
        // Merge filtered results into cache without erasing other dates
        for (final r in merged) {
          final idx = _syncedTransactions.indexWhere(
            (t) =>
                (r.serverId != null && t.serverId == r.serverId) ||
                t.id == r.id,
          );
          if (idx == -1) {
            _syncedTransactions.add(r);
          } else if (r.items.isNotEmpty) {
            _syncedTransactions[idx] = r;
          }
        }
        _syncedTransactions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      }

      _connectionStatus = ConnectionStatus.online;
      notifyListeners();
    } on ApiException catch (e) {
      if (e.isRetryable && !_disposed) {
        _connectionStatus = ConnectionStatus.offline;
        notifyListeners();
      }
    }
  }

  /// Loads full receipt detail (`GET /penjualan/{id}`) when opening a server transaction
  /// whose list entry omitted `detail` & `pembayaran`.
  Future<TransactionRecord> loadTransactionDetail(TransactionRecord trx) async {
    if (trx.items.isNotEmpty || trx.serverId == null || repository.isDemoMode) {
      return trx;
    }
    try {
      final detailed = await repository.fetchSaleDetail(
        trx.serverId!,
        knownMethods: _paymentMethods,
      );
      if (!_disposed) {
        final idx = _syncedTransactions.indexWhere(
          (t) => t.serverId == detailed.serverId,
        );
        if (idx != -1) {
          _syncedTransactions[idx] = detailed;
          unawaited(storage.saveCachedTransactions(_syncedTransactions));
          notifyListeners();
        }
      }
      return detailed;
    } on ApiException {
      return trx;
    }
  }

  Future<LaporanKasirHarianDto?> loadDailyReport({
    required DateTime date,
    String? cashierId,
  }) async {
    if (!isAuthenticated || repository.isDemoMode) return null;
    final dateStr = _formatIsoDate(date);
    final intUser =
        (cashierId != null && cashierId != 'all') ? int.tryParse(cashierId) : null;
    final key = '$dateStr|${intUser ?? 'all'}';
    try {
      final report = await repository.fetchDailyReport(
        tanggal: dateStr,
        idUser: intUser,
      );
      if (_disposed) return report;
      _remoteDailyReport = report;
      _remoteDailyReportKey = key;
      _connectionStatus = ConnectionStatus.online;
      if (report != null) {
        unawaited(
          storage.saveCachedDailyReport(
            CachedDailyReportSnapshot(key: key, report: report),
          ),
        );
      }
      notifyListeners();
      return report;
    } on ApiException catch (e) {
      if (e.isRetryable && !_disposed) {
        _connectionStatus = ConnectionStatus.offline;
        notifyListeners();
      }
      return _remoteDailyReportKey == key ? _remoteDailyReport : null;
    }
  }

  String _formatIsoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // ==================== HOLD & RESUME ORDERS (LOCAL PERSISTED) ====================

  void holdCurrentOrder() {
    if (_cart.isEmpty) {
      showToast('Keranjang masih kosong, tidak ada pesanan untuk ditahan');
      return;
    }

    final kiosId = _activeKios?.id ??
        (_kiosList.isNotEmpty ? _kiosList.first.id : 'kios-1');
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
    unawaited(storage.saveHeldOrders(_heldOrders));
    resetCurrentCart(silent: true);
    showToast('Pesanan ${draft.customerName} disimpan ke Draft');
  }

  void resumeHeldOrder(String draftId) {
    final idx = _heldOrders.indexWhere((d) => d.id == draftId);
    if (idx == -1) return;
    final draft = _heldOrders.removeAt(idx);
    unawaited(storage.saveHeldOrders(_heldOrders));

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
    _persistDraftCart();
    notifyListeners();
    showToast('Melanjutkan pesanan ${draft.customerName}');
  }

  void deleteHeldOrder(String draftId) {
    _heldOrders.removeWhere((d) => d.id == draftId);
    unawaited(storage.saveHeldOrders(_heldOrders));
    notifyListeners();
  }

  // ==================== ADMIN PRODUCT MANAGEMENT ====================

  Future<bool> saveProductAsync({
    String? editId,
    required String name,
    required String category,
    required SaleType saleType,
    required String unit,
    required int price,
    String barcode = '',
    String sku = '',
    String image = '',
    void Function(String message, Map<String, String> fieldErrors)?
        onValidationError,
  }) async {
    if (!isAdmin) {
      const msg = 'Hanya role Admin yang dapat mengelola master produk';
      showToast(msg, isError: true);
      onValidationError?.call(msg, const {});
      return false;
    }
    final cleanBarcode = barcode.trim();
    if (cleanBarcode.isNotEmpty) {
      final duplicate = _products.any(
        (p) =>
            p.id != editId &&
            p.barcode.trim().toLowerCase() == cleanBarcode.toLowerCase(),
      );
      if (duplicate) {
        const msg = 'Barcode sudah digunakan oleh produk lain.';
        onValidationError?.call(msg, const {'barcode': msg});
        return false;
      }
    }
    final cleanUnit = saleType == SaleType.weight
        ? 'kg'
        : (unit.trim().isEmpty ? 'pcs' : unit.trim());
    final isLocalFile =
        image.trim().isNotEmpty && !image.trim().toLowerCase().startsWith('http');

    if (editId != null && editId.isNotEmpty) {
      final idx = _products.indexWhere((p) => p.id == editId);
      if (idx == -1) return false;
      final existing = _products[idx];
      final draft = existing.copyWith(
        barcode: cleanBarcode.isEmpty ? existing.barcode : cleanBarcode,
        sku: sku.trim().isEmpty ? existing.sku : sku.trim(),
        name: name.trim(),
        category: category,
        saleType: saleType,
        unit: cleanUnit,
        price: price,
        image: image.trim(),
      );

      Product updated = draft;
      if (!repository.isDemoMode) {
        try {
          updated = await repository.updateProduct(
            draft,
            localImagePath: isLocalFile ? image.trim() : null,
          );
        } on ApiException catch (e) {
          onValidationError?.call(e.detailedMessage, e.flatFieldErrors);
          if (e.flatFieldErrors.isEmpty) {
            showToast(e.detailedMessage, isError: true);
          }
          return false;
        }
      }

      _products[idx] = updated;
      if (!repository.isDemoMode && updated.image.isNotEmpty) {
        if (existing.image.isNotEmpty && existing.image != updated.image) {
          unawaited(ProductImageCacheService.instance.evictUrl(existing.image));
        }
        unawaited(
          ProductImageCacheService.instance.getOrFetchImage(updated.image),
        );
      }
      if (_activeKios != null) {
        unawaited(storage.saveProductsForKios(_activeKios!.id, _products));
      }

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
      notifyListeners();
      showToast('Produk "$name" berhasil diperbarui');
      return true;
    }

    final nextNum = _products.length + 1;
    final padded3 = nextNum.toString().padLeft(3, '0');
    final padded5 = nextNum.toString().padLeft(5, '0');
    final draft = Product(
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
      satuanBesar: saleType == SaleType.weight ? 'kg' : 'dus',
      satuanKecil: saleType == SaleType.weight ? 'gram' : cleanUnit,
      jumlahPerSatuanBesar: saleType == SaleType.weight ? 1000 : 1,
      weightUnitFactor: saleType == SaleType.weight ? 1000 : 1,
    );

    Product created = draft;
    if (!repository.isDemoMode) {
      try {
        created = await repository.createProduct(
          draft,
          localImagePath: isLocalFile ? image.trim() : null,
        );
      } on ApiException catch (e) {
        onValidationError?.call(e.detailedMessage, e.flatFieldErrors);
        if (e.flatFieldErrors.isEmpty) {
          showToast(e.detailedMessage, isError: true);
        }
        return false;
      }
    }

    _products.insert(0, created);
    if (!repository.isDemoMode && created.image.isNotEmpty) {
      unawaited(
        ProductImageCacheService.instance.getOrFetchImage(created.image),
      );
    }
    if (_activeKios != null) {
      unawaited(storage.saveProductsForKios(_activeKios!.id, _products));
    }
    notifyListeners();
    showToast('Produk "$name" berhasil ditambahkan');
    return true;
  }

  Future<void> toggleProductActive(String productId) async {
    if (!isAdmin) return;
    final idx = _products.indexWhere((p) => p.id == productId);
    if (idx == -1) return;
    final p = _products[idx];
    final nextActive = !p.isActive;
    final updated = p.copyWith(isActive: nextActive);

    if (!repository.isDemoMode) {
      try {
        await repository.updateProduct(updated);
      } on ApiException catch (e) {
        showToast(e.detailedMessage, isError: true);
        return;
      }
    }

    _products[idx] = updated;
    if (_activeKios != null) {
      unawaited(storage.saveProductsForKios(_activeKios!.id, _products));
    }
    notifyListeners();
    showToast(
      nextActive
          ? '"${p.name}" diaktifkan di katalog Kasir'
          : '"${p.name}" dinonaktifkan dari katalog Kasir',
    );
  }

  Future<void> deleteProduct(String productId) async {
    if (!isAdmin) return;
    final idx = _products.indexWhere((p) => p.id == productId);
    if (idx == -1) return;
    final target = _products[idx];

    if (!repository.isDemoMode) {
      try {
        await repository.deleteProduct(productId);
      } on ApiException catch (e) {
        showToast(
          e.isConflict
              ? '${e.detailedMessage} Gunakan status Nonaktif sebagai alternatif.'
              : e.detailedMessage,
          isError: true,
        );
        return;
      }
    }

    _products.removeAt(idx);
    _cart.removeWhere((c) => c.productId == productId);
    if (_activeKios != null) {
      unawaited(storage.saveProductsForKios(_activeKios!.id, _products));
    }
    notifyListeners();
    showToast('Produk "${target.name}" dihapus dari master produk');
  }

  // ==================== LOCAL / DEMO STOCK & WAREHOUSE HELPERS ====================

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
        note: note.trim().isEmpty
            ? '${type.label} oleh $cashierName'
            : note.trim(),
      ),
    );
    _persistStockLogs();
    if (_activeKios != null && !repository.isDemoMode) {
      unawaited(storage.saveProductsForKios(_activeKios!.id, _products));
    }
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

  Future<void> refreshWarehouseRequests() async {
    if (!isAuthenticated || repository.isDemoMode) return;
    try {
      final kiosId = _activeKios != null ? int.tryParse(_activeKios!.id) : null;
      final list = await repository.fetchWarehouseRequests(lokasiId: kiosId);
      if (_disposed) return;
      _warehouseRequests = list;
      unawaited(storage.saveWarehouseRequests(_warehouseRequests));
      notifyListeners();
    } on ApiException catch (e) {
      if (e.isRetryable && !_disposed) {
        _connectionStatus = ConnectionStatus.offline;
        notifyListeners();
      }
    }
  }

  Future<void> createWarehouseRequest({
    required List<WarehouseRequestItem> items,
    required RequestPriority priority,
    String? warehouseId,
    String? neededDate,
    String note = '',
  }) async {
    if (items.isEmpty) return;
    if (isUnassignedLocation) {
      showToast(unassignedLocationMessage, isError: true);
      return;
    }

    if (repository.isDemoMode) {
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
      return;
    }

    final now = DateTime.now();
    final ref =
        'REQ-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch % 100000}';
    final targetWh = warehouseId != null
        ? _warehouseList.cast<WarehouseLocation?>().firstWhere(
              (w) => w?.id == warehouseId,
              orElse: () => null,
            )
        : null;
    final draft = WarehouseRequest(
      id: ref,
      ref: ref,
      createdAt: now,
      requestedBy: cashierName,
      priority: priority,
      status: RequestStatus.pending,
      items: List<WarehouseRequestItem>.from(items),
      note: note.trim(),
      kiosId: _activeKios?.id,
      kiosName: _activeKios?.name,
      warehouseId: targetWh?.id ?? warehouseId,
      warehouseName: targetWh?.name,
      neededDate: neededDate,
      isPendingSync: true,
    );

    try {
      final created = await repository.createWarehouseRequest(draft);
      if (_disposed) return;
      _warehouseRequests.insert(0, created);
      unawaited(storage.saveWarehouseRequests(_warehouseRequests));
      notifyListeners();
      showToast('Permintaan ${created.id} (${items.length} item) dikirim ke gudang');
    } on ApiException catch (e) {
      if (e.isRetryable) {
        await syncEngine.enqueueOfflineRequest(draft);
        _connectionStatus = ConnectionStatus.offline;
        notifyListeners();
        showToast(
          'Permintaan $ref disimpan lokal — akan dikirim otomatis saat internet aktif',
        );
      } else {
        showToast(e.detailedMessage, isError: true);
      }
    }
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

    _persistStockLogs();
    if (_activeKios != null && !repository.isDemoMode) {
      unawaited(storage.saveProductsForKios(_activeKios!.id, _products));
    }
    notifyListeners();
    showToast('${req.id} diterima! Stok kios bertambah otomatis');
  }

  Future<void> cancelWarehouseRequest(
    String requestId, {
    String? reason,
  }) async {
    final idx = _warehouseRequests.indexWhere((r) => r.id == requestId);
    if (idx == -1) return;
    final target = _warehouseRequests[idx];

    if (repository.isDemoMode || target.serverId == null) {
      _warehouseRequests.removeAt(idx);
      notifyListeners();
      showToast('Permintaan ${target.id} dibatalkan');
      return;
    }

    try {
      final cancelled = await repository.cancelWarehouseRequest(
        target.serverId!,
        reason: reason,
      );
      if (_disposed) return;
      _warehouseRequests[idx] = cancelled;
      unawaited(storage.saveWarehouseRequests(_warehouseRequests));
      notifyListeners();
      showToast('Permintaan ${cancelled.id} dibatalkan');
    } on ApiException catch (e) {
      showToast(e.detailedMessage, isError: true);
    }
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

  // ==================== TOASTS & FEEDBACK ====================

  void showToast(
    String message, {
    bool isError = false,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(milliseconds: 2400),
  }) {
    if (_disposed) return;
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
    if (_toasts.length != before && !_disposed) {
      notifyListeners();
    }
  }

  void _triggerScannerFlash(ScannerFlashState state) {
    _scannerFlash = state;
    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(milliseconds: 550), () {
      if (_disposed) return;
      _scannerFlash = ScannerFlashState.idle;
      notifyListeners();
    });
  }

  void _triggerCartHighlight(String productId) {
    _lastAddedProductId = productId;
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(milliseconds: 550), () {
      if (_disposed) return;
      _lastAddedProductId = null;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    syncEngine.dispose();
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
