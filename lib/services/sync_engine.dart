import 'dart:async';
import 'package:flutter/foundation.dart';
import '../config/api_config.dart';
import '../models/pos_models.dart';
import '../repositories/pos_repository.dart';
import 'api_exception.dart';
import 'local_storage.dart';

class SyncFlushResult {
  final int syncedTransactions;
  final int failedTransactions;
  final int remainingPending;
  final bool offlineDetected;
  final bool unauthorizedDetected;

  const SyncFlushResult({
    this.syncedTransactions = 0,
    this.failedTransactions = 0,
    this.remainingPending = 0,
    this.offlineDetected = false,
    this.unauthorizedDetected = false,
  });
}

/// Asynchronous Offline-First Sync Engine:
/// 1. Persists all sales & offline customers immediately to local storage.
/// 2. Flushes queued transactions in FIFO order whenever backend is reachable.
/// 3. Periodically refreshes master data (barang, stok kios, metode pembayaran,
///    customer, kios) on a configurable interval while preserving local pending stock deductions.
class SyncEngine {
  final PosRepository repository;
  final LocalStorage storage;
  final void Function(MasterDataSnapshot snapshot)? onMasterDataRefreshed;
  final void Function(TransactionRecord synced, String? localId)?
      onTransactionSynced;
  final void Function(TransactionRecord failed)? onTransactionFailed;
  final void Function(String localCustomerId, Customer syncedCustomer)?
      onCustomerSynced;
  final void Function(String localRef, WarehouseRequest syncedRequest)?
      onRequestSynced;
  final void Function(bool isOnline)? onConnectivityChanged;
  final VoidCallback? onUnauthorized;
  final VoidCallback? onQueueChanged;

  List<TransactionRecord> _pendingTransactions = [];
  List<PendingCustomerMutation> _pendingCustomers = [];
  List<WarehouseRequest> _pendingRequests = [];
  DateTime? _lastMasterRefreshAt;
  int _masterRefreshMinutes = ApiConfig.defaultMasterRefreshMinutes;
  bool _isFlushing = false;
  Future<SyncFlushResult>? _activeFlushFuture;
  bool _isRefreshingMaster = false;
  bool _isAuthenticated = false;
  String? _activeKiosId;
  List<PaymentMethodOption> _knownMethods = [];

  Timer? _masterRefreshTimer;
  Timer? _queueRetryTimer;
  bool _disposed = false;

  SyncEngine({
    required this.repository,
    required this.storage,
    this.onMasterDataRefreshed,
    this.onTransactionSynced,
    this.onTransactionFailed,
    this.onCustomerSynced,
    this.onRequestSynced,
    this.onConnectivityChanged,
    this.onUnauthorized,
    this.onQueueChanged,
  });

  List<TransactionRecord> get pendingTransactions =>
      List.unmodifiable(_pendingTransactions);
  List<PendingCustomerMutation> get pendingCustomers =>
      List.unmodifiable(_pendingCustomers);
  List<WarehouseRequest> get pendingRequests =>
      List.unmodifiable(_pendingRequests);
  DateTime? get lastMasterRefreshAt => _lastMasterRefreshAt;
  int get masterRefreshMinutes => _masterRefreshMinutes;
  bool get isFlushing => _isFlushing;
  bool get isRefreshingMaster => _isRefreshingMaster;

  int get pendingCount => _pendingTransactions
      .where((t) => t.syncStatus != TransactionSyncStatus.failed)
      .length;
  int get failedCount => _pendingTransactions
      .where((t) => t.syncStatus == TransactionSyncStatus.failed)
      .length;
  int get totalUnsyncedCount => _pendingTransactions.length;

  DateTime? get nextScheduledRefreshAt {
    if (!_isAuthenticated || _lastMasterRefreshAt == null) return null;
    return _lastMasterRefreshAt!.add(Duration(minutes: _masterRefreshMinutes));
  }

