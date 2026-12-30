import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../models/api_dtos.dart';
import '../models/pos_models.dart';
import '../models/shortcut_config.dart';

class CachedDailyReportSnapshot {
  final String key;
  final LaporanKasirHarianDto report;

  const CachedDailyReportSnapshot({
    required this.key,
    required this.report,
  });

  Map<String, dynamic> toJson() => {
        'key': key,
        'report': report.toJson(),
      };

  static CachedDailyReportSnapshot? fromJson(Map<String, dynamic> json) {
    final key = (json['key'] ?? '').toString();
    final reportRaw = json['report'];
    if (key.isEmpty || reportRaw is! Map) return null;
    try {
      return CachedDailyReportSnapshot(
        key: key,
        report: LaporanKasirHarianDto.fromJson(
          Map<String, dynamic>.from(reportRaw),
        ),
      );
    } catch (_) {
      return null;
    }
  }
}

class StoredSession {
  final String? token;
  final DateTime? expiresAt;
  final EmployeeUser? user;
  final KiosLocation? activeKios;

  const StoredSession({
    this.token,
    this.expiresAt,
    this.user,
    this.activeKios,
  });

  bool get hasSession =>
      token != null && token!.isNotEmpty && user != null;
}

class LocalMasterCacheSnapshot {
  final List<KiosLocation> kiosList;
  final List<PaymentMethodOption> paymentMethods;
  final List<Customer> customers;
  final List<Product> products;
  final DateTime? lastMasterRefreshAt;

  const LocalMasterCacheSnapshot({
    this.kiosList = const [],
    this.paymentMethods = const [],
    this.customers = const [],
    this.products = const [],
    this.lastMasterRefreshAt,
  });

  bool get hasAnyMasterData =>
      kiosList.isNotEmpty || paymentMethods.isNotEmpty || products.isNotEmpty;
}

/// Abstract local durable store for session, master data cache, and offline transaction queues.
abstract class LocalStorage {
  Future<void> init();

  // Config & Preferences
  Future<String> loadServerUrl();
  Future<void> saveServerUrl(String url);

  Future<int> loadMasterRefreshMinutes();
  Future<void> saveMasterRefreshMinutes(int minutes);

  Future<DateTime?> loadLastMasterRefreshAt();
  Future<void> saveLastMasterRefreshAt(DateTime timestamp);

  // Session
  Future<StoredSession> loadSession();
  Future<void> saveSession({
    required String token,
    DateTime? expiresAt,
    required EmployeeUser user,
    KiosLocation? activeKios,
  });
  Future<void> saveActiveKios(KiosLocation? kios);
  Future<void> clearSession();

  // Master Data Cache
  Future<List<KiosLocation>> loadKiosList();
  Future<void> saveKiosList(List<KiosLocation> items);

  Future<List<PaymentMethodOption>> loadPaymentMethods();
  Future<void> savePaymentMethods(List<PaymentMethodOption> items);

  Future<List<Customer>> loadCustomers();
  Future<void> saveCustomers(List<Customer> items);

  Future<List<Product>> loadProductsForKios(String kiosId);
  Future<void> saveProductsForKios(String kiosId, List<Product> items);

  // Offline Queues & Cached History
  Future<List<TransactionRecord>> loadPendingTransactions();
  Future<void> savePendingTransactions(List<TransactionRecord> items);

  Future<List<PendingCustomerMutation>> loadPendingCustomers();
  Future<void> savePendingCustomers(List<PendingCustomerMutation> items);

  Future<List<TransactionRecord>> loadCachedTransactions();
  Future<void> saveCachedTransactions(List<TransactionRecord> items);

  Future<List<HeldOrder>> loadHeldOrders();
  Future<void> saveHeldOrders(List<HeldOrder> items);

  // New caches: Active Shift, Warehouses, Expense Categories, Warehouse Requests
  Future<ShiftRecord?> loadActiveShift();
  Future<void> saveActiveShift(ShiftRecord? shift);

  Future<List<WarehouseLocation>> loadWarehouseList();
  Future<void> saveWarehouseList(List<WarehouseLocation> items);

  Future<List<ExpenseCategory>> loadExpenseCategories();
  Future<void> saveExpenseCategories(List<ExpenseCategory> items);

  Future<List<WarehouseRequest>> loadWarehouseRequests();
  Future<void> saveWarehouseRequests(List<WarehouseRequest> items);

  Future<List<WarehouseRequest>> loadPendingRequests();
  Future<void> savePendingRequests(List<WarehouseRequest> items);

