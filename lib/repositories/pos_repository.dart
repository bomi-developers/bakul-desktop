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
  final List<PaymentMethodOption> paymentMethods;
  final List<Customer> customers;
  final List<Product> products;
  final DateTime fetchedAt;

  const MasterDataSnapshot({
    required this.kiosList,
    required this.paymentMethods,
    required this.customers,
    required this.products,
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

  // Sales & Reports
  Future<TransactionRecord> submitSale(
    TransactionRecord draft, {
    required List<PaymentMethodOption> knownMethods,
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