  Future<void> init() async {
    await storage.init();
    _masterRefreshMinutes = await storage.loadMasterRefreshMinutes();
    _lastMasterRefreshAt = await storage.loadLastMasterRefreshAt();
    _pendingTransactions = await storage.loadPendingTransactions();
    // Reset any stale 'syncing' statuses from a previous abrupt shutdown back to 'pending'
    var hadStaleSyncing = false;
    _pendingTransactions = _pendingTransactions.map((t) {
      if (t.syncStatus == TransactionSyncStatus.syncing) {
        hadStaleSyncing = true;
        return t.copyWith(syncStatus: TransactionSyncStatus.pending);
      }
      return t;
    }).toList();
    if (hadStaleSyncing) {
      await storage.savePendingTransactions(_pendingTransactions);
    }
    _pendingCustomers = await storage.loadPendingCustomers();
    _pendingRequests = await storage.loadPendingRequests();
  }

  void updateContext({
    required bool isAuthenticated,
    String? activeKiosId,
    List<PaymentMethodOption>? knownMethods,
  }) {
    _isAuthenticated = isAuthenticated;
    _activeKiosId = activeKiosId;
    if (knownMethods != null) {
      _knownMethods = List<PaymentMethodOption>.from(knownMethods);
    }
    if (_isAuthenticated) {
      _startTimers();
    } else {
      _stopTimers();
    }
  }

  Future<void> setMasterRefreshInterval(int minutes) async {
    _masterRefreshMinutes = minutes.clamp(1, 1440);
    await storage.saveMasterRefreshMinutes(_masterRefreshMinutes);
    if (_isAuthenticated) {
      _restartMasterTimer();
    }
    onQueueChanged?.call();
  }

  void _startTimers() {
    _restartMasterTimer();
    _queueRetryTimer ??= Timer.periodic(
      ApiConfig.syncRetryInterval,
      (_) => _onRetryTick(),
    );
  }

  void _restartMasterTimer() {
    _masterRefreshTimer?.cancel();
    if (_disposed || !_isAuthenticated) return;
    _masterRefreshTimer = Timer.periodic(
      Duration(minutes: _masterRefreshMinutes),
      (_) {
        if (_isAuthenticated && !_disposed) {
          refreshMasterData(silent: true);
        }
      },
    );
  }

  void _stopTimers() {
    _masterRefreshTimer?.cancel();
    _masterRefreshTimer = null;
    _queueRetryTimer?.cancel();
    _queueRetryTimer = null;
  }

  Future<void> _onRetryTick() async {
    if (_disposed || !_isAuthenticated) return;
    if (pendingCount > 0 ||
        _pendingCustomers.isNotEmpty ||
        _pendingRequests.isNotEmpty) {
      await flushQueue();
    }
  }

  /// Checks if cached master data is older than [_masterRefreshMinutes].
  bool isMasterDataStale() {
    if (_lastMasterRefreshAt == null) return true;
    final age = DateTime.now().difference(_lastMasterRefreshAt!);
    return age.inMinutes >= _masterRefreshMinutes;
  }

  /// Enqueues a transaction locally (durable write) and triggers background sync asynchronously.
  Future<TransactionRecord> enqueueTransaction(
    TransactionRecord localTx, {
    bool triggerImmediateFlush = true,
  }) async {
    final queued = localTx.copyWith(
      syncStatus: TransactionSyncStatus.pending,
      clearSyncError: true,
    );
    _pendingTransactions.add(queued);
    await storage.savePendingTransactions(_pendingTransactions);
    onQueueChanged?.call();

    if (triggerImmediateFlush && _isAuthenticated && !_disposed) {
      unawaited(flushQueue());
    }
    return queued;
  }

