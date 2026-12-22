import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/api_dtos.dart';
import '../models/pos_models.dart';
import '../services/api_client.dart';
import '../services/api_exception.dart';
import 'pos_repository.dart';

class ApiPosRepository implements PosRepository {
  final ApiClient client;

  ApiPosRepository({ApiClient? client}) : client = client ?? ApiClient();

  @override
  bool get isDemoMode => false;

  @override
  String get baseUrl => client.baseUrl;

  @override
  void setBaseUrl(String url) => client.setBaseUrl(url);

  @override
  void setAuthToken(String? token) => client.setToken(token);

  @override
  void setOnUnauthorized(VoidCallback? callback) {
    client.onUnauthorized = callback;
  }

  @override
  Future<int> pingServer({String? customBaseUrl}) =>
      client.pingServer(customBaseUrl: customBaseUrl);

  @override
  Future<AuthSessionResult> login({
    required String email,
    required String password,
  }) async {
    final res = await client.login(email: email, password: password);
    client.setToken(res.token);
    return AuthSessionResult(
      token: res.token,
      expiresAt: res.berlakuSampai,
      user: res.user.toEmployeeUser(),
    );
  }

  @override
  Future<EmployeeUser> fetchMe() async {
    final dto = await client.me();
    return dto.toEmployeeUser();
  }

  @override
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) =>
      client.changePassword(
        oldPassword: oldPassword,
        newPassword: newPassword,
        confirmPassword: confirmPassword,
      );

  @override
  Future<void> logout() async {
    try {
      await client.logout();
    } finally {
      client.setToken(null);
    }
  }

  @override
  Future<MasterDataSnapshot> fetchMasterData({String? activeKiosId}) async {
    final kiosFuture = client.fetchAllKios();
    final methodsFuture = client.fetchAllMetodePembayaran();
    final customersFuture = client.fetchAllCustomers();

    final kiosDtos = await kiosFuture;
    final methodDtos = await methodsFuture;
    final customerDtos = await customersFuture;

    final kiosList = kiosDtos.map((e) => e.toKiosLocation()).toList();
    final paymentMethods =
        methodDtos.map((e) => e.toPaymentMethodOption()).toList();
    final customers = customerDtos.map((e) => e.toCustomer()).toList();

    List<Product> products = const [];
    final effectiveKiosId =
        activeKiosId ?? (kiosList.isNotEmpty ? kiosList.first.id : null);
    if (effectiveKiosId != null) {
      products = await fetchProductsForKios(effectiveKiosId);
    }

    return MasterDataSnapshot(
      kiosList: kiosList,
      paymentMethods: paymentMethods,
      customers: customers,
      products: products,
      fetchedAt: DateTime.now(),
    );
  }

  @override
  Future<List<Product>> fetchProductsForKios(String kiosId) async {
    final id = int.tryParse(kiosId);
    if (id == null) return const [];
    final dtos = await client.fetchAllBarang(lokasiId: id);
    return dtos.map((e) => e.toProduct()).toList();
  }

  @override
  Future<Product?> fetchProductByBarcode(
    String barcode, {
    required String kiosId,
  }) async {
    final id = int.tryParse(kiosId);
    if (id == null) return null;
    try {
      final dto = await client.fetchBarangByBarcode(barcode, lokasiId: id);
      return dto.toProduct();
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  @override
  Future<Customer> createCustomer({
    required String name,
    String phone = '',
    String address = '',
  }) async {
    final dto = await client.createCustomer(
      nama: name,
      noHp: phone,
      alamat: address,
    );
    return dto.toCustomer();
  }

  @override
  Future<Customer> updateCustomer({
    required String id,
    required String name,
    String phone = '',
    String address = '',
  }) async {
    final intId = int.tryParse(id);
    if (intId == null) {
      throw const ApiException(
        statusCode: 422,
        message: 'ID customer lokal belum tersinkron ke server.',
      );
    }
    final dto = await client.updateCustomer(
      id: intId,
      nama: name,
      noHp: phone,
      alamat: address,
    );
    return dto.toCustomer();
  }

  @override
  Future<TransactionRecord> submitSale(
    TransactionRecord draft, {
    required List<PaymentMethodOption> knownMethods,
  }) async {
    final dto = await client.createPenjualan(draft.toPenjualanApiPayload());
    return dto.toTransactionRecord(
      localId: draft.localId,
      knownMethods: knownMethods,
    );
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
    final res = await client.fetchPenjualanList(
      dari: dari,
      sampai: sampai,
      tipe: 'ritel',
      q: query,
      page: page,
      perPage: perPage,
    );
    return res.data
        .map((dto) => dto.toTransactionRecord(knownMethods: knownMethods))
        .toList();
  }

  @override
  Future<TransactionRecord> fetchSaleDetail(
    int serverId, {
    required List<PaymentMethodOption> knownMethods,
  }) async {
    final dto = await client.fetchPenjualanDetail(serverId);
    return dto.toTransactionRecord(knownMethods: knownMethods);
  }

  @override
  Future<LaporanKasirHarianDto?> fetchDailyReport({
    required String tanggal,
    int? idUser,
  }) =>
      client.fetchLaporanKasirHarian(tanggal: tanggal, idUser: idUser);

  Map<String, dynamic> _productToBarangPayload(Product p) {
    final isWeighted = p.isWeighted;
    final factor = isWeighted ? 1000 : p.jumlahPerSatuanBesar.clamp(1, 10000);
    final retailPerSmall = isWeighted ? (p.price / factor).round().clamp(1, 1000000000) : p.price;
    final grosir = p.hargaGrosir ?? (retailPerSmall * factor);
    final beli = p.hargaBeli ?? (grosir * 0.9).round();

    return {
      'barcode': p.barcode,
      'nama': p.name,
      'satuan_besar': isWeighted ? 'kg' : p.satuanBesar,
      'satuan_kecil': isWeighted ? 'gram' : (p.unit.isEmpty ? 'pcs' : p.unit),
      'jumlah_per_satuan_besar': factor,
      'kadaluarsa': p.kadaluarsa,
      'harga_beli': beli,
      'harga_grosir': grosir,
      'harga_ritel': retailPerSmall,
      'stok_minimum': (p.minStock * (isWeighted ? factor : 1)).round().clamp(0, 1000000),
      'aktif': p.isActive,
    };
  }

  @override
  Future<Product> createProduct(
    Product product, {
    String? localImagePath,
  }) async {
    var dto = await client.createBarang(_productToBarangPayload(product));
    if (localImagePath != null &&
        localImagePath.isNotEmpty &&
        !kIsWeb &&
        await File(localImagePath).exists()) {
      dto = await client.uploadBarangGambar(dto.id, localImagePath);
    }
    return dto.toProduct();
  }

  @override
  Future<Product> updateProduct(
    Product product, {
    String? localImagePath,
  }) async {
    final intId = int.tryParse(product.id);
    if (intId == null) {
      throw const ApiException(
        statusCode: 422,
        message: 'ID barang tidak valid.',
      );
    }
    var dto = await client.updateBarang(intId, _productToBarangPayload(product));
    if (localImagePath != null &&
        localImagePath.isNotEmpty &&
        !kIsWeb &&
        await File(localImagePath).exists()) {
      dto = await client.uploadBarangGambar(dto.id, localImagePath);
    }
    return dto.toProduct();
  }

  @override
  Future<void> deleteProduct(String productId) async {
    final intId = int.tryParse(productId);
    if (intId == null) return;
    await client.deleteBarang(intId);
  }
}