  // Recent Login History (never stores passwords)
  Future<List<RecentLoginAccount>> loadRecentLogins();
  Future<void> saveRecentLogins(List<RecentLoginAccount> items);

  // Printer Settings (macOS & Windows)
  Future<PrinterSettings> loadPrinterSettings();
  Future<void> savePrinterSettings(PrinterSettings settings);

  // Custom Keyboard Shortcuts
  Future<Map<PosShortcutAction, ShortcutCombo>> loadCustomShortcuts();
  Future<void> saveCustomShortcuts(
    Map<PosShortcutAction, ShortcutCombo> overrides,
  );

  // Operational Persistent Caches (survive Windows shutdown/restart)
  Future<DraftCartSnapshot?> loadDraftCart();
  Future<void> saveDraftCart(DraftCartSnapshot? draft);

  Future<Map<String, double>> loadWarehouseStock(String warehouseId);
  Future<void> saveWarehouseStock(
    String warehouseId,
    Map<String, double> stockMap,
  );

  Future<List<StockMutationLog>> loadStockLogs();
  Future<void> saveStockLogs(List<StockMutationLog> items);

  Future<List<ShiftRecord>> loadShiftHistory();
  Future<void> saveShiftHistory(List<ShiftRecord> items);

  Future<List<CashExpenseRecord>> loadCashExpenses();
  Future<void> saveCashExpenses(List<CashExpenseRecord> items);

  Future<List<OpnameRecord>> loadOpnameHistory();
  Future<void> saveOpnameHistory(List<OpnameRecord> items);

  Future<CachedDailyReportSnapshot?> loadCachedDailyReport();
  Future<void> saveCachedDailyReport(CachedDailyReportSnapshot? snapshot);

  /// Directory path where persistent JSON caches live on disk (empty on web/memory).
  String get storageDirectoryPath;
}

/// Production desktop local store: SharedPreferences for small metadata/session,
/// and atomic JSON files in Application Support Directory for master cache & offline queues.
class DiskLocalStorage implements LocalStorage {
  static const _kServerUrl = 'bakul_server_url';
  static const _kRefreshMinutes = 'bakul_master_refresh_minutes';
  static const _kLastMasterRefresh = 'bakul_last_master_refresh_at';
  static const _kAuthToken = 'bakul_auth_token';
  static const _kTokenExpiry = 'bakul_token_expires_at';
  static const _kUserJson = 'bakul_current_user_json';
  static const _kActiveKiosJson = 'bakul_active_kios_json';
  static const _kActiveShiftJson = 'bakul_active_shift_json';
  static const _kPrinterSettingsJson = 'bakul_printer_settings_json';
  static const _kCustomShortcutsJson = 'bakul_custom_shortcuts_json';

  SharedPreferences? _prefs;
  Directory? _cacheDir;
  final Directory? customDirectory;

  DiskLocalStorage({this.customDirectory});

  @override
  String get storageDirectoryPath => _cacheDir?.path ?? '';

  @override
  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    if (_cacheDir == null && !kIsWeb) {
      final base = customDirectory ?? await getApplicationSupportDirectory();
      final dir = Directory('${base.path}${Platform.pathSeparator}bakul_pos_cache');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _cacheDir = dir;
      // Clean orphan `.tmp` files left behind by an abrupt Windows shutdown/power loss
      try {
        await for (final entity in dir.list(followLinks: false)) {
          if (entity is File && entity.path.endsWith('.tmp')) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      } catch (_) {}
    }
  }

  Future<SharedPreferences> get _ensurePrefs async {
    if (_prefs == null) await init();
    return _prefs!;
  }

  Future<File?> _fileFor(String name) async {
    if (kIsWeb) return null;
    if (_cacheDir == null) await init();
    return File('${_cacheDir!.path}${Platform.pathSeparator}$name');
  }

  /// Windows-safe crash-proof write:
  /// 1. Write full JSON to `.tmp` with `flush: true`.
  /// 2. Preserve existing good file at `.bak` before replacing.
  /// 3. Rename `.tmp` into target (deleting target first on Windows NTFS when needed).
  /// 4. Remove `.bak` once target is safely committed.
  Future<void> _atomicWriteString(String fileName, String encoded) async {
    final file = await _fileFor(fileName);
    if (file == null) {
      final prefs = await _ensurePrefs;
      await prefs.setString('file_$fileName', encoded);
      return;
    }

    final tmp = File('${file.path}.tmp');
    final bak = File('${file.path}.bak');
    await tmp.writeAsString(encoded, flush: true);

    if (await file.exists()) {
      try {
        if (await bak.exists()) {
          await bak.delete();
        }
        await file.copy(bak.path);
      } catch (_) {}

      try {
        await tmp.rename(file.path);
      } catch (_) {
        // Windows NTFS fails rename() when destination already exists
        try {
          if (await file.exists()) {
            await file.delete();
          }
          await tmp.rename(file.path);
        } catch (_) {
          await file.writeAsString(encoded, flush: true);
          if (await tmp.exists()) {
            try {
              await tmp.delete();
            } catch (_) {}
          }
        }
      }

      if (await bak.exists()) {
        try {
          await bak.delete();
        } catch (_) {}
      }
    } else {
      await tmp.rename(file.path);
    }
  }