  /// Enqueues an offline-created customer so it gets synced before dependent transactions.
  Future<void> enqueueOfflineCustomer(PendingCustomerMutation mutation) async {
    _pendingCustomers.add(mutation);
    await storage.savePendingCustomers(_pendingCustomers);
    onQueueChanged?.call();
    if (_isAuthenticated && !_disposed) {
      unawaited(flushQueue());
    }
  }

  /// Enqueues an offline-created warehouse request (idempotent via `ref`).
  Future<void> enqueueOfflineRequest(WarehouseRequest request) async {
    _pendingRequests.add(request.copyWith(isPendingSync: true));
    await storage.savePendingRequests(_pendingRequests);
    onQueueChanged?.call();
    if (_isAuthenticated && !_disposed) {
      unawaited(flushQueue());
    }
  }

  /// Retries a single failed transaction (resets status to pending and flushes).
  Future<SyncFlushResult> retryFailedTransaction(String localId) async {
    final idx = _pendingTransactions.indexWhere(
      (t) => (t.localId ?? t.id) == localId,
    );
    if (idx != -1) {
      _pendingTransactions[idx] = _pendingTransactions[idx].copyWith(
        syncStatus: TransactionSyncStatus.pending,
        clearSyncError: true,
      );
      await storage.savePendingTransactions(_pendingTransactions);
      onQueueChanged?.call();
    }
    return flushQueue();
  }

  /// Retries all failed transactions.
  Future<SyncFlushResult> retryAllFailed() async {
    var changed = false;
    for (var i = 0; i < _pendingTransactions.length; i++) {
      if (_pendingTransactions[i].syncStatus == TransactionSyncStatus.failed) {
        _pendingTransactions[i] = _pendingTransactions[i].copyWith(
          syncStatus: TransactionSyncStatus.pending,
          clearSyncError: true,
        );
        changed = true;
      }
    }
    if (changed) {
      await storage.savePendingTransactions(_pendingTransactions);
      onQueueChanged?.call();
    }
    return flushQueue();
  }

  /// Discards a failed transaction from the queue (e.g. if user resolved it manually).
  Future<void> discardQueuedTransaction(String localId) async {
    _pendingTransactions.removeWhere((t) => (t.localId ?? t.id) == localId);
    await storage.savePendingTransactions(_pendingTransactions);
    onQueueChanged?.call();
  }

  /// Flushes offline customer queue and then pending transaction queue in FIFO order.
  /// If a flush is already in progress, waits for it to finish and performs a follow-up
  /// pass if new pending items were enqueued while the previous flush was running.
  Future<SyncFlushResult> flushQueue() async {
    if (_disposed || !_isAuthenticated) {
      return SyncFlushResult(remainingPending: pendingCount);
    }
    final inProgress = _activeFlushFuture;
    if (inProgress != null) {
      final prev = await inProgress;
      if (_disposed ||
          !_isAuthenticated ||
          prev.offlineDetected ||
          prev.unauthorizedDetected ||
          (pendingCount == 0 &&
              _pendingCustomers.isEmpty &&
              _pendingRequests.isEmpty)) {
        return prev;
      }
      if (_activeFlushFuture != null) {
        return _activeFlushFuture!;
      }
    }

    final future = _runFlushPass();
    _activeFlushFuture = future;
    try {
      return await future;
    } finally {
      if (identical(_activeFlushFuture, future)) {
        _activeFlushFuture = null;
      }
    }
  }

