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
  Future<EmployeeUser> verifySuperAdmin({
    required String email,
    required String password,
    String? customBaseUrl,
  }) async {
    final dto = await client.verifySuperAdmin(
      email: email,
      password: password,
      customBaseUrl: customBaseUrl,
    );
    return dto.toEmployeeUser();
  }

  @override
  Future<MasterDataSnapshot> fetchMasterData({String? activeKiosId}) async {
    final kiosFuture = client.fetchAllKios();
    final methodsFuture = client.fetchAllMetodePembayaran();
    final customersFuture = client.fetchAllCustomers();
    final gudangFuture = client
        .fetchAllGudang()
        .catchError((_) => const <LokasiDto>[]);
    final expenseCatFuture = client
        .fetchAllKategoriBiaya()
        .catchError((_) => const <KategoriBiayaDto>[]);

    final kiosDtos = await kiosFuture;
    final methodDtos = await methodsFuture;
    final customerDtos = await customersFuture;
    final gudangDtos = await gudangFuture;
    final expenseCatDtos = await expenseCatFuture;

    final kiosList = kiosDtos.map((e) => e.toKiosLocation()).toList();
    final warehouseList =
        gudangDtos.map((e) => e.toWarehouseLocation()).toList();
    final paymentMethods =
        methodDtos.map((e) => e.toPaymentMethodOption()).toList()
          ..sort((a, b) {
            if (a.isCash == b.isCash) return 0;
            return a.isCash ? -1 : 1;
          });
    final customers = customerDtos.map((e) => e.toCustomer()).toList();
    final expenseCategories =
        expenseCatDtos.map((e) => e.toDomain()).where((c) => c.active).toList();

    List<Product> products = const [];
    final effectiveKiosId =
        activeKiosId ?? (kiosList.isNotEmpty ? kiosList.first.id : null);
    if (effectiveKiosId != null) {
      products = await fetchProductsForKios(effectiveKiosId);
    }

    return MasterDataSnapshot(
      kiosList: kiosList,
      warehouseList: warehouseList,
      paymentMethods: paymentMethods,
      customers: customers,
      products: products,
      expenseCategories: expenseCategories,
      fetchedAt: DateTime.now(),
    );
  }

  @override
  Future<List<Product>> fetchProductsForKios(String kiosId) async {
    final id = int.tryParse(kiosId);
    if (id == null) return const [];
    final dtos = await client.fetchAllBarang(lokasiId: id);
    return dtos.map((e) => e.toProduct(apiBaseUrl: client.baseUrl)).toList();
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
      return dto.toProduct(apiBaseUrl: client.baseUrl);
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
  Future<void> deleteCustomer(String id) async {
    final intId = int.tryParse(id);
    if (intId == null) return;
    await client.deleteCustomer(intId);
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
  Future<TransactionRecord> cancelSale(
    int serverId, {
    required String reason,
    int? refundMethodId,
    required List<PaymentMethodOption> knownMethods,
  }) async {
    final dto = await client.cancelPenjualan(
      serverId,
      alasan: reason,
      idMetodePembayaran: refundMethodId,
    );
    return dto.toTransactionRecord(knownMethods: knownMethods);
  }

  @override
  Future<TransactionRecord> returnSale(
    int serverId, {
    required String reason,
    int? refundMethodId,
    required List<Map<String, dynamic>> items,
    required List<PaymentMethodOption> knownMethods,
  }) async {
    final dto = await client.returnPenjualan(
      serverId,
      alasan: reason,
      idMetodePembayaran: refundMethodId,
      items: items,
    );
    return dto.toTransactionRecord(knownMethods: knownMethods);
  }

  @override
  Future<ShiftRecord?> fetchActiveShift() async {
    final dto = await client.fetchActiveShift();
    return dto?.toShiftRecord();
  }

  @override
  Future<ShiftRecord> openShift({
    int? lokasiId,
    required int openingCash,
  }) async {
    final dto = await client.openShift(
      idLokasi: lokasiId,
      modalAwal: openingCash,
    );
    return dto.toShiftRecord();
  }

  @override
  Future<ShiftRecord> closeShift(
    int shiftId, {
    required int actualCash,
    String? note,
  }) async {
    final dto = await client.closeShift(
      shiftId,
      uangFisik: actualCash,
      catatan: note,
    );
    return dto.toShiftRecord();
  }

  @override
  Future<List<ShiftRecord>> fetchShiftHistory({int? lokasiId}) async {
    final list = await client.fetchShiftList(idLokasi: lokasiId);
    return list.map((e) => e.toShiftRecord()).toList();
  }

  @override
  Future<ShiftRecord> fetchShiftDetail(int shiftId) async {
    final dto = await client.fetchShiftDetail(shiftId);
    return dto.toShiftRecord();
  }

  @override
  Future<List<WarehouseRequest>> fetchWarehouseRequests({
    int? lokasiId,
    String? status,
    String? updatedSince,
  }) async {
    final list = await client.fetchPermintaanList(
      idLokasi: lokasiId,
      status: status,
      diubahSejak: updatedSince,
    );
    return list.map((e) => e.toWarehouseRequest()).toList();
  }

  @override
  Future<WarehouseRequest> createWarehouseRequest(WarehouseRequest draft) async {
    final dto = await client.createPermintaan(draft.toPermintaanApiPayload());
    return dto.toWarehouseRequest();
  }

  @override
  Future<WarehouseRequest> cancelWarehouseRequest(
    int serverId, {
    String? reason,
  }) async {
    final dto = await client.cancelPermintaan(serverId, alasan: reason);
    return dto.toWarehouseRequest();
  }

  @override
  Future<List<WarehouseLocation>> fetchWarehouses() async {
    final dtos = await client.fetchAllGudang();
    return dtos.map((e) => e.toWarehouseLocation()).toList();
  }

  @override
  Future<Map<String, double>> fetchWarehouseStockMap(String warehouseId) async {
    final id = int.tryParse(warehouseId);
    if (id == null) return const {};
    final dtos = await client.fetchAllBarang(lokasiId: id);
    final map = <String, double>{};
    for (final b in dtos) {
      final p = b.toProduct();
      map[p.id] = p.stock;
    }
    return map;
  }

  @override
  Future<List<OpnameBatchItem>> fetchOpnameBatches(int lokasiId) async {
    final dtos = await client.fetchOpnameBatches(lokasiId);
    return dtos.map((e) => e.toDomain()).toList();
  }

  @override
  Future<List<OpnameRecord>> fetchOpnameHistory({int? lokasiId}) async {
    final dtos = await client.fetchOpnameList(idLokasi: lokasiId);
    return dtos.map((e) => e.toDomain()).toList();
  }

  @override
  Future<OpnameRecord> submitOpname({
    required int lokasiId,
    String? note,
    required List<Map<String, dynamic>> items,
  }) async {
    final dto = await client.createOpname(
      idLokasi: lokasiId,
      catatan: note,
      items: items,
    );
    return dto.toDomain();
  }

  @override
  Future<List<ExpenseCategory>> fetchExpenseCategories() async {
    final dtos = await client.fetchAllKategoriBiaya();
    return dtos.map((e) => e.toDomain()).where((c) => c.active).toList();
  }

  @override
  Future<List<CashExpenseRecord>> fetchCashExpenses({int? lokasiId}) async {
    final dtos = await client.fetchBiayaList(idLokasi: lokasiId);
    return dtos.map((e) => e.toDomain()).toList();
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
    final dto = await client.createBiaya(
      tanggal: date,
      idKategoriBiaya: categoryId,
      idLokasi: lokasiId,
      jumlah: amount,
      keterangan: description,
      idMetodePembayaran: paymentMethodId,
    );
    return dto.toDomain();
  }

  @override
  Future<CashExpenseRecord> cancelCashExpense(
    int id, {
    required String reason,
  }) async {
    final dto = await client.cancelBiaya(id, alasan: reason);
    return dto.toDomain();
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
    // For backend `timbang: true`, harga_ritel and harga_grosir are ALREADY per kg.
    final retailPrice = p.price;
    final grosir = p.hargaGrosir ?? (isWeighted ? p.price : retailPrice * factor);
    final beli = p.hargaBeli ?? (grosir * 0.9).round();

    return {
      'barcode': p.barcode,
      'nama': p.name,
      'timbang': isWeighted,
      if (!isWeighted) 'satuan_besar': p.satuanBesar,
      if (!isWeighted) 'satuan_kecil': p.unit.isEmpty ? 'pcs' : p.unit,
      if (!isWeighted) 'jumlah_per_satuan_besar': factor,
      'kadaluarsa': p.kadaluarsa,
      'harga_beli': beli,
      'harga_grosir': grosir,
      'harga_ritel': retailPrice,
      'stok_minimum':
          (p.minStock * (isWeighted ? 1000 : 1)).round().clamp(0, 1000000),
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
    return dto.toProduct(apiBaseUrl: client.baseUrl);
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
    return dto.toProduct(apiBaseUrl: client.baseUrl);
  }

  @override
  Future<void> deleteProduct(String productId) async {
    final intId = int.tryParse(productId);
    if (intId == null) return;
    await client.deleteBarang(intId);
  }
}