  Future<void> _deleteJsonFile(String fileName) async {
    final file = await _fileFor(fileName);
    if (file == null) {
      final prefs = await _ensurePrefs;
      await prefs.remove('file_$fileName');
      return;
    }
    for (final candidate in [file, File('${file.path}.bak'), File('${file.path}.tmp')]) {
      try {
        if (await candidate.exists()) {
          await candidate.delete();
        }
      } catch (_) {}
    }
  }

  /// Reads JSON with automatic `.bak` recovery if primary file was truncated/corrupted
  /// during an unexpected Windows power loss.
  Future<dynamic> _readJsonDecoded(String fileName) async {
    final file = await _fileFor(fileName);
    if (file == null) {
      try {
        final prefs = await _ensurePrefs;
        final raw = prefs.getString('file_$fileName');
        if (raw == null || raw.trim().isEmpty) return null;
        return jsonDecode(raw);
      } catch (_) {
        return null;
      }
    }

    final bak = File('${file.path}.bak');
    for (final candidate in [file, bak]) {
      try {
        if (!await candidate.exists()) continue;
        final raw = await candidate.readAsString();
        if (raw.trim().isEmpty) continue;
        final decoded = jsonDecode(raw);
        // If recovered from .bak, restore primary file immediately
        if (candidate.path == bak.path) {
          try {
            await _atomicWriteString(fileName, raw);
          } catch (_) {}
        }
        return decoded;
      } catch (_) {
        // Primary corrupted -> loop falls through to .bak recovery
      }
    }
    return null;
  }

  /// Atomic write via temp file + backup + rename to prevent corrupt JSON on crash/power loss.
  Future<void> _writeJsonList(
    String fileName,
    List<Map<String, dynamic>> data,
  ) =>
      _atomicWriteString(fileName, jsonEncode(data));