  Future<SyncFlushResult> _runFlushPass() async {
    if (_disposed || !_isAuthenticated || _isFlushing) {
      return SyncFlushResult(remainingPending: pendingCount);
    }

    _isFlushing = true;
    onQueueChanged?.call();

    int syncedTx = 0;
    int failedTx = 0;
    bool offline = false;
    bool unauthorized = false;

    try {
      // Phase 1: Sync offline-created customers first so dependent sales get real server IDs
      while (_pendingCustomers.isNotEmpty) {
        final custMut = _pendingCustomers.first;
        try {
          final created = await repository.createCustomer(
            name: custMut.name,
            phone: custMut.phone,
            address: custMut.address,
          );
          _pendingCustomers.removeAt(0);
          await storage.savePendingCustomers(_pendingCustomers);

          // Remap any queued transactions referencing this temporary local customer ID
          var remapped = false;
          for (var i = 0; i < _pendingTransactions.length; i++) {
            if (_pendingTransactions[i].customerId == custMut.localId) {
              _pendingTransactions[i] = _pendingTransactions[i].copyWith(
                customerId: created.id,
                customerName: created.name,
              );
              remapped = true;
            }
          }
          if (remapped) {
            await storage.savePendingTransactions(_pendingTransactions);
          }

          onCustomerSynced?.call(custMut.localId, created);
          onConnectivityChanged?.call(true);
        } on ApiException catch (e) {
          if (e.isUnauthorized) {
            unauthorized = true;
            onUnauthorized?.call();
            break;
          }
          if (e.isRetryable) {
            offline = true;
            onConnectivityChanged?.call(false);
            break;
          }
          // Non-retryable 422 on customer: drop mutation so sales can proceed as Pelanggan Umum
          _pendingCustomers.removeAt(0);
          await storage.savePendingCustomers(_pendingCustomers);
        }
      }

      if (offline || unauthorized) {
        return SyncFlushResult(
          syncedTransactions: syncedTx,
          failedTransactions: failedTx,
          remainingPending: pendingCount,
          offlineDetected: offline,
          unauthorizedDetected: unauthorized,
        );
      }

      // Phase 2: Sync pending transactions in strict FIFO order
      var cursor = 0;
      while (cursor < _pendingTransactions.length) {
        final current = _pendingTransactions[cursor];
        if (current.syncStatus == TransactionSyncStatus.failed) {
          cursor++;
          continue;
        }

        // Mark as syncing
        _pendingTransactions[cursor] = current.copyWith(
          syncStatus: TransactionSyncStatus.syncing,
        );
        onQueueChanged?.call();

        try {
          final confirmed = await repository.submitSale(
            current,
            knownMethods: _knownMethods,
          );
          // Remove from pending queue
          _pendingTransactions.removeAt(cursor);
          await storage.savePendingTransactions(_pendingTransactions);
          syncedTx++;
          onConnectivityChanged?.call(true);
          onTransactionSynced?.call(confirmed, current.localId ?? current.id);
          onQueueChanged?.call();
        } on ApiException catch (e) {
          if (e.isUnauthorized) {
            _pendingTransactions[cursor] = current.copyWith(
              syncStatus: TransactionSyncStatus.pending,
            );
            await storage.savePendingTransactions(_pendingTransactions);
            unauthorized = true;
            onUnauthorized?.call();
            break;
          }
          if (e.isRetryable) {
            _pendingTransactions[cursor] = current.copyWith(
              syncStatus: TransactionSyncStatus.pending,
              retryCount: current.retryCount + 1,
              syncError: e.detailedMessage,
            );
            await storage.savePendingTransactions(_pendingTransactions);
            offline = true;
            onConnectivityChanged?.call(false);
            break;
          }

          // Permanent rejection (422 stock insufficient / invalid item / 403) -> mark failed & continue
          final failedRecord = current.copyWith(
            syncStatus: TransactionSyncStatus.failed,
            retryCount: current.retryCount + 1,
            syncError: e.detailedMessage,
          );
          _pendingTransactions[cursor] = failedRecord;
          await storage.savePendingTransactions(_pendingTransactions);
          failedTx++;
          onConnectivityChanged?.call(true);
          onTransactionFailed?.call(failedRecord);
          onQueueChanged?.call();
          cursor++;
        }
      }

      // Phase 3: Sync offline-created warehouse requests (idempotent via `ref`)
      if (!offline && !unauthorized) {
        while (_pendingRequests.isNotEmpty) {
          final req = _pendingRequests.first;
          try {
            final created = await repository.createWarehouseRequest(req);
            _pendingRequests.removeAt(0);
            await storage.savePendingRequests(_pendingRequests);
            onConnectivityChanged?.call(true);
            onRequestSynced?.call(req.ref ?? req.id, created);
            onQueueChanged?.call();
          } on ApiException catch (e) {
            if (e.isUnauthorized) {
              unauthorized = true;
              onUnauthorized?.call();
              break;
            }
            if (e.isRetryable) {
              offline = true;
              onConnectivityChanged?.call(false);
              break;
            }
            // Permanent validation failure: drop from queue so it doesn't loop forever
            _pendingRequests.removeAt(0);
            await storage.savePendingRequests(_pendingRequests);
          }
        }
      }
    } finally {
      _isFlushing = false;
      onQueueChanged?.call();
    }

    // After successfully syncing transactions, refresh server-authoritative stock
    if (syncedTx > 0 && !offline && !unauthorized && !_disposed) {
      unawaited(refreshMasterData(silent: true));
    }

    return SyncFlushResult(
      syncedTransactions: syncedTx,
      failedTransactions: failedTx,
      remainingPending: pendingCount,
      offlineDetected: offline,
      unauthorizedDetected: unauthorized,
    );
  }

