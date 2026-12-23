import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../config/api_config.dart';
import '../models/api_dtos.dart';
import 'api_exception.dart';

class ApiClient {
  final Dio _dio;
  String _baseUrl;
  String? _token;
  VoidCallback? onUnauthorized;

  ApiClient({
    String baseUrl = ApiConfig.defaultBaseUrl,
    Dio? dio,
    this.onUnauthorized,
  })  : _baseUrl = ApiConfig.normalizeBaseUrl(baseUrl),
        _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: ApiConfig.connectTimeout,
                receiveTimeout: ApiConfig.receiveTimeout,
                sendTimeout: ApiConfig.sendTimeout,
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            ) {
    _dio.options.baseUrl = _baseUrl;
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.baseUrl = _baseUrl;
          options.headers['Accept'] = 'application/json';
          if (options.data is! FormData) {
            options.headers['Content-Type'] = 'application/json';
          }
          final t = _token;
          if (t != null && t.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $t';
          } else {
            options.headers.remove('Authorization');
          }
          handler.next(options);
        },
        onError: (error, handler) {
          if (error.response?.statusCode == 401 &&
              !error.requestOptions.path.contains('/auth/login') &&
              error.requestOptions.extra['skipUnauthorizedCallback'] != true) {
            onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  String get baseUrl => _baseUrl;
  String? get token => _token;

  void setBaseUrl(String url) {
    _baseUrl = ApiConfig.normalizeBaseUrl(url);
    _dio.options.baseUrl = _baseUrl;
  }

  void setToken(String? token) {
    _token = (token == null || token.trim().isEmpty) ? null : token.trim();
  }

  /// Checks whether the backend server at [customBaseUrl] (or current [baseUrl]) is reachable.
  /// Returns latency in milliseconds if reachable, or throws [ApiException] with [isNetworkError] true.
  Future<int> pingServer({String? customBaseUrl}) async {
    final target = ApiConfig.normalizeBaseUrl(customBaseUrl ?? _baseUrl);
    final sw = Stopwatch()..start();
    try {
      await _dio.get<dynamic>(
        '$target/auth/me',
        options: Options(
          sendTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
          extra: const {'skipUnauthorizedCallback': true},
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      sw.stop();
      return sw.elapsedMilliseconds;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  // ==================== AUTH ====================

  Future<LoginResponseDto> login({
    required String email,
    required String password,
    String? perangkat,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: {
          'email': email.trim(),
          'password': password,
          'perangkat': perangkat ?? ApiConfig.deviceName,
        },
      );
      final data = Map<String, dynamic>.from(res.data!['data'] as Map);
      return LoginResponseDto.fromJson(data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<AkunDto> me() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/auth/me');
      final data = Map<String, dynamic>.from(res.data!['data'] as Map);
      return AkunDto.fromJson(data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    try {
      await _dio.put<Map<String, dynamic>>(
        '/auth/password',
        data: {
          'password_lama': oldPassword,
          'password_baru': newPassword,
          'password_baru_confirmation': confirmPassword,
        },
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/auth/logout',
        options: Options(extra: const {'skipUnauthorizedCallback': true}),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  /// Verifies Super Admin credentials against [customBaseUrl] (or current [baseUrl])
  /// without disturbing the active session token, and revokes the temporary token immediately.
  Future<AkunDto> verifySuperAdmin({
    required String email,
    required String password,
    String? customBaseUrl,
  }) async {
    final target = ApiConfig.normalizeBaseUrl(customBaseUrl ?? _baseUrl);
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '$target/auth/login',
        data: {
          'email': email.trim(),
          'password': password,
          'perangkat': '${ApiConfig.deviceName}-verify',
        },
        options: Options(
          headers: const {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'Authorization': null,
          },
          extra: const {'skipUnauthorizedCallback': true},
        ),
      );
      final loginDto = LoginResponseDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
      // Best-effort revoke the temporary verification token
      try {
        await _dio.post<Map<String, dynamic>>(
          '$target/auth/logout',
          options: Options(
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer ${loginDto.token}',
            },
            extra: const {'skipUnauthorizedCallback': true},
          ),
        );
      } catch (_) {}
      return loginDto.user;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  // ==================== MASTER DATA ====================

  Future<List<LokasiDto>> fetchAllKios() => _fetchAllPages<LokasiDto>(
        '/kios',
        (json) => LokasiDto.fromJson(json),
      );

  Future<List<LokasiDto>> fetchAllGudang() => _fetchAllPages<LokasiDto>(
        '/gudang',
        (json) => LokasiDto.fromJson(json),
      );

  Future<List<KategoriBiayaDto>> fetchAllKategoriBiaya() =>
      _fetchAllPages<KategoriBiayaDto>(
        '/kategori-biaya',
        (json) => KategoriBiayaDto.fromJson(json),
      );

  Future<List<MetodePembayaranDto>> fetchAllMetodePembayaran() =>
      _fetchAllPages<MetodePembayaranDto>(
        '/metode-pembayaran',
        (json) => MetodePembayaranDto.fromJson(json),
      );

  Future<List<KontakDto>> fetchAllCustomers({String? query}) =>
      _fetchAllPages<KontakDto>(
        '/customer',
        (json) => KontakDto.fromJson(json),
        extraQuery: {
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        },
      );

  Future<KontakDto> createCustomer({
    required String nama,
    String? noHp,
    String? alamat,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/customer',
        data: {
          'nama': nama.trim(),
          'no_hp': (noHp ?? '').trim().isEmpty ? null : noHp!.trim(),
          'alamat': (alamat ?? '').trim().isEmpty ? null : alamat!.trim(),
        },
      );
      return KontakDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<KontakDto> updateCustomer({
    required int id,
    required String nama,
    String? noHp,
    String? alamat,
  }) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>(
        '/customer/$id',
        data: {
          'nama': nama.trim(),
          'no_hp': (noHp ?? '').trim().isEmpty ? null : noHp!.trim(),
          'alamat': (alamat ?? '').trim().isEmpty ? null : alamat!.trim(),
        },
      );
      return KontakDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> deleteCustomer(int id) async {
    try {
      await _dio.delete<Map<String, dynamic>>('/customer/$id');
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<BarangDto>> fetchAllBarang({
    required int lokasiId,
    bool? hanyaAktif,
  }) =>
      _fetchAllPages<BarangDto>(
        '/barang',
        (json) => BarangDto.fromJson(json),
        extraQuery: {
          'id_lokasi': lokasiId,
          if (hanyaAktif != null) 'hanya_aktif': hanyaAktif ? 1 : 0,
        },
      );

  Future<BarangDto> fetchBarangByBarcode(
    String barcode, {
    required int lokasiId,
  }) async {
    try {
      final encoded = Uri.encodeComponent(barcode.trim());
      final res = await _dio.get<Map<String, dynamic>>(
        '/barang/barcode/$encoded',
        queryParameters: {'id_lokasi': lokasiId},
      );
      return BarangDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<BarangDto> createBarang(Map<String, dynamic> payload) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/barang',
        data: payload,
      );
      return BarangDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<BarangDto> updateBarang(int id, Map<String, dynamic> payload) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>(
        '/barang/$id',
        data: payload,
      );
      return BarangDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> deleteBarang(int id) async {
    try {
      await _dio.delete<Map<String, dynamic>>('/barang/$id');
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<BarangDto> uploadBarangGambar(int id, String filePath) async {
    try {
      final form = FormData.fromMap({
        'gambar': await MultipartFile.fromFile(filePath),
      });
      final res = await _dio.post<Map<String, dynamic>>(
        '/barang/$id/gambar',
        data: form,
      );
      return BarangDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  // ==================== PENJUALAN & LAPORAN ====================

  Future<PenjualanDto> createPenjualan(Map<String, dynamic> payload) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/penjualan',
        data: payload,
      );
      return PenjualanDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<PaginatedResponseDto<PenjualanDto>> fetchPenjualanList({
    String? dari,
    String? sampai,
    String? tipe,
    String? q,
    int page = 1,
    int perPage = 50,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/penjualan',
        queryParameters: {
          'page': page,
          'per_page': perPage.clamp(1, 200),
          if (dari != null && dari.isNotEmpty) 'dari': dari,
          if (sampai != null && sampai.isNotEmpty) 'sampai': sampai,
          if (tipe != null && tipe.isNotEmpty) 'tipe': tipe,
          if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        },
      );
      final body = res.data!;
      final items = (body['data'] as List<dynamic>? ?? const [])
          .map((e) => PenjualanDto.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final meta = PaginatedMetaDto.fromJson(
        Map<String, dynamic>.from(body['meta'] as Map? ?? const {}),
      );
      return PaginatedResponseDto(data: items, meta: meta);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<PenjualanDto> fetchPenjualanDetail(int id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/penjualan/$id');
      return PenjualanDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<LaporanKasirHarianDto> fetchLaporanKasirHarian({
    String? tanggal,
    int? idUser,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/laporan/kasir-harian',
        queryParameters: {
          if (tanggal != null && tanggal.isNotEmpty) 'tanggal': tanggal,
          'id_user': ?idUser,
        },
      );
      return LaporanKasirHarianDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  // ==================== BATAL & RETUR PENJUALAN ====================

  Future<PenjualanDto> cancelPenjualan(
    int id, {
    required String alasan,
    int? idMetodePembayaran,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/penjualan/$id/batal',
        data: {
          'alasan': alasan.trim(),
          'id_metode_pembayaran': ?idMetodePembayaran,
        },
      );
      return PenjualanDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<PenjualanDto> returnPenjualan(
    int id, {
    required String alasan,
    int? idMetodePembayaran,
    required List<Map<String, dynamic>> items,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/penjualan/$id/retur',
        data: {
          'alasan': alasan.trim(),
          'id_metode_pembayaran': ?idMetodePembayaran,
          'items': items,
        },
      );
      return PenjualanDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  // ==================== SHIFT KASIR ====================

  Future<ShiftDto?> fetchActiveShift() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/shift/aktif');
      final data = res.data?['data'];
      if (data is! Map) return null;
      return ShiftDto.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<ShiftDto> openShift({
    int? idLokasi,
    required int modalAwal,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/shift',
        data: {
          'id_lokasi': ?idLokasi,
          'modal_awal': modalAwal,
        },
      );
      return ShiftDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<ShiftDto> closeShift(
    int shiftId, {
    required int uangFisik,
    String? catatan,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/shift/$shiftId/tutup',
        data: {
          'uang_fisik': uangFisik,
          if (catatan != null && catatan.trim().isNotEmpty)
            'catatan': catatan.trim(),
        },
      );
      return ShiftDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<ShiftDto>> fetchShiftList({
    int? idLokasi,
    String? status,
    int perPage = 50,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/shift',
        queryParameters: {
          'per_page': perPage,
          'id_lokasi': ?idLokasi,
          if (status != null && status.isNotEmpty) 'status': status,
        },
      );
      final list = (res.data?['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => ShiftDto.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<ShiftDto> fetchShiftDetail(int shiftId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/shift/$shiftId');
      return ShiftDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  // ==================== PERMINTAAN BARANG KIOS ====================

  Future<List<PermintaanDto>> fetchPermintaanList({
    String? status,
    int? idLokasi,
    String? diubahSejak,
    int perPage = 100,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/permintaan',
        queryParameters: {
          'per_page': perPage,
          if (status != null && status.isNotEmpty) 'status': status,
          'id_lokasi': ?idLokasi,
          if (diubahSejak != null && diubahSejak.isNotEmpty)
            'diubah_sejak': diubahSejak,
        },
      );
      final list = (res.data?['data'] as List<dynamic>? ?? const []);
      return list
          .map(
            (e) => PermintaanDto.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<PermintaanDto> createPermintaan(Map<String, dynamic> payload) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/permintaan',
        data: payload,
      );
      return PermintaanDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<PermintaanDto> fetchPermintaanDetail(int id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/permintaan/$id');
      return PermintaanDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<PermintaanDto> cancelPermintaan(int id, {String? alasan}) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/permintaan/$id/batal',
        data: {
          if (alasan != null && alasan.trim().isNotEmpty)
            'alasan': alasan.trim(),
        },
      );
      return PermintaanDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  // ==================== STOK OPNAME ====================

  Future<List<OpnameBatchDto>> fetchOpnameBatches(int lokasiId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/opname/batch',
        queryParameters: {'id_lokasi': lokasiId},
      );
      final list = (res.data?['data'] as List<dynamic>? ?? const []);
      return list
          .map(
            (e) => OpnameBatchDto.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<OpnameDto>> fetchOpnameList({
    int? idLokasi,
    int perPage = 50,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/opname',
        queryParameters: {
          'per_page': perPage,
          'id_lokasi': ?idLokasi,
        },
      );
      final list = (res.data?['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => OpnameDto.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<OpnameDto> createOpname({
    required int idLokasi,
    String? catatan,
    required List<Map<String, dynamic>> items,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/opname',
        data: {
          'id_lokasi': idLokasi,
          if (catatan != null && catatan.trim().isNotEmpty)
            'catatan': catatan.trim(),
          'items': items,
        },
      );
      return OpnameDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  // ==================== BIAYA / PENGELUARAN LACI KASIR ====================

  Future<List<BiayaDto>> fetchBiayaList({
    int? idLokasi,
    int perPage = 50,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/biaya',
        queryParameters: {
          'per_page': perPage,
          'id_lokasi': ?idLokasi,
        },
      );
      final list = (res.data?['data'] as List<dynamic>? ?? const []);
      return list
          .map((e) => BiayaDto.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<BiayaDto> createBiaya({
    required String tanggal,
    required int idKategoriBiaya,
    int? idLokasi,
    required int jumlah,
    String? keterangan,
    required int idMetodePembayaran,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/biaya',
        data: {
          'tanggal': tanggal,
          'id_kategori_biaya': idKategoriBiaya,
          'id_lokasi': ?idLokasi,
          'jumlah': jumlah,
          if (keterangan != null && keterangan.trim().isNotEmpty)
            'keterangan': keterangan.trim(),
          'id_metode_pembayaran': idMetodePembayaran,
        },
      );
      return BiayaDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<BiayaDto> cancelBiaya(int id, {required String alasan}) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/biaya/$id/batal',
        data: {'alasan': alasan.trim()},
      );
      return BiayaDto.fromJson(
        Map<String, dynamic>.from(res.data!['data'] as Map),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  // ==================== HELPERS ====================

  Future<List<T>> _fetchAllPages<T>(
    String path,
    T Function(Map<String, dynamic> json) parser, {
    Map<String, dynamic> extraQuery = const {},
  }) async {
    final results = <T>[];
    int page = 1;
    int lastPage = 1;

    try {
      do {
        final res = await _dio.get<Map<String, dynamic>>(
          path,
          queryParameters: {
            ...extraQuery,
            'page': page,
            'per_page': 200,
          },
        );
        final body = res.data!;
        final list = (body['data'] as List<dynamic>? ?? const []);
        for (final item in list) {
          results.add(parser(Map<String, dynamic>.from(item as Map)));
        }
        final meta = body['meta'] as Map?;
        lastPage = (meta?['last_page'] as num?)?.toInt() ?? 1;
        page++;
      } while (page <= lastPage);

      return results;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  ApiException _mapError(DioException e) {
    final response = e.response;
    if (response == null) {
      final isTimeout = e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout;
      final isSocket = e.error is SocketException ||
          e.type == DioExceptionType.connectionError;
      return ApiException(
        message: isTimeout
            ? 'Koneksi ke server melebihi batas waktu (timeout).'
            : (isSocket
                ? 'Tidak dapat terhubung ke server API. Periksa jaringan atau Server URL.'
                : 'Gagal terhubung ke server API.'),
        isNetworkError: true,
      );
    }

    final status = response.statusCode;
    final data = response.data;
    String message = 'Terjadi kesalahan pada server ($status).';
    final fieldErrors = <String, List<String>>{};

    if (data is Map) {
      if (data['message'] != null && data['message'].toString().isNotEmpty) {
        message = data['message'].toString();
      }
      if (data['errors'] is Map) {
        final rawErrors = data['errors'] as Map;
        for (final entry in rawErrors.entries) {
          final key = entry.key.toString();
          if (entry.value is List) {
            fieldErrors[key] =
                (entry.value as List).map((x) => x.toString()).toList();
          } else if (entry.value != null) {
            fieldErrors[key] = [entry.value.toString()];
          }
        }
      }
    }

    int? retryAfter;
    final retryHeader = response.headers.value('retry-after');
    if (retryHeader != null) {
      retryAfter = int.tryParse(retryHeader);
    }

    if (status == 429 && retryAfter != null) {
      message = 'Terlalu banyak percobaan. Coba lagi dalam $retryAfter detik.';
    }

    return ApiException(
      statusCode: status,
      message: message,
      fieldErrors: fieldErrors,
      isNetworkError: false,
      retryAfterSeconds: retryAfter,
    );
  }
}
