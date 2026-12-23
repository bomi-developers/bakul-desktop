import 'package:flutter/foundation.dart';
import '../models/api_dtos.dart';
import '../models/pos_models.dart';

class AuthSessionResult {
  final String token;
  final DateTime? expiresAt;
  final EmployeeUser user;

  const AuthSessionResult({
    required this.token,
    this.expiresAt,
    required this.user,
  });
}

class MasterDataSnapshot {
  final List<KiosLocation> kiosList;
  final List<WarehouseLocation> warehouseList;
  final List<PaymentMethodOption> paymentMethods;
  final List<Customer> customers;
  final List<Product> products;
  final List<ExpenseCategory> expenseCategories;
  final DateTime fetchedAt;

  const MasterDataSnapshot({
    required this.kiosList,
    this.warehouseList = const [],
    required this.paymentMethods,
    required this.customers,
    required this.products,
    this.expenseCategories = const [],
    required this.fetchedAt,
  });
}

/// Abstraction over backend HTTP API vs in-memory demo/mock data.
abstract class PosRepository {
  bool get isDemoMode;
  String get baseUrl;
  void setBaseUrl(String url);
  void setAuthToken(String? token);
  void setOnUnauthorized(VoidCallback? callback);

  /// Returns ping latency in ms, or throws [ApiException] if unreachable.
  Future<int> pingServer({String? customBaseUrl});

  // Auth
  Future<AuthSessionResult> login({
    required String email,
    required String password,
  });
  Future<EmployeeUser> fetchMe();
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  });
  Future<void> logout();

  /// Verifies Super Admin credentials without changing current active session.
  Future<EmployeeUser> verifySuperAdmin({
    required String email,
    required String password,
    String? customBaseUrl,
  });

  // Master Data
  Future<MasterDataSnapshot> fetchMasterData({String? activeKiosId});
  Future<List<Product>> fetchProductsForKios(String kiosId);
  Future<Product?> fetchProductByBarcode(
    String barcode, {
    required String kiosId,
  });

  // Customer
  Future<Customer> createCustomer({
    required String name,
    String phone = '',
    String address = '',
  });
  Future<Customer> updateCustomer({
    required String id,
    required String name,
    String phone = '',
    String address = '',
  });
  Future<void> deleteCustomer(String id);

  // Sales & Reports
  Future<TransactionRecord> submitSale(
    TransactionRecord draft, {
    required List<PaymentMethodOption> knownMethods,
  });
  Future<TransactionRecord> cancelSale(
    int serverId, {
    required String reason,
    int? refundMethodId,
    required List<PaymentMethodOption> knownMethods,
  });
  Future<TransactionRecord> returnSale(
    int serverId, {
    required String reason,
    int? refundMethodId,
    required List<Map<String, dynamic>> items,
    required List<PaymentMethodOption> knownMethods,
  });

  // Shift Kasir
  Future<ShiftRecord?> fetchActiveShift();
  Future<ShiftRecord> openShift({int? lokasiId, required int openingCash});
  Future<ShiftRecord> closeShift(
    int shiftId, {
    required int actualCash,
    String? note,
  });
  Future<List<ShiftRecord>> fetchShiftHistory({int? lokasiId});
  Future<ShiftRecord> fetchShiftDetail(int shiftId);

  // Permintaan Barang Kios
  Future<List<WarehouseRequest>> fetchWarehouseRequests({
    int? lokasiId,
    String? status,
    String? updatedSince,
  });
  Future<WarehouseRequest> createWarehouseRequest(WarehouseRequest draft);
  Future<WarehouseRequest> cancelWarehouseRequest(
    int serverId, {
    String? reason,
  });

  // Pantau Stok Gudang Pusat
  Future<List<WarehouseLocation>> fetchWarehouses();
  Future<Map<String, double>> fetchWarehouseStockMap(String warehouseId);

  // Stok Opname Kios
  Future<List<OpnameBatchItem>> fetchOpnameBatches(int lokasiId);
  Future<List<OpnameRecord>> fetchOpnameHistory({int? lokasiId});
  Future<OpnameRecord> submitOpname({
    required int lokasiId,
    String? note,
    required List<Map<String, dynamic>> items,
  });

  // Biaya / Pengeluaran Laci Kasir
  Future<List<ExpenseCategory>> fetchExpenseCategories();
  Future<List<CashExpenseRecord>> fetchCashExpenses({int? lokasiId});
  Future<CashExpenseRecord> createCashExpense({
    required String date,
    required int categoryId,
    int? lokasiId,
    required int amount,
    String? description,
    required int paymentMethodId,
  });
  Future<CashExpenseRecord> cancelCashExpense(
    int id, {
    required String reason,
  });
  Future<List<TransactionRecord>> fetchSalesHistory({
    String? dari,
    String? sampai,
    String? query,
    int page = 1,
    int perPage = 50,
    required List<PaymentMethodOption> knownMethods,
  });
  Future<TransactionRecord> fetchSaleDetail(
    int serverId, {
    required List<PaymentMethodOption> knownMethods,
  });
  Future<LaporanKasirHarianDto?> fetchDailyReport({
    required String tanggal,
    int? idUser,
  });

  // Admin Product CRUD
  Future<Product> createProduct(Product product, {String? localImagePath});
  Future<Product> updateProduct(Product product, {String? localImagePath});
  Future<void> deleteProduct(String productId);
}