  /// Refreshes master data from backend API and persists it locally.
  Future<MasterDataSnapshot?> refreshMasterData({bool silent = false}) async {
    if (_disposed || !_isAuthenticated || _isRefreshingMaster) return null;
    _isRefreshingMaster = true;
    onQueueChanged?.call();

    try {
      final snapshot = await repository.fetchMasterData(
        activeKiosId: _activeKiosId,
      );
      _lastMasterRefreshAt = snapshot.fetchedAt;
      _knownMethods = List<PaymentMethodOption>.from(snapshot.paymentMethods);

      // Persist all refreshed master data locally
      await storage.saveKiosList(snapshot.kiosList);
      if (snapshot.warehouseList.isNotEmpty) {
        await storage.saveWarehouseList(snapshot.warehouseList);
      }
      await storage.savePaymentMethods(snapshot.paymentMethods);
      await storage.saveCustomers(snapshot.customers);
      if (snapshot.expenseCategories.isNotEmpty) {
        await storage.saveExpenseCategories(snapshot.expenseCategories);
      }
      if (_activeKiosId != null && snapshot.products.isNotEmpty) {
        await storage.saveProductsForKios(_activeKiosId!, snapshot.products);
      }
      await storage.saveLastMasterRefreshAt(snapshot.fetchedAt);

      onConnectivityChanged?.call(true);
      onMasterDataRefreshed?.call(snapshot);
      return snapshot;
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        onUnauthorized?.call();
      } else if (e.isRetryable) {
        onConnectivityChanged?.call(false);
      }
      return null;
    } finally {
      _isRefreshingMaster = false;
      onQueueChanged?.call();
    }
  }

  /// Deducts quantities of unsynced local pending transactions from server stock
  /// so cashier never oversells items already sold offline.
  List<Product> applyPendingStockDeductions(
    List<Product> serverProducts,
    String kiosId,
  ) {
    final deductions = <String, double>{};
    for (final tx in _pendingTransactions) {
      if (tx.kiosId != kiosId) continue;
      if (tx.syncStatus == TransactionSyncStatus.failed) continue;
      for (final item in tx.items) {
        deductions[item.productId] =
            (deductions[item.productId] ?? 0) + item.qty;
      }
    }
    if (deductions.isEmpty) return serverProducts;

    return serverProducts.map((p) {
      final minus = deductions[p.id];
      if (minus == null || minus <= 0) return p;
      final adjusted = double.parse(
        (p.stock - minus).clamp(0, 999999).toStringAsFixed(3),
      );
      return p.copyWith(stock: adjusted);
    }).toList();
  }

  void dispose() {
    _disposed = true;
    _stopTimers();
  }
}