  Future<List<Map<String, dynamic>>> _readJsonList(String fileName) async {
    final decoded = await _readJsonDecoded(fileName);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<void> _writeJsonMap(
    String fileName,
    Map<String, dynamic> data,
  ) =>
      _atomicWriteString(fileName, jsonEncode(data));

  Future<Map<String, dynamic>?> _readJsonMap(String fileName) async {
    final decoded = await _readJsonDecoded(fileName);
    if (decoded is! Map) return null;
    return Map<String, dynamic>.from(decoded);
  }

  @override
  Future<String> loadServerUrl() async {
    final prefs = await _ensurePrefs;
    return ApiConfig.normalizeBaseUrl(
      prefs.getString(_kServerUrl) ?? ApiConfig.defaultBaseUrl,
    );
  }

  @override
  Future<void> saveServerUrl(String url) async {
    final prefs = await _ensurePrefs;
    await prefs.setString(_kServerUrl, ApiConfig.normalizeBaseUrl(url));
  }

  @override
  Future<int> loadMasterRefreshMinutes() async {
    final prefs = await _ensurePrefs;
    final val = prefs.getInt(_kRefreshMinutes);
    if (val == null || val < 1) return ApiConfig.defaultMasterRefreshMinutes;
    return val;
  }

  @override
  Future<void> saveMasterRefreshMinutes(int minutes) async {
    final prefs = await _ensurePrefs;
    await prefs.setInt(_kRefreshMinutes, minutes.clamp(1, 1440));
  }

  @override
  Future<DateTime?> loadLastMasterRefreshAt() async {
    final prefs = await _ensurePrefs;
    final raw = prefs.getString(_kLastMasterRefresh);
    return raw != null ? DateTime.tryParse(raw) : null;
  }

  @override
  Future<void> saveLastMasterRefreshAt(DateTime timestamp) async {
    final prefs = await _ensurePrefs;
    await prefs.setString(_kLastMasterRefresh, timestamp.toIso8601String());
  }

  @override
  Future<StoredSession> loadSession() async {
    final prefs = await _ensurePrefs;
    final token = prefs.getString(_kAuthToken);
    final expRaw = prefs.getString(_kTokenExpiry);
    final userRaw = prefs.getString(_kUserJson);
    final kiosRaw = prefs.getString(_kActiveKiosJson);

    EmployeeUser? user;
    if (userRaw != null && userRaw.isNotEmpty) {
      try {
        user = EmployeeUser.fromJson(
          Map<String, dynamic>.from(jsonDecode(userRaw) as Map),
        );
      } catch (_) {}
    }

    KiosLocation? activeKios;
    if (kiosRaw != null && kiosRaw.isNotEmpty) {
      try {
        activeKios = KiosLocation.fromJson(
          Map<String, dynamic>.from(jsonDecode(kiosRaw) as Map),
        );
      } catch (_) {}
    }

    return StoredSession(
      token: token,
      expiresAt: expRaw != null ? DateTime.tryParse(expRaw) : null,
      user: user,
      activeKios: activeKios,
    );
  }

  @override
  Future<void> saveSession({
    required String token,
    DateTime? expiresAt,
    required EmployeeUser user,
    KiosLocation? activeKios,
  }) async {
    final prefs = await _ensurePrefs;
    await prefs.setString(_kAuthToken, token);
    if (expiresAt != null) {
      await prefs.setString(_kTokenExpiry, expiresAt.toIso8601String());
    } else {
      await prefs.remove(_kTokenExpiry);
    }
    await prefs.setString(_kUserJson, jsonEncode(user.toJson()));
    if (activeKios != null) {
      await prefs.setString(_kActiveKiosJson, jsonEncode(activeKios.toJson()));
    }
  }

  @override
  Future<void> saveActiveKios(KiosLocation? kios) async {
    final prefs = await _ensurePrefs;
    if (kios == null) {
      await prefs.remove(_kActiveKiosJson);
    } else {
      await prefs.setString(_kActiveKiosJson, jsonEncode(kios.toJson()));
    }
  }

  @override
  Future<void> clearSession() async {
    final prefs = await _ensurePrefs;
    await prefs.remove(_kAuthToken);
    await prefs.remove(_kTokenExpiry);
    await prefs.remove(_kUserJson);
    await prefs.remove(_kActiveKiosJson);
    await prefs.remove(_kActiveShiftJson);
  }

  @override
  Future<List<KiosLocation>> loadKiosList() async {
    final raw = await _readJsonList('kios_list.json');
    return raw.map(KiosLocation.fromJson).toList();
  }

  @override
  Future<void> saveKiosList(List<KiosLocation> items) => _writeJsonList(
        'kios_list.json',
        items.map((e) => e.toJson()).toList(),
      );

  @override
  Future<List<PaymentMethodOption>> loadPaymentMethods() async {
    final raw = await _readJsonList('payment_methods.json');
    return raw.map(PaymentMethodOption.fromJson).toList();
  }

  @override
  Future<void> savePaymentMethods(List<PaymentMethodOption> items) =>
      _writeJsonList(
        'payment_methods.json',
        items.map((e) => e.toJson()).toList(),
      );

  @override
  Future<List<Customer>> loadCustomers() async {
    final raw = await _readJsonList('customers.json');
    return raw.map(Customer.fromJson).toList();
  }

  @override
  Future<void> saveCustomers(List<Customer> items) => _writeJsonList(
        'customers.json',
        items.map((e) => e.toJson()).toList(),
      );

  String _safeKiosKey(String kiosId) =>
      kiosId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

  @override
  Future<List<Product>> loadProductsForKios(String kiosId) async {
    final raw = await _readJsonList('products_${_safeKiosKey(kiosId)}.json');
    return raw.map(Product.fromJson).toList();
  }

  @override
  Future<void> saveProductsForKios(String kiosId, List<Product> items) =>
      _writeJsonList(
        'products_${_safeKiosKey(kiosId)}.json',
        items.map((e) => e.toJson()).toList(),
      );

  @override
  Future<List<TransactionRecord>> loadPendingTransactions() async {
    final raw = await _readJsonList('pending_transactions.json');
    return raw.map(TransactionRecord.fromJson).toList();
  }

  @override
  Future<void> savePendingTransactions(List<TransactionRecord> items) =>
      _writeJsonList(
        'pending_transactions.json',
        items.map((e) => e.toJson()).toList(),
      );

  @override
  Future<List<PendingCustomerMutation>> loadPendingCustomers() async {
    final raw = await _readJsonList('pending_customers.json');
    return raw.map(PendingCustomerMutation.fromJson).toList();
  }

  @override
  Future<void> savePendingCustomers(List<PendingCustomerMutation> items) =>
      _writeJsonList(
        'pending_customers.json',
        items.map((e) => e.toJson()).toList(),
      );

  @override
  Future<List<TransactionRecord>> loadCachedTransactions() async {
    final raw = await _readJsonList('transactions_cache.json');
    return raw.map(TransactionRecord.fromJson).toList();
  }

  @override
  Future<void> saveCachedTransactions(List<TransactionRecord> items) =>
      _writeJsonList(
        'transactions_cache.json',
        items.take(300).map((e) => e.toJson()).toList(),
      );

  @override
  Future<List<HeldOrder>> loadHeldOrders() async {
    final raw = await _readJsonList('held_orders.json');
    return raw.map(HeldOrder.fromJson).toList();
  }

  @override
  Future<void> saveHeldOrders(List<HeldOrder> items) => _writeJsonList(
        'held_orders.json',
        items.map((e) => e.toJson()).toList(),
      );

  @override
  Future<ShiftRecord?> loadActiveShift() async {
    final prefs = await _ensurePrefs;
    final raw = prefs.getString(_kActiveShiftJson);
    if (raw == null || raw.isEmpty) return null;
    try {
      return ShiftRecord.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveActiveShift(ShiftRecord? shift) async {
    final prefs = await _ensurePrefs;
    if (shift == null) {
      await prefs.remove(_kActiveShiftJson);
    } else {
      await prefs.setString(_kActiveShiftJson, jsonEncode(shift.toJson()));
    }
  }

  @override
  Future<List<WarehouseLocation>> loadWarehouseList() async {
    final raw = await _readJsonList('gudang_list.json');
    return raw.map(WarehouseLocation.fromJson).toList();
  }

  @override
  Future<void> saveWarehouseList(List<WarehouseLocation> items) =>
      _writeJsonList(
        'gudang_list.json',
        items.map((e) => e.toJson()).toList(),
      );

  @override
  Future<List<ExpenseCategory>> loadExpenseCategories() async {
    final raw = await _readJsonList('expense_categories.json');
    return raw.map(ExpenseCategory.fromJson).toList();
  }

  @override
  Future<void> saveExpenseCategories(List<ExpenseCategory> items) =>
      _writeJsonList(
        'expense_categories.json',
        items.map((e) => e.toJson()).toList(),
      );

  @override
  Future<List<WarehouseRequest>> loadWarehouseRequests() async {
    final raw = await _readJsonList('warehouse_requests.json');
    return raw.map(WarehouseRequest.fromJson).toList();
  }

  @override
  Future<void> saveWarehouseRequests(List<WarehouseRequest> items) =>
      _writeJsonList(
        'warehouse_requests.json',
        items.map((e) => e.toJson()).toList(),
      );

  @override
  Future<List<WarehouseRequest>> loadPendingRequests() async {
    final raw = await _readJsonList('pending_requests.json');
    return raw.map(WarehouseRequest.fromJson).toList();
  }

  @override
  Future<void> savePendingRequests(List<WarehouseRequest> items) =>
      _writeJsonList(
        'pending_requests.json',
        items.map((e) => e.toJson()).toList(),
      );

  @override
  Future<List<RecentLoginAccount>> loadRecentLogins() async {
    final raw = await _readJsonList('recent_logins.json');
    return raw.map(RecentLoginAccount.fromJson).toList();
  }

  @override
  Future<void> saveRecentLogins(List<RecentLoginAccount> items) =>
      _writeJsonList(
        'recent_logins.json',
        items.take(5).map((e) => e.toJson()).toList(),
      );

  @override
  Future<PrinterSettings> loadPrinterSettings() async {
    final prefs = await _ensurePrefs;
    final raw = prefs.getString(_kPrinterSettingsJson);
    if (raw == null || raw.isEmpty) return const PrinterSettings();
    try {
      return PrinterSettings.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return const PrinterSettings();
    }
  }

  @override
  Future<void> savePrinterSettings(PrinterSettings settings) async {
    final prefs = await _ensurePrefs;
    await prefs.setString(_kPrinterSettingsJson, jsonEncode(settings.toJson()));
  }

  @override
  Future<Map<PosShortcutAction, ShortcutCombo>> loadCustomShortcuts() async {
    final prefs = await _ensurePrefs;
    final raw = prefs.getString(_kCustomShortcutsJson);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      final actionsByName = {
        for (final action in PosShortcutAction.values) action.name: action,
      };
      final result = <PosShortcutAction, ShortcutCombo>{};
      for (final entry in decoded.entries) {
        final action = actionsByName[entry.key.toString()];
        if (action == null || entry.value is! Map) continue;
        final combo = ShortcutCombo.fromJson(
          Map<String, dynamic>.from(entry.value as Map),
        );
        if (combo != null) {
          result[action] = combo;
        }
      }
      return result;
    } catch (_) {
      return const {};
    }
  }

  @override
  Future<void> saveCustomShortcuts(
    Map<PosShortcutAction, ShortcutCombo> overrides,
  ) async {
    final prefs = await _ensurePrefs;
    if (overrides.isEmpty) {
      await prefs.remove(_kCustomShortcutsJson);
      return;
    }
    final payload = <String, dynamic>{
      for (final entry in overrides.entries)
        entry.key.name: entry.value.toJson(),
    };
    await prefs.setString(_kCustomShortcutsJson, jsonEncode(payload));
  }

  @override
  Future<DraftCartSnapshot?> loadDraftCart() async {
    final raw = await _readJsonMap('draft_cart.json');
    if (raw == null) return null;
    try {
      return DraftCartSnapshot.fromJson(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveDraftCart(DraftCartSnapshot? draft) async {
    if (draft == null || draft.isEmpty) {
      await _deleteJsonFile('draft_cart.json');
      return;
    }
    await _writeJsonMap('draft_cart.json', draft.toJson());
  }

  @override
  Future<Map<String, double>> loadWarehouseStock(String warehouseId) async {
    final raw =
        await _readJsonMap('warehouse_stock_${_safeKiosKey(warehouseId)}.json');
    if (raw == null) return const {};
    final result = <String, double>{};
    for (final entry in raw.entries) {
      final val = (entry.value as num?)?.toDouble();
      if (val != null) {
        result[entry.key] = val;
      }
    }
    return result;
  }

  @override
  Future<void> saveWarehouseStock(
    String warehouseId,
    Map<String, double> stockMap,
  ) =>
      _writeJsonMap(
        'warehouse_stock_${_safeKiosKey(warehouseId)}.json',
        stockMap,
      );

  @override
  Future<List<StockMutationLog>> loadStockLogs() async {
    final raw = await _readJsonList('stock_logs.json');
    return raw.map(StockMutationLog.fromJson).toList();
  }

  @override
  Future<void> saveStockLogs(List<StockMutationLog> items) => _writeJsonList(
        'stock_logs.json',
        items.take(200).map((e) => e.toJson()).toList(),
      );

  @override
  Future<List<ShiftRecord>> loadShiftHistory() async {
    final raw = await _readJsonList('shift_history.json');
    return raw.map(ShiftRecord.fromJson).toList();
  }

  @override
  Future<void> saveShiftHistory(List<ShiftRecord> items) => _writeJsonList(
        'shift_history.json',
        items.take(100).map((e) => e.toJson()).toList(),
      );

  @override
  Future<List<CashExpenseRecord>> loadCashExpenses() async {
    final raw = await _readJsonList('cash_expenses.json');
    return raw.map(CashExpenseRecord.fromJson).toList();
  }

  @override
  Future<void> saveCashExpenses(List<CashExpenseRecord> items) =>
      _writeJsonList(
        'cash_expenses.json',
        items.take(200).map((e) => e.toJson()).toList(),
      );

  @override
  Future<List<OpnameRecord>> loadOpnameHistory() async {
    final raw = await _readJsonList('opname_history.json');
    return raw.map(OpnameRecord.fromJson).toList();
  }

  @override
  Future<void> saveOpnameHistory(List<OpnameRecord> items) => _writeJsonList(
        'opname_history.json',
        items.take(100).map((e) => e.toJson()).toList(),
      );

  @override
  Future<CachedDailyReportSnapshot?> loadCachedDailyReport() async {
    final raw = await _readJsonMap('daily_report_cache.json');
    if (raw == null) return null;
    return CachedDailyReportSnapshot.fromJson(raw);
  }

  @override
  Future<void> saveCachedDailyReport(
    CachedDailyReportSnapshot? snapshot,
  ) async {
    if (snapshot == null) {
      await _deleteJsonFile('daily_report_cache.json');
      return;
    }
    await _writeJsonMap('daily_report_cache.json', snapshot.toJson());
  }
}

/// Fast in-memory implementation for unit tests & deterministic widget tests.
class MemoryLocalStorage implements LocalStorage {
  String _serverUrl = ApiConfig.defaultBaseUrl;
  int _refreshMinutes = ApiConfig.defaultMasterRefreshMinutes;
  DateTime? _lastMasterRefreshAt;
  StoredSession _session = const StoredSession();
  List<KiosLocation> _kiosList = [];
  List<PaymentMethodOption> _paymentMethods = [];
  List<Customer> _customers = [];
  final Map<String, List<Product>> _productsByKios = {};
  List<TransactionRecord> _pendingTransactions = [];
  List<PendingCustomerMutation> _pendingCustomers = [];
  List<TransactionRecord> _cachedTransactions = [];
  List<HeldOrder> _heldOrders = [];
  ShiftRecord? _activeShift;
  List<WarehouseLocation> _warehouses = [];
  List<ExpenseCategory> _expenseCategories = [];
  List<WarehouseRequest> _warehouseRequests = [];
  List<WarehouseRequest> _pendingRequests = [];
  List<RecentLoginAccount> _recentLogins = [];
  PrinterSettings _printerSettings = const PrinterSettings();
  Map<PosShortcutAction, ShortcutCombo> _customShortcuts = {};
  DraftCartSnapshot? _draftCart;
  final Map<String, Map<String, double>> _warehouseStockById = {};
  List<StockMutationLog> _stockLogs = [];
  List<ShiftRecord> _shiftHistory = [];
  List<CashExpenseRecord> _cashExpenses = [];
  List<OpnameRecord> _opnameHistory = [];
  CachedDailyReportSnapshot? _cachedDailyReport;

  @override
  String get storageDirectoryPath => '';

  @override
  Future<void> init() async {}

  @override
  Future<String> loadServerUrl() async => _serverUrl;
  @override
  Future<void> saveServerUrl(String url) async =>
      _serverUrl = ApiConfig.normalizeBaseUrl(url);

  @override
  Future<int> loadMasterRefreshMinutes() async => _refreshMinutes;
  @override
  Future<void> saveMasterRefreshMinutes(int minutes) async =>
      _refreshMinutes = minutes.clamp(1, 1440);

  @override
  Future<DateTime?> loadLastMasterRefreshAt() async => _lastMasterRefreshAt;
  @override
  Future<void> saveLastMasterRefreshAt(DateTime timestamp) async =>
      _lastMasterRefreshAt = timestamp;

  @override
  Future<StoredSession> loadSession() async => _session;
  @override
  Future<void> saveSession({
    required String token,
    DateTime? expiresAt,
    required EmployeeUser user,
    KiosLocation? activeKios,
  }) async {
    _session = StoredSession(
      token: token,
      expiresAt: expiresAt,
      user: user,
      activeKios: activeKios ?? _session.activeKios,
    );
  }

  @override
  Future<void> saveActiveKios(KiosLocation? kios) async {
    _session = StoredSession(
      token: _session.token,
      expiresAt: _session.expiresAt,
      user: _session.user,
      activeKios: kios,
    );
  }

  @override
  Future<void> clearSession() async => _session = const StoredSession();

  @override
  Future<List<KiosLocation>> loadKiosList() async => List.from(_kiosList);
  @override
  Future<void> saveKiosList(List<KiosLocation> items) async =>
      _kiosList = List.from(items);

  @override
  Future<List<PaymentMethodOption>> loadPaymentMethods() async =>
      List.from(_paymentMethods);
  @override
  Future<void> savePaymentMethods(List<PaymentMethodOption> items) async =>
      _paymentMethods = List.from(items);

  @override
  Future<List<Customer>> loadCustomers() async => List.from(_customers);
  @override
  Future<void> saveCustomers(List<Customer> items) async =>
      _customers = List.from(items);

  @override
  Future<List<Product>> loadProductsForKios(String kiosId) async =>
      List.from(_productsByKios[kiosId] ?? const []);
  @override
  Future<void> saveProductsForKios(String kiosId, List<Product> items) async =>
      _productsByKios[kiosId] = List.from(items);

  @override
  Future<List<TransactionRecord>> loadPendingTransactions() async =>
      List.from(_pendingTransactions);
  @override
  Future<void> savePendingTransactions(List<TransactionRecord> items) async =>
      _pendingTransactions = List.from(items);

  @override
  Future<List<PendingCustomerMutation>> loadPendingCustomers() async =>
      List.from(_pendingCustomers);
  @override
  Future<void> savePendingCustomers(
    List<PendingCustomerMutation> items,
  ) async =>
      _pendingCustomers = List.from(items);

  @override
  Future<List<TransactionRecord>> loadCachedTransactions() async =>
      List.from(_cachedTransactions);
  @override
  Future<void> saveCachedTransactions(List<TransactionRecord> items) async =>
      _cachedTransactions = List.from(items);

  @override
  Future<List<HeldOrder>> loadHeldOrders() async => List.from(_heldOrders);
  @override
  Future<void> saveHeldOrders(List<HeldOrder> items) async =>
      _heldOrders = List.from(items);

  @override
  Future<ShiftRecord?> loadActiveShift() async => _activeShift;
  @override
  Future<void> saveActiveShift(ShiftRecord? shift) async =>
      _activeShift = shift;

  @override
  Future<List<WarehouseLocation>> loadWarehouseList() async =>
      List.from(_warehouses);
  @override
  Future<void> saveWarehouseList(List<WarehouseLocation> items) async =>
      _warehouses = List.from(items);

  @override
  Future<List<ExpenseCategory>> loadExpenseCategories() async =>
      List.from(_expenseCategories);
  @override
  Future<void> saveExpenseCategories(List<ExpenseCategory> items) async =>
      _expenseCategories = List.from(items);

  @override
  Future<List<WarehouseRequest>> loadWarehouseRequests() async =>
      List.from(_warehouseRequests);
  @override
  Future<void> saveWarehouseRequests(List<WarehouseRequest> items) async =>
      _warehouseRequests = List.from(items);

  @override
  Future<List<WarehouseRequest>> loadPendingRequests() async =>
      List.from(_pendingRequests);
  @override
  Future<void> savePendingRequests(List<WarehouseRequest> items) async =>
      _pendingRequests = List.from(items);

  @override
  Future<List<RecentLoginAccount>> loadRecentLogins() async =>
      List.from(_recentLogins);
  @override
  Future<void> saveRecentLogins(List<RecentLoginAccount> items) async =>
      _recentLogins = List.from(items.take(5));

  @override
  Future<PrinterSettings> loadPrinterSettings() async => _printerSettings;
  @override
  Future<void> savePrinterSettings(PrinterSettings settings) async =>
      _printerSettings = settings;

  @override
  Future<Map<PosShortcutAction, ShortcutCombo>> loadCustomShortcuts() async =>
      Map<PosShortcutAction, ShortcutCombo>.from(_customShortcuts);
  @override
  Future<void> saveCustomShortcuts(
    Map<PosShortcutAction, ShortcutCombo> overrides,
  ) async =>
      _customShortcuts = Map<PosShortcutAction, ShortcutCombo>.from(overrides);

  @override
  Future<DraftCartSnapshot?> loadDraftCart() async => _draftCart;

  @override
  Future<void> saveDraftCart(DraftCartSnapshot? draft) async =>
      _draftCart = (draft == null || draft.isEmpty) ? null : draft;

  @override
  Future<Map<String, double>> loadWarehouseStock(String warehouseId) async =>
      Map<String, double>.from(_warehouseStockById[warehouseId] ?? const {});

  @override
  Future<void> saveWarehouseStock(
    String warehouseId,
    Map<String, double> stockMap,
  ) async =>
      _warehouseStockById[warehouseId] = Map<String, double>.from(stockMap);

  @override
  Future<List<StockMutationLog>> loadStockLogs() async => List.from(_stockLogs);

  @override
  Future<void> saveStockLogs(List<StockMutationLog> items) async =>
      _stockLogs = List.from(items.take(200));

  @override
  Future<List<ShiftRecord>> loadShiftHistory() async =>
      List.from(_shiftHistory);

  @override
  Future<void> saveShiftHistory(List<ShiftRecord> items) async =>
      _shiftHistory = List.from(items.take(100));

  @override
  Future<List<CashExpenseRecord>> loadCashExpenses() async =>
      List.from(_cashExpenses);

  @override
  Future<void> saveCashExpenses(List<CashExpenseRecord> items) async =>
      _cashExpenses = List.from(items.take(200));

  @override
  Future<List<OpnameRecord>> loadOpnameHistory() async =>
      List.from(_opnameHistory);

  @override
  Future<void> saveOpnameHistory(List<OpnameRecord> items) async =>
      _opnameHistory = List.from(items.take(100));

  @override
  Future<CachedDailyReportSnapshot?> loadCachedDailyReport() async =>
      _cachedDailyReport;

  @override
  Future<void> saveCachedDailyReport(
    CachedDailyReportSnapshot? snapshot,
  ) async =>
      _cachedDailyReport = snapshot;
}
