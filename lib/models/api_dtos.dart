import '../config/api_config.dart';
import '../models/pos_models.dart';

class RefDto {
  final int id;
  final String nama;

  const RefDto({required this.id, required this.nama});

  factory RefDto.fromJson(Map<String, dynamic> json) => RefDto(
        id: (json['id'] as num).toInt(),
        nama: (json['nama'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {'id': id, 'nama': nama};
}

class AkunDto {
  final int id;
  final String nama;
  final String email;
  final RefDto role;
  final String? roleTipeLokasi;
  final LokasiDto? lokasi;
  final List<String> permission;

  const AkunDto({
    required this.id,
    required this.nama,
    required this.email,
    required this.role,
    this.roleTipeLokasi,
    this.lokasi,
    required this.permission,
  });

  factory AkunDto.fromJson(Map<String, dynamic> json) {
    final roleMap = Map<String, dynamic>.from(json['role'] as Map);
    return AkunDto(
      id: (json['id'] as num).toInt(),
      nama: (json['nama'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: RefDto.fromJson(roleMap),
      roleTipeLokasi: roleMap['tipe_lokasi']?.toString(),
      lokasi: json['lokasi'] is Map
          ? LokasiDto.fromJson(
              Map<String, dynamic>.from(json['lokasi'] as Map),
            )
          : null,
      permission: (json['permission'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nama': nama,
        'email': email,
        'role': {
          ...role.toJson(),
          'tipe_lokasi': roleTipeLokasi,
        },
        'lokasi': lokasi?.toJson(),
        'permission': permission,
      };

  UserRole toUserRole() {
    final lower = role.nama.toLowerCase();
    if (lower.contains('admin')) return UserRole.admin;
    if (lower.contains('kasir')) return UserRole.kasir;
    if (lower.contains('gudang')) return UserRole.gudang;
    if (permission.contains('penjualan.ritel')) return UserRole.kasir;
    return UserRole.gudang;
  }

  bool get canAccessPos =>
      permission.contains('penjualan.ritel') || toUserRole().canAccessPos;

  EmployeeUser toEmployeeUser() {
    final usernamePart = email.contains('@') ? email.split('@').first : email;
    return EmployeeUser(
      id: id.toString(),
      name: nama,
      username: usernamePart,
      email: email,
      phone: '-',
      role: toUserRole(),
      password: '',
      roleName: role.nama,
      roleLocationType: roleTipeLokasi,
      boundLocationId: lokasi?.id.toString(),
      boundLocationName: lokasi?.nama,
      boundLocationType: lokasi?.tipe,
      permissions: List<String>.unmodifiable(permission),
    );
  }
}

class LoginResponseDto {
  final String token;
  final DateTime? berlakuSampai;
  final AkunDto user;

  const LoginResponseDto({
    required this.token,
    required this.berlakuSampai,
    required this.user,
  });

  factory LoginResponseDto.fromJson(Map<String, dynamic> json) =>
      LoginResponseDto(
        token: (json['token'] ?? '').toString(),
        berlakuSampai: json['berlaku_sampai'] != null
            ? DateTime.tryParse(json['berlaku_sampai'].toString())
            : null,
        user: AkunDto.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
      );
}

class LokasiDto {
  final int id;
  final String tipe;
  final String nama;
  final String? avatarUrl;
  final String? alamat;

  const LokasiDto({
    required this.id,
    required this.tipe,
    required this.nama,
    this.avatarUrl,
    this.alamat,
  });

  factory LokasiDto.fromJson(Map<String, dynamic> json) => LokasiDto(
        id: (json['id'] as num).toInt(),
        tipe: (json['tipe'] ?? 'kios').toString(),
        nama: (json['nama'] ?? '').toString(),
        avatarUrl: json['avatar_url']?.toString(),
        alamat: json['alamat']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'tipe': tipe,
        'nama': nama,
        'avatar_url': avatarUrl,
        'alamat': alamat,
      };

  KiosLocation toKiosLocation() => KiosLocation(
        id: id.toString(),
        code: 'KIOS-${id.toString().padLeft(2, '0')}',
        name: nama,
        address: (alamat ?? '').trim().isEmpty ? 'Alamat belum diisi' : alamat!,
        phone: '-',
      );

  WarehouseLocation toWarehouseLocation() => WarehouseLocation(
        id: id.toString(),
        name: nama,
        address: (alamat ?? '').trim().isEmpty ? 'Alamat belum diisi' : alamat!,
      );
}

class KontakDto {
  final int id;
  final String nama;
  final String? noHp;
  final String? alamat;

  const KontakDto({
    required this.id,
    required this.nama,
    this.noHp,
    this.alamat,
  });

  factory KontakDto.fromJson(Map<String, dynamic> json) => KontakDto(
        id: (json['id'] as num).toInt(),
        nama: (json['nama'] ?? '').toString(),
        noHp: json['no_hp']?.toString(),
        alamat: json['alamat']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nama': nama,
        'no_hp': noHp,
        'alamat': alamat,
      };

  Customer toCustomer() => Customer(
        id: id.toString(),
        name: nama,
        phone: noHp ?? '',
        address: alamat ?? '',
      );
}

class MetodePembayaranDto {
  final int id;
  final String nama;
  final String jenis; // tunai | transfer | va
  final String? noRekening;

  const MetodePembayaranDto({
    required this.id,
    required this.nama,
    required this.jenis,
    this.noRekening,
  });

  factory MetodePembayaranDto.fromJson(Map<String, dynamic> json) =>
      MetodePembayaranDto(
        id: (json['id'] as num).toInt(),
        nama: (json['nama'] ?? '').toString(),
        jenis: (json['jenis'] ?? 'tunai').toString(),
        noRekening: json['no_rekening']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nama': nama,
        'jenis': jenis,
        'no_rekening': noRekening,
      };

  PaymentMethodOption toPaymentMethodOption() {
    final lowerName = nama.toLowerCase();
    final isCash = jenis == 'tunai';
    final isQris = lowerName.contains('qris');
    return PaymentMethodOption(
      id: id.toString(),
      code: jenis.toUpperCase(),
      name: nama,
      isCash: isCash,
      isQris: isQris,
      accountNumber: noRekening ?? '',
      accountHolder: isCash ? '' : 'Kios Sayur Segar',
      description: switch (jenis) {
        'tunai' => 'Pembayaran uang tunai langsung di kasir',
        'va' => 'Pembayaran melalui Virtual Account',
        _ => 'Pembayaran transfer bank',
      },
    );
  }
}

class BarangDto {
  final int id;
  final String barcode;
  final String nama;
  final String? gambarUrl;
  final String satuanBesar;
  final String satuanKecil;
  final int jumlahPerSatuanBesar;
  final bool kadaluarsa;
  final bool timbang;
  final int? hargaBeli; // null for kasir without barang.harga-beli
  final int hargaGrosir;
  final int hargaRitel;
  final int stokMinimum;
  final bool aktif;
  final int stok;

  const BarangDto({
    required this.id,
    required this.barcode,
    required this.nama,
    this.gambarUrl,
    required this.satuanBesar,
    required this.satuanKecil,
    required this.jumlahPerSatuanBesar,
    required this.kadaluarsa,
    this.timbang = false,
    this.hargaBeli,
    required this.hargaGrosir,
    required this.hargaRitel,
    required this.stokMinimum,
    required this.aktif,
    required this.stok,
  });

  factory BarangDto.fromJson(Map<String, dynamic> json) => BarangDto(
        id: (json['id'] as num).toInt(),
        barcode: (json['barcode'] ?? '').toString(),
        nama: (json['nama'] ?? '').toString(),
        gambarUrl: json['gambar_url']?.toString(),
        satuanBesar: (json['satuan_besar'] ?? 'dus').toString(),
        satuanKecil: (json['satuan_kecil'] ?? 'pcs').toString(),
        jumlahPerSatuanBesar:
            (json['jumlah_per_satuan_besar'] as num?)?.toInt() ?? 1,
        kadaluarsa: json['kadaluarsa'] == true,
        timbang: json['timbang'] == true,
        hargaBeli: (json['harga_beli'] as num?)?.toInt(),
        hargaGrosir: (json['harga_grosir'] as num?)?.toInt() ?? 0,
        hargaRitel: (json['harga_ritel'] as num?)?.toInt() ?? 0,
        stokMinimum: (json['stok_minimum'] as num?)?.toInt() ?? 0,
        aktif: json['aktif'] != false,
        stok: (json['stok'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'barcode': barcode,
        'nama': nama,
        'gambar_url': gambarUrl,
        'satuan_besar': satuanBesar,
        'satuan_kecil': satuanKecil,
        'jumlah_per_satuan_besar': jumlahPerSatuanBesar,
        'kadaluarsa': kadaluarsa,
        'timbang': timbang,
        if (hargaBeli != null) 'harga_beli': hargaBeli,
        'harga_grosir': hargaGrosir,
        'harga_ritel': hargaRitel,
        'stok_minimum': stokMinimum,
        'aktif': aktif,
        'stok': stok,
      };

  /// Backend `timbang: true` stores `satuan_besar = 'kg'`, `satuan_kecil = 'gram'`,
  /// `jumlah_per_satuan_besar = 1000`, and `harga_ritel` is ALREADY price per kg!
  int get weightSubUnitFactor {
    if (timbang) return 1000;
    final kecil = satuanKecil.trim().toLowerCase();
    final besar = satuanBesar.trim().toLowerCase();
    if (besar == 'kg' && (kecil == 'gram' || kecil == 'gr' || kecil == 'g')) {
      return jumlahPerSatuanBesar > 0 ? jumlahPerSatuanBesar : 1000;
    }
    if (besar == 'kg' && (kecil == 'ons' || kecil == '100g')) {
      return jumlahPerSatuanBesar > 0 ? jumlahPerSatuanBesar : 10;
    }
    return 1;
  }

  bool get isWeightedProduct => timbang || weightSubUnitFactor > 1;

  static String inferCategory(String name) {
    final n = name.toLowerCase();
    if (n.contains('bayam') ||
        n.contains('kangkung') ||
        n.contains('sawi') ||
        n.contains('tomat') ||
        n.contains('cabai') ||
        n.contains('cabe') ||
        n.contains('brokoli') ||
        n.contains('kol') ||
        n.contains('kubis') ||
        n.contains('buncis') ||
        n.contains('timun') ||
        n.contains('sayur')) {
      return 'sayur';
    }
    if (n.contains('wortel') ||
        n.contains('kentang') ||
        n.contains('bawang') ||
        n.contains('jeruk') ||
        n.contains('pisang') ||
        n.contains('buah') ||
        n.contains('apel') ||
        n.contains('mangga')) {
      return 'buah-umbi';
    }
    if (n.contains('telur') ||
        n.contains('tempe') ||
        n.contains('tahu') ||
        n.contains('ayam') ||
        n.contains('daging') ||
        n.contains('ikan')) {
      return 'lauk';
    }
    if (n.contains('air') ||
        n.contains('teh') ||
        n.contains('susu') ||
        n.contains('minum') ||
        n.contains('sabun') ||
        n.contains('deterjen') ||
        n.contains('tisu')) {
      return 'minuman';
    }
    return 'sembako';
  }

  Product toProduct({String? apiBaseUrl}) {
    final factor = weightSubUnitFactor;
    final weighted = isWeightedProduct;
    // Per backend PenjualanService: when `timbang == true`, `harga_ritel` is already per kg.
    final displayPrice =
        timbang ? hargaRitel : (weighted ? hargaRitel * factor : hargaRitel);
    final displayStock = weighted ? stok / factor : stok.toDouble();
    final displayMinStock =
        weighted ? stokMinimum / factor : stokMinimum.toDouble();
    final digits = barcode.replaceAll(RegExp(r'\D'), '');
    final plu = digits.length >= 5
        ? digits.substring(digits.length - 5)
        : id.toString().padLeft(5, '0');
    final resolvedImage =
        ApiConfig.resolveAssetUrl(gambarUrl, apiBaseUrl: apiBaseUrl);

    return Product(
      id: id.toString(),
      sku: 'BRG-${id.toString().padLeft(3, '0')}',
      barcode: barcode,
      plu: plu,
      name: nama,
      category: inferCategory(nama),
      saleType: weighted ? SaleType.weight : SaleType.unit,
      unit: weighted ? 'kg' : satuanKecil,
      price: displayPrice,
      image: resolvedImage,
      stock: displayStock,
      minStock: displayMinStock,
      isActive: aktif,
      satuanBesar: satuanBesar,
      satuanKecil: satuanKecil,
      jumlahPerSatuanBesar: jumlahPerSatuanBesar,
      kadaluarsa: kadaluarsa,
      hargaBeli: hargaBeli,
      hargaGrosir: hargaGrosir,
      weightUnitFactor: factor,
    );
  }
}

class PenjualanDetailDto {
  final int id;
  final int barangId;
  final String barcode;
  final String barangNama;
  final String satuanKecil;
  final String namaSatuan;
  final bool perKg;
  final int jumlah;
  final int jumlahKecil;
  final int harga;
  final int subtotal;
  final int diretur;

  const PenjualanDetailDto({
    required this.id,
    required this.barangId,
    required this.barcode,
    required this.barangNama,
    required this.satuanKecil,
    required this.namaSatuan,
    this.perKg = false,
    required this.jumlah,
    required this.jumlahKecil,
    required this.harga,
    required this.subtotal,
    this.diretur = 0,
  });

  factory PenjualanDetailDto.fromJson(Map<String, dynamic> json) {
    final barang = Map<String, dynamic>.from(json['barang'] as Map);
    return PenjualanDetailDto(
      id: (json['id'] as num).toInt(),
      barangId: (barang['id'] as num).toInt(),
      barcode: (barang['barcode'] ?? '').toString(),
      barangNama: (barang['nama'] ?? '').toString(),
      satuanKecil: (barang['satuan_kecil'] ?? 'pcs').toString(),
      namaSatuan: (json['nama_satuan'] ?? 'pcs').toString(),
      perKg: json['per_kg'] == true,
      jumlah: (json['jumlah'] as num).toInt(),
      jumlahKecil: (json['jumlah_kecil'] as num?)?.toInt() ??
          (json['jumlah'] as num).toInt(),
      harga: (json['harga'] as num).toInt(),
      subtotal: (json['subtotal'] as num).toInt(),
      diretur: (json['diretur'] as num?)?.toInt() ?? 0,
    );
  }

  CartItem toCartItem() {
    final kecil = satuanKecil.trim().toLowerCase();
    final isGram = perKg || kecil == 'gram' || kecil == 'gr' || kecil == 'g';
    final isOns = !perKg && (kecil == 'ons' || kecil == '100g');
    final isWeight = isGram || isOns;
    final factor = isGram ? 1000 : (isOns ? 10 : 1);
    // When backend sets `per_kg: true`, `harga` is ALREADY price per kg!
    final displayPrice = perKg ? harga : (isWeight ? harga * factor : harga);
    return CartItem(
      detailId: id,
      productId: barangId.toString(),
      name: barangNama,
      category: BarangDto.inferCategory(barangNama),
      image: '',
      saleType: isWeight ? SaleType.weight : SaleType.unit,
      unit: isWeight ? 'kg' : namaSatuan,
      price: displayPrice,
      qty: isWeight ? jumlah / factor : jumlah.toDouble(),
      subtotal: subtotal,
      weightUnitFactor: factor,
      returnedApiQty: diretur,
    );
  }
}

class PembayaranDto {
  final int id;
  final DateTime tanggal;
  final int metodeId;
  final String metodeNama;
  final String metodeJenis;
  final RefDto user;
  final int jumlah;
  final int uangDiterima;
  final int kembalian;
  final String? catatan;

  const PembayaranDto({
    required this.id,
    required this.tanggal,
    required this.metodeId,
    required this.metodeNama,
    required this.metodeJenis,
    required this.user,
    required this.jumlah,
    required this.uangDiterima,
    required this.kembalian,
    this.catatan,
  });

  factory PembayaranDto.fromJson(Map<String, dynamic> json) {
    final metode = Map<String, dynamic>.from(json['metode'] as Map);
    return PembayaranDto(
      id: (json['id'] as num).toInt(),
      tanggal: DateTime.tryParse((json['tanggal'] ?? '').toString()) ??
          DateTime.now(),
      metodeId: (metode['id'] as num).toInt(),
      metodeNama: (metode['nama'] ?? 'Tunai').toString(),
      metodeJenis: (metode['jenis'] ?? 'tunai').toString(),
      user: RefDto.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
      jumlah: (json['jumlah'] as num).toInt(),
      uangDiterima: (json['uang_diterima'] as num).toInt(),
      kembalian: (json['kembalian'] as num).toInt(),
      catatan: json['catatan']?.toString(),
    );
  }
}

class PenjualanDto {
  final int id;
  final String noInvoice;
  final String tipe;
  final String status;
  final DateTime tanggal;
  final LokasiDto lokasi;
  final KontakDto? customer;
  final RefDto user;
  final int subtotal;
  final int diskon;
  final int total;
  final int totalRetur;
  final int dibayar;
  final int sisa;
  final String? jatuhTempo;
  final String? catatan;
  final String? alasanBatal;
  final List<PenjualanDetailDto>? detail;
  final List<PembayaranDto>? pembayaran;

  const PenjualanDto({
    required this.id,
    required this.noInvoice,
    required this.tipe,
    required this.status,
    required this.tanggal,
    required this.lokasi,
    this.customer,
    required this.user,
    required this.subtotal,
    required this.diskon,
    required this.total,
    this.totalRetur = 0,
    required this.dibayar,
    required this.sisa,
    this.jatuhTempo,
    this.catatan,
    this.alasanBatal,
    this.detail,
    this.pembayaran,
  });

  factory PenjualanDto.fromJson(Map<String, dynamic> json) {
    final dibatalkan = json['dibatalkan'] is Map
        ? Map<String, dynamic>.from(json['dibatalkan'] as Map)
        : null;
    return PenjualanDto(
      id: (json['id'] as num).toInt(),
      noInvoice: (json['no_invoice'] ?? '').toString(),
      tipe: (json['tipe'] ?? 'ritel').toString(),
      status: (json['status'] ?? 'lunas').toString(),
      tanggal:
          DateTime.tryParse((json['tanggal'] ?? '').toString())?.toLocal() ??
              DateTime.now(),
      lokasi: LokasiDto.fromJson(
        Map<String, dynamic>.from(json['lokasi'] as Map),
      ),
      customer: json['customer'] is Map
          ? KontakDto.fromJson(
              Map<String, dynamic>.from(json['customer'] as Map),
            )
          : null,
      user: RefDto.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
      subtotal: (json['subtotal'] as num).toInt(),
      diskon: (json['diskon'] as num).toInt(),
      total: (json['total'] as num).toInt(),
      totalRetur: (json['total_retur'] as num?)?.toInt() ?? 0,
      dibayar: (json['dibayar'] as num).toInt(),
      sisa: (json['sisa'] as num).toInt(),
      jatuhTempo: json['jatuh_tempo']?.toString(),
      catatan: json['catatan']?.toString(),
      alasanBatal: dibatalkan?['alasan']?.toString(),
      detail: json['detail'] is List
          ? (json['detail'] as List)
              .map(
                (e) => PenjualanDetailDto.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList()
          : null,
      pembayaran: json['pembayaran'] is List
          ? (json['pembayaran'] as List)
              .map(
                (e) => PembayaranDto.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList()
          : null,
    );
  }

  TransactionRecord toTransactionRecord({
    String? localId,
    List<PaymentMethodOption> knownMethods = const [],
  }) {
    final firstPay =
        (pembayaran != null && pembayaran!.isNotEmpty) ? pembayaran!.first : null;
    final methodId = firstPay?.metodeId.toString() ?? '1';
    final methodName = firstPay?.metodeNama ?? 'Tunai';
    final isCash = firstPay == null ? true : firstPay.metodeJenis == 'tunai';
    String accountNumber = '';
    for (final m in knownMethods) {
      if (m.id == methodId) {
        accountNumber = m.accountNumber;
        break;
      }
    }

    return TransactionRecord(
      id: noInvoice,
      serverId: id,
      localId: localId,
      syncStatus: TransactionSyncStatus.synced,
      timestamp: tanggal,
      kiosId: lokasi.id.toString(),
      kiosName: lokasi.nama,
      cashierId: user.id.toString(),
      cashierName: user.nama,
      customerId: customer?.id.toString(),
      customerName: customer?.nama ?? 'Pelanggan Umum',
      note: catatan ?? '',
      items: detail?.map((d) => d.toCartItem()).toList() ?? const [],
      subtotal: subtotal,
      discountAmount: diskon,
      total: total,
      totalReturned: totalRetur,
      isCancelled: status == 'batal' || alasanBatal != null,
      cancelReason: alasanBatal,
      paymentMethodId: methodId,
      paymentMethodName: methodName,
      paymentAccountNumber: accountNumber,
      isCashPayment: isCash,
      paidAmount: firstPay?.uangDiterima ?? dibayar,
      changeAmount: firstPay?.kembalian ?? 0,
      reference: firstPay?.catatan ?? '',
    );
  }
}

class PaginatedMetaDto {
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;

  const PaginatedMetaDto({
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
  });

  factory PaginatedMetaDto.fromJson(Map<String, dynamic> json) =>
      PaginatedMetaDto(
        currentPage: (json['current_page'] as num?)?.toInt() ?? 1,
        lastPage: (json['last_page'] as num?)?.toInt() ?? 1,
        perPage: (json['per_page'] as num?)?.toInt() ?? 20,
        total: (json['total'] as num?)?.toInt() ?? 0,
      );
}

class PaginatedResponseDto<T> {
  final List<T> data;
  final PaginatedMetaDto meta;

  const PaginatedResponseDto({required this.data, required this.meta});
}

class LaporanPerMetodeDto {
  final String nama;
  final String jenis;
  final int jumlahTransaksi;
  final int total;

  const LaporanPerMetodeDto({
    required this.nama,
    required this.jenis,
    required this.jumlahTransaksi,
    required this.total,
  });

  factory LaporanPerMetodeDto.fromJson(Map<String, dynamic> json) =>
      LaporanPerMetodeDto(
        nama: (json['nama'] ?? '').toString(),
        jenis: (json['jenis'] ?? 'tunai').toString(),
        jumlahTransaksi: (json['jumlah_transaksi'] as num?)?.toInt() ?? 0,
        total: (json['total'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'nama': nama,
        'jenis': jenis,
        'jumlah_transaksi': jumlahTransaksi,
        'total': total,
      };
}

class LaporanPenjualanItemDto {
  final int id;
  final String noInvoice;
  final DateTime tanggal;
  final String tipe;
  final String lokasi;
  final String? customer;
  final String kasir;
  final int total;
  final String status;

  const LaporanPenjualanItemDto({
    required this.id,
    required this.noInvoice,
    required this.tanggal,
    required this.tipe,
    required this.lokasi,
    this.customer,
    required this.kasir,
    required this.total,
    required this.status,
  });

  factory LaporanPenjualanItemDto.fromJson(Map<String, dynamic> json) =>
      LaporanPenjualanItemDto(
        id: (json['id'] as num).toInt(),
        noInvoice: (json['no_invoice'] ?? '').toString(),
        tanggal: DateTime.tryParse((json['tanggal'] ?? '').toString())?.toLocal() ??
            DateTime.now(),
        tipe: (json['tipe'] ?? 'ritel').toString(),
        lokasi: (json['lokasi'] ?? '').toString(),
        customer: json['customer']?.toString(),
        kasir: (json['kasir'] ?? '').toString(),
        total: (json['total'] as num?)?.toInt() ?? 0,
        status: (json['status'] ?? 'lunas').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'no_invoice': noInvoice,
        'tanggal': tanggal.toIso8601String(),
        'tipe': tipe,
        'lokasi': lokasi,
        'customer': customer,
        'kasir': kasir,
        'total': total,
        'status': status,
      };
}

class LaporanKasirHarianDto {
  final String tanggal;
  final List<RefDto> pilihanKasir;
  final int jumlahTransaksi;
  final int totalPenjualan;
  final int totalDiskon;
  final int totalPenerimaan;
  final List<LaporanPerMetodeDto> perMetode;
  final List<LaporanPenjualanItemDto> penjualan;

  const LaporanKasirHarianDto({
    required this.tanggal,
    required this.pilihanKasir,
    required this.jumlahTransaksi,
    required this.totalPenjualan,
    required this.totalDiskon,
    required this.totalPenerimaan,
    required this.perMetode,
    required this.penjualan,
  });

  factory LaporanKasirHarianDto.fromJson(Map<String, dynamic> json) {
    final ringkasan =
        Map<String, dynamic>.from(json['ringkasan'] as Map? ?? const {});
    return LaporanKasirHarianDto(
      tanggal: (json['tanggal'] ?? '').toString(),
      pilihanKasir: (json['pilihan_kasir'] as List<dynamic>? ?? const [])
          .map((e) => RefDto.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      jumlahTransaksi: (ringkasan['jumlah_transaksi'] as num?)?.toInt() ?? 0,
      totalPenjualan: (ringkasan['total_penjualan'] as num?)?.toInt() ?? 0,
      totalDiskon: (ringkasan['total_diskon'] as num?)?.toInt() ?? 0,
      totalPenerimaan: (ringkasan['total_penerimaan'] as num?)?.toInt() ?? 0,
      perMetode: (json['per_metode'] as List<dynamic>? ?? const [])
          .map(
            (e) => LaporanPerMetodeDto.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList(),
      penjualan: (json['penjualan'] as List<dynamic>? ?? const [])
          .map(
            (e) => LaporanPenjualanItemDto.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'tanggal': tanggal,
        'pilihan_kasir': pilihanKasir.map((e) => e.toJson()).toList(),
        'ringkasan': {
          'jumlah_transaksi': jumlahTransaksi,
          'total_penjualan': totalPenjualan,
          'total_diskon': totalDiskon,
          'total_penerimaan': totalPenerimaan,
        },
        'per_metode': perMetode.map((e) => e.toJson()).toList(),
        'penjualan': penjualan.map((e) => e.toJson()).toList(),
      };
}

// ==================== SHIFT KASIR ====================

class ShiftDto {
  final int id;
  final RefDto user;
  final LokasiDto lokasi;
  final DateTime dibukaAt;
  final int modalAwal;
  final DateTime? ditutupAt;
  final RefDto? userTutup;
  final int? uangSeharusnya;
  final int? uangFisik;
  final int? selisih;
  final String? catatan;
  final ShiftRecap? rekap;

  const ShiftDto({
    required this.id,
    required this.user,
    required this.lokasi,
    required this.dibukaAt,
    required this.modalAwal,
    this.ditutupAt,
    this.userTutup,
    this.uangSeharusnya,
    this.uangFisik,
    this.selisih,
    this.catatan,
    this.rekap,
  });

  factory ShiftDto.fromJson(Map<String, dynamic> json) {
    ShiftRecap? recap;
    if (json['rekap'] is Map) {
      final r = Map<String, dynamic>.from(json['rekap'] as Map);
      final methods = (r['per_metode'] as List<dynamic>? ?? const []).map((m) {
        final mm = Map<String, dynamic>.from(m as Map);
        final metode = Map<String, dynamic>.from(mm['metode'] as Map);
        return ShiftMethodRecap(
          methodName: (metode['nama'] ?? '').toString(),
          jenis: (metode['jenis'] ?? 'tunai').toString(),
          cashIn: (mm['masuk'] as num?)?.toInt() ?? 0,
          cashOut: (mm['keluar'] as num?)?.toInt() ?? 0,
        );
      }).toList();
      recap = ShiftRecap(
        perMethod: methods,
        transactionCount: (r['jumlah_transaksi'] as num?)?.toInt() ?? 0,
        cashIn: (r['tunai_masuk'] as num?)?.toInt() ?? 0,
        cashOut: (r['tunai_keluar'] as num?)?.toInt() ?? 0,
        cashExpenses: (r['biaya_tunai'] as num?)?.toInt() ?? 0,
        expectedCash: (r['uang_seharusnya'] as num?)?.toInt() ?? 0,
      );
    }

    return ShiftDto(
      id: (json['id'] as num).toInt(),
      user: RefDto.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
      lokasi: LokasiDto.fromJson(
        Map<String, dynamic>.from(json['lokasi'] as Map),
      ),
      dibukaAt:
          DateTime.tryParse((json['dibuka_at'] ?? '').toString())?.toLocal() ??
              DateTime.now(),
      modalAwal: (json['modal_awal'] as num?)?.toInt() ?? 0,
      ditutupAt: json['ditutup_at'] != null
          ? DateTime.tryParse(json['ditutup_at'].toString())?.toLocal()
          : null,
      userTutup: json['user_tutup'] is Map
          ? RefDto.fromJson(
              Map<String, dynamic>.from(json['user_tutup'] as Map),
            )
          : null,
      uangSeharusnya: (json['uang_seharusnya'] as num?)?.toInt(),
      uangFisik: (json['uang_fisik'] as num?)?.toInt(),
      selisih: (json['selisih'] as num?)?.toInt(),
      catatan: json['catatan']?.toString(),
      rekap: recap,
    );
  }

  ShiftRecord toShiftRecord() => ShiftRecord(
        id: id,
        userId: user.id.toString(),
        userName: user.nama,
        lokasiId: lokasi.id.toString(),
        lokasiName: lokasi.nama,
        openedAt: dibukaAt,
        openingCash: modalAwal,
        closedAt: ditutupAt,
        closedByName: userTutup?.nama,
        expectedCash: uangSeharusnya,
        actualCash: uangFisik,
        difference: selisih,
        note: catatan,
        recap: rekap,
      );
}

// ==================== PERMINTAAN BARANG KIOS ====================

class PermintaanDto {
  final int id;
  final String noPermintaan;
  final String? ref;
  final String status; // diajukan | dikirim | ditolak | dibatalkan
  final LokasiDto lokasi;
  final LokasiDto? gudang;
  final RefDto user;
  final String? dibutuhkan;
  final String? catatan;
  final DateTime diajukanAt;
  final String? alasan;
  final String? noMutasi;
  final List<WarehouseRequestItem> items;

  const PermintaanDto({
    required this.id,
    required this.noPermintaan,
    this.ref,
    required this.status,
    required this.lokasi,
    this.gudang,
    required this.user,
    this.dibutuhkan,
    this.catatan,
    required this.diajukanAt,
    this.alasan,
    this.noMutasi,
    required this.items,
  });

  factory PermintaanDto.fromJson(Map<String, dynamic> json) {
    final detailList = (json['detail'] as List<dynamic>? ?? const []).map((d) {
      final dm = Map<String, dynamic>.from(d as Map);
      final barang = Map<String, dynamic>.from(dm['barang'] as Map);
      final timbang = barang['timbang'] == true;
      final satuan = (dm['satuan'] ?? 'kecil').toString();
      final jumlah = (dm['jumlah'] as num?)?.toInt() ?? 0;
      final dikirim = (dm['jumlah_dikirim'] as num?)?.toInt();
      final displayQty = timbang ? jumlah / 1000.0 : jumlah.toDouble();
      final displayDelivered =
          dikirim == null ? null : (timbang ? dikirim / 1000.0 : dikirim.toDouble());
      return WarehouseRequestItem(
        productId: (barang['id'] as num).toInt().toString(),
        productName: (barang['nama'] ?? '').toString(),
        unit: timbang ? 'kg' : (dm['nama_satuan'] ?? 'pcs').toString(),
        isWeighted: timbang,
        qty: displayQty,
        satuan: satuan,
        deliveredQty: displayDelivered,
        note: (dm['catatan'] ?? '').toString(),
      );
    }).toList();

    final mutasi = json['mutasi'] is Map
        ? Map<String, dynamic>.from(json['mutasi'] as Map)
        : null;

    return PermintaanDto(
      id: (json['id'] as num).toInt(),
      noPermintaan: (json['no_permintaan'] ?? '').toString(),
      ref: json['ref']?.toString(),
      status: (json['status'] ?? 'diajukan').toString(),
      lokasi: LokasiDto.fromJson(
        Map<String, dynamic>.from(json['lokasi'] as Map),
      ),
      gudang: json['gudang'] is Map
          ? LokasiDto.fromJson(
              Map<String, dynamic>.from(json['gudang'] as Map),
            )
          : null,
      user: RefDto.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
      dibutuhkan: json['dibutuhkan']?.toString(),
      catatan: json['catatan']?.toString(),
      diajukanAt:
          DateTime.tryParse((json['diajukan_at'] ?? '').toString())?.toLocal() ??
              DateTime.now(),
      alasan: json['alasan']?.toString(),
      noMutasi: mutasi?['no_mutasi']?.toString(),
      items: detailList,
    );
  }

  WarehouseRequest toWarehouseRequest() {
    final mappedStatus = switch (status) {
      'dikirim' => RequestStatus.received,
      'ditolak' => RequestStatus.rejected,
      'dibatalkan' => RequestStatus.cancelled,
      _ => RequestStatus.pending,
    };
    return WarehouseRequest(
      id: noPermintaan,
      serverId: id,
      ref: ref,
      createdAt: diajukanAt,
      requestedBy: user.nama,
      priority: RequestPriority.normal,
      status: mappedStatus,
      items: items,
      note: catatan ?? '',
      kiosId: lokasi.id.toString(),
      kiosName: lokasi.nama,
      warehouseId: gudang?.id.toString(),
      warehouseName: gudang?.nama,
      neededDate: dibutuhkan,
      reason: alasan,
      mutasiNo: noMutasi,
      isPendingSync: false,
    );
  }
}

// ==================== STOK OPNAME ====================

class OpnameBatchDto {
  final int barangId;
  final String barcode;
  final String nama;
  final String satuanKecil;
  final bool timbang;
  final String? tanggalKadaluarsa;
  final bool sudahKadaluarsa;
  final int jumlah;

  const OpnameBatchDto({
    required this.barangId,
    required this.barcode,
    required this.nama,
    required this.satuanKecil,
    required this.timbang,
    this.tanggalKadaluarsa,
    required this.sudahKadaluarsa,
    required this.jumlah,
  });

  factory OpnameBatchDto.fromJson(Map<String, dynamic> json) {
    final barang = Map<String, dynamic>.from(json['barang'] as Map);
    return OpnameBatchDto(
      barangId: (barang['id'] as num).toInt(),
      barcode: (barang['barcode'] ?? '').toString(),
      nama: (barang['nama'] ?? '').toString(),
      satuanKecil: (barang['satuan_kecil'] ?? 'pcs').toString(),
      timbang: barang['timbang'] == true,
      tanggalKadaluarsa: json['tanggal_kadaluarsa']?.toString(),
      sudahKadaluarsa: json['sudah_kadaluarsa'] == true,
      jumlah: (json['jumlah'] as num?)?.toInt() ?? 0,
    );
  }

  OpnameBatchItem toDomain() => OpnameBatchItem(
        barangId: barangId,
        barcode: barcode,
        barangName: nama,
        satuanKecil: satuanKecil,
        isWeighted: timbang,
        expiryDate: tanggalKadaluarsa,
        isExpired: sudahKadaluarsa,
        systemStock: jumlah,
      );
}

class OpnameDto {
  final int id;
  final String noOpname;
  final DateTime tanggal;
  final LokasiDto lokasi;
  final RefDto user;
  final String? catatan;
  final int nilaiSelisih;
  final List<OpnameDetailRecord> detail;

  const OpnameDto({
    required this.id,
    required this.noOpname,
    required this.tanggal,
    required this.lokasi,
    required this.user,
    this.catatan,
    required this.nilaiSelisih,
    required this.detail,
  });

  factory OpnameDto.fromJson(Map<String, dynamic> json) {
    final details = (json['detail'] as List<dynamic>? ?? const []).map((d) {
      final dm = Map<String, dynamic>.from(d as Map);
      final barang = Map<String, dynamic>.from(dm['barang'] as Map);
      return OpnameDetailRecord(
        barangName: (barang['nama'] ?? '').toString(),
        satuanKecil: (barang['satuan_kecil'] ?? 'pcs').toString(),
        isWeighted: barang['timbang'] == true,
        expiryDate: dm['tanggal_kadaluarsa']?.toString(),
        systemStock: (dm['stok_sistem'] as num?)?.toInt() ?? 0,
        physicalStock: (dm['stok_fisik'] as num?)?.toInt() ?? 0,
        diff: (dm['selisih'] as num?)?.toInt() ?? 0,
        reason: OpnameReason.fromApi(dm['alasan']?.toString()),
        valueImpact: (dm['nilai'] as num?)?.toInt() ?? 0,
      );
    }).toList();

    return OpnameDto(
      id: (json['id'] as num).toInt(),
      noOpname: (json['no_opname'] ?? '').toString(),
      tanggal:
          DateTime.tryParse((json['tanggal'] ?? '').toString())?.toLocal() ??
              DateTime.now(),
      lokasi: LokasiDto.fromJson(
        Map<String, dynamic>.from(json['lokasi'] as Map),
      ),
      user: RefDto.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
      catatan: json['catatan']?.toString(),
      nilaiSelisih: (json['nilai_selisih'] as num?)?.toInt() ?? 0,
      detail: details,
    );
  }

  OpnameRecord toDomain() => OpnameRecord(
        id: id,
        noOpname: noOpname,
        date: tanggal,
        lokasiName: lokasi.nama,
        userName: user.nama,
        note: catatan ?? '',
        valueDiff: nilaiSelisih,
        details: detail,
      );
}

// ==================== BIAYA / PENGELUARAN LACI KASIR ====================

class KategoriBiayaDto {
  final int id;
  final String nama;
  final bool aktif;

  const KategoriBiayaDto({
    required this.id,
    required this.nama,
    required this.aktif,
  });

  factory KategoriBiayaDto.fromJson(Map<String, dynamic> json) =>
      KategoriBiayaDto(
        id: (json['id'] as num).toInt(),
        nama: (json['nama'] ?? '').toString(),
        aktif: json['aktif'] != false,
      );

  ExpenseCategory toDomain() => ExpenseCategory(
        id: id.toString(),
        name: nama,
        active: aktif,
      );
}

class BiayaDto {
  final int id;
  final String tanggal;
  final RefDto kategori;
  final LokasiDto? lokasi;
  final int jumlah;
  final String? keterangan;
  final String metodeNama;
  final bool dariLaci;
  final RefDto user;
  final DateTime dicatatAt;
  final DateTime? dibatalkanAt;
  final String? alasanBatal;
  final bool bisaDibatalkan;

  const BiayaDto({
    required this.id,
    required this.tanggal,
    required this.kategori,
    this.lokasi,
    required this.jumlah,
    this.keterangan,
    required this.metodeNama,
    required this.dariLaci,
    required this.user,
    required this.dicatatAt,
    this.dibatalkanAt,
    this.alasanBatal,
    required this.bisaDibatalkan,
  });

  factory BiayaDto.fromJson(Map<String, dynamic> json) {
    final metode = Map<String, dynamic>.from(json['metode'] as Map);
    return BiayaDto(
      id: (json['id'] as num).toInt(),
      tanggal: (json['tanggal'] ?? '').toString(),
      kategori: RefDto.fromJson(
        Map<String, dynamic>.from(json['kategori'] as Map),
      ),
      lokasi: json['lokasi'] is Map
          ? LokasiDto.fromJson(
              Map<String, dynamic>.from(json['lokasi'] as Map),
            )
          : null,
      jumlah: (json['jumlah'] as num?)?.toInt() ?? 0,
      keterangan: json['keterangan']?.toString(),
      metodeNama: (metode['nama'] ?? 'Tunai').toString(),
      dariLaci: json['dari_laci'] == true,
      user: RefDto.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
      dicatatAt:
          DateTime.tryParse((json['dicatat_at'] ?? '').toString())?.toLocal() ??
              DateTime.now(),
      dibatalkanAt: json['dibatalkan_at'] != null
          ? DateTime.tryParse(json['dibatalkan_at'].toString())?.toLocal()
          : null,
      alasanBatal: json['alasan_batal']?.toString(),
      bisaDibatalkan: json['bisa_dibatalkan'] == true,
    );
  }

  CashExpenseRecord toDomain() => CashExpenseRecord(
        id: id,
        date: tanggal,
        categoryId: kategori.id.toString(),
        categoryName: kategori.nama,
        lokasiName: lokasi?.nama,
        amount: jumlah,
        description: keterangan ?? '',
        paymentMethodName: metodeNama,
        fromCashDrawer: dariLaci,
        userName: user.nama,
        recordedAt: dicatatAt,
        isCancelled: dibatalkanAt != null,
        cancelReason: alasanBatal,
        canCancel: bisaDibatalkan,
      );
}
