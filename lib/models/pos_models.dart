import 'package:flutter/foundation.dart';

enum AppPage { pos, products, stock, warehouseRequests, warehouseStock, dailyReport }

enum UserRole {
  kasir('Kasir'),
  admin('Admin'),
  gudang('Gudang');

  final String label;
  const UserRole(this.label);

  bool get canAccessPos => this == UserRole.kasir || this == UserRole.admin;
  bool get isAdmin => this == UserRole.admin;
}

enum ConnectionStatus {
  online('Server Online'),
  loading('Memuat Data...'),
  offline('Offline / Gangguan'),
  sessionExpired('Sesi Berakhir');

  final String label;
  const ConnectionStatus(this.label);
}

enum TransactionSyncStatus {
  synced('Tersinkron'),
  pending('Antrean Offline'),
  syncing('Mengirim...'),
  failed('Gagal Sync');

  final String label;
  const TransactionSyncStatus(this.label);
}

class EmployeeUser {
  final String id;
  final String name;
  final String username;
  final String email;
  final String phone;
  final UserRole role;
  final String password;
  final String? roleName;
  final String? roleLocationType; // 'kios' | 'gudang' | null
  final String? boundLocationId;
  final String? boundLocationName;
  final String? boundLocationType; // 'kios' | 'gudang' | null (from user.lokasi.tipe)
  final List<String> permissions;

  const EmployeeUser({
    required this.id,
    required this.name,
    required this.username,
    required this.email,
    required this.phone,
    required this.role,
    required this.password,
    this.roleName,
    this.roleLocationType,
    this.boundLocationId,
    this.boundLocationName,
    this.boundLocationType,
    this.permissions = const [],
  });

  bool hasPermission(String code) =>
      role.isAdmin || permissions.contains(code);

  bool get canAccessPos =>
      permissions.isNotEmpty
          ? permissions.contains('penjualan.ritel')
          : role.canAccessPos;

  /// True when this user's role is tied to a specific location type (`kios` or `gudang`).
  bool get isBoundToLocation =>
      (roleLocationType != null && roleLocationType!.isNotEmpty) ||
      (boundLocationId != null && boundLocationId!.isNotEmpty);

  /// True when this user is bound to a Kios (`role.tipe_lokasi == 'kios'` or `lokasi.tipe == 'kios'`).
  bool get isBoundToKios =>
      roleLocationType == 'kios' ||
      (roleLocationType == null && boundLocationType == 'kios');

  /// True when this user is bound to a Gudang (`role.tipe_lokasi == 'gudang'` or `lokasi.tipe == 'gudang'`).
  bool get isBoundToGudang =>
      roleLocationType == 'gudang' ||
      (roleLocationType == null && boundLocationType == 'gudang');

  /// True when the role requires a location, but admin has not assigned `id_lokasi` yet.
  bool get isUnassignedLocation =>
      roleLocationType != null &&
      roleLocationType!.isNotEmpty &&
      (boundLocationId == null || boundLocationId!.isEmpty);

  bool get requiresOpenShift => isBoundToKios && !isUnassignedLocation;

  bool get isSuperAdmin {
    final rn = (roleName ?? '').trim().toLowerCase();
    return rn.contains('super admin') ||
        rn == 'super_admin' ||
        rn == 'superadmin';
  }

  EmployeeUser copyWith({
    String? name,
    String? email,
    String? phone,
    String? password,
    String? roleName,
    String? roleLocationType,
    String? boundLocationId,
    String? boundLocationName,
    String? boundLocationType,
    List<String>? permissions,
  }) {
    return EmployeeUser(
      id: id,
      name: name ?? this.name,
      username: username,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role,
      password: password ?? this.password,
      roleName: roleName ?? this.roleName,
      roleLocationType: roleLocationType ?? this.roleLocationType,
      boundLocationId: boundLocationId ?? this.boundLocationId,
      boundLocationName: boundLocationName ?? this.boundLocationName,
      boundLocationType: boundLocationType ?? this.boundLocationType,
      permissions: permissions ?? this.permissions,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'username': username,
        'email': email,
        'phone': phone,
        'role': role.name,
        'roleName': roleName,
        'roleLocationType': roleLocationType,
        'boundLocationId': boundLocationId,
        'boundLocationName': boundLocationName,
        'boundLocationType': boundLocationType,
        'permissions': permissions,
      };

  factory EmployeeUser.fromJson(Map<String, dynamic> json) {
    final roleStr = (json['role'] ?? 'kasir').toString();
    final role = UserRole.values.firstWhere(
      (r) => r.name == roleStr,
      orElse: () => UserRole.kasir,
    );
    return EmployeeUser(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '-').toString(),
      role: role,
      password: '',
      roleName: json['roleName']?.toString(),
      roleLocationType: json['roleLocationType']?.toString(),
      boundLocationId: json['boundLocationId']?.toString(),
      boundLocationName: json['boundLocationName']?.toString(),
      boundLocationType: json['boundLocationType']?.toString(),
      permissions: (json['permissions'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class RecentLoginAccount {
  final String identifier; // email or username used to log in
  final String name;
  final String roleLabel;
  final DateTime lastLoginAt;

  const RecentLoginAccount({
    required this.identifier,
    required this.name,
    required this.roleLabel,
    required this.lastLoginAt,
  });

  Map<String, dynamic> toJson() => {
        'identifier': identifier,
        'name': name,
        'roleLabel': roleLabel,
        'lastLoginAt': lastLoginAt.toIso8601String(),
      };

  factory RecentLoginAccount.fromJson(Map<String, dynamic> json) =>
      RecentLoginAccount(
        identifier: (json['identifier'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        roleLabel: (json['roleLabel'] ?? 'Kasir').toString(),
        lastLoginAt:
            DateTime.tryParse((json['lastLoginAt'] ?? '').toString()) ??
                DateTime.now(),
      );
}

class KiosLocation {
  final String id;
  final String code;
  final String name;
  final String address;
  final String phone;
  final bool isOpen;

  const KiosLocation({
    required this.id,
    required this.code,
    required this.name,
    required this.address,
    required this.phone,
    this.isOpen = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'address': address,
        'phone': phone,
        'isOpen': isOpen,
      };

  factory KiosLocation.fromJson(Map<String, dynamic> json) => KiosLocation(
        id: (json['id'] ?? '').toString(),
        code: (json['code'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        address: (json['address'] ?? '').toString(),
        phone: (json['phone'] ?? '').toString(),
        isOpen: json['isOpen'] != false,
      );
}

class Customer {
  final String id;
  final String name;
  final String phone;
  final String address;
  final String note;
  final bool isPendingSync;

  const Customer({
    required this.id,
    required this.name,
    this.phone = '',
    this.address = '',
    this.note = '',
    this.isPendingSync = false,
  });

  Customer copyWith({
    String? id,
    String? name,
    String? phone,
    String? address,
    String? note,
    bool? isPendingSync,
  }) {
    return Customer(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      note: note ?? this.note,
      isPendingSync: isPendingSync ?? this.isPendingSync,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'address': address,
        'note': note,
        'isPendingSync': isPendingSync,
      };

  factory Customer.fromJson(Map<String, dynamic> json) => Customer(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        phone: (json['phone'] ?? '').toString(),
        address: (json['address'] ?? '').toString(),
        note: (json['note'] ?? '').toString(),
        isPendingSync: json['isPendingSync'] == true,
      );
}

class PaymentMethodOption {
  final String id;
  final String code;
  final String name;
  final bool isCash;
  final bool isQris;
  final String accountNumber;
  final String accountHolder;
  final String description;

  const PaymentMethodOption({
    required this.id,
    required this.code,
    required this.name,
    this.isCash = false,
    this.isQris = false,
    this.accountNumber = '',
    this.accountHolder = '',
    this.description = '',
  });

  bool get hasAccountNumber => accountNumber.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'isCash': isCash,
        'isQris': isQris,
        'accountNumber': accountNumber,
        'accountHolder': accountHolder,
        'description': description,
      };

  factory PaymentMethodOption.fromJson(Map<String, dynamic> json) =>
      PaymentMethodOption(
        id: (json['id'] ?? '').toString(),
        code: (json['code'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        isCash: json['isCash'] == true,
        isQris: json['isQris'] == true,
        accountNumber: (json['accountNumber'] ?? '').toString(),
        accountHolder: (json['accountHolder'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
      );
}

enum StockStatus { safe, low, empty }

enum RequestStatus {
  pending('Menunggu'),
  shipped('Dikirim'),
  received('Diterima'),
  rejected('Ditolak'),
  cancelled('Dibatalkan');

  final String label;
  const RequestStatus(this.label);
}

enum OpnameReason {
  hitung('hitung', 'Selisih Hitung'),
  rusak('rusak', 'Barang Rusak'),
  hilang('hilang', 'Barang Hilang'),
  kadaluarsa('kadaluarsa', 'Kadaluarsa');

  final String apiValue;
  final String label;
  const OpnameReason(this.apiValue, this.label);

  static OpnameReason? fromApi(String? value) {
    if (value == null) return null;
    for (final r in values) {
      if (r.apiValue == value) return r;
    }
    return null;
  }
}

enum RequestPriority {
  urgent('Mendesak'),
  normal('Normal');

  final String label;
  const RequestPriority(this.label);
}

enum StockMutationType {
  restock('Restok / Masuk'),
  shrink('Susut / Keluar'),
  opname('Stok Opname'),
  sale('Penjualan Kasir');

  final String label;
  const StockMutationType(this.label);
}

enum SaleType { unit, weight }

enum DiscountMode { rp, pct }

enum ChargeTab {
  discount('Diskon'),
  tax('Tax'),
  service('Service');

  final String label;
  const ChargeTab(this.label);
}

enum PaymentMethod {
  tunai('Tunai', 'Tunai'),
  qris('QRIS', 'QRIS'),
  transfer('Transfer', 'Transfer / Debit');

  final String label;
  final String modalLabel;

  const PaymentMethod(this.label, this.modalLabel);
}

enum WeightInputMode { kg, gram, nominal }

class CategoryDef {
  final String id;
  final String label;

  const CategoryDef({required this.id, required this.label});
}

class ShiftInfo {
  final String id;
  final String name;
  final String period;
  final String shortLabel;
  final String fullLabel;
  final String hours;
  final String defaultCashier;

  const ShiftInfo({
    required this.id,
    required this.name,
    required this.period,
    required this.shortLabel,
    required this.fullLabel,
    required this.hours,
    required this.defaultCashier,
  });

  bool get isShift1 => id == 'shift-1';
}

class Product {
  final String id;
  final String sku;
  final String barcode;
  final String plu;
  final String name;
  final String category;
  final SaleType saleType;
  final String unit;
  final int price;
  final String image;
  final double stock;
  final double minStock;
  final double warehouseStock;
  final double warehouseMinStock;
  final String warehouseZone;
  final String warehouseRack;
  final bool isActive;
  final String satuanBesar;
  final String satuanKecil;
  final int jumlahPerSatuanBesar;
  final bool kadaluarsa;
  final int? hargaBeli;
  final int? hargaGrosir;
  final int weightUnitFactor;

  const Product({
    required this.id,
    required this.sku,
    required this.barcode,
    required this.plu,
    required this.name,
    required this.category,
    required this.saleType,
    required this.unit,
    required this.price,
    this.image = '',
    this.stock = 20,
    this.minStock = 5,
    this.warehouseStock = 60,
    this.warehouseMinStock = 15,
    this.warehouseZone = 'Rak Kering',
    this.warehouseRack = 'A-01',
    this.isActive = true,
    this.satuanBesar = 'dus',
    this.satuanKecil = 'pcs',
    this.jumlahPerSatuanBesar = 1,
    this.kadaluarsa = false,
    this.hargaBeli,
    this.hargaGrosir,
    this.weightUnitFactor = 1,
  });

  bool get isWeighted => saleType == SaleType.weight;

  StockStatus get stockStatus {
    if (stock <= 0) return StockStatus.empty;
    if (stock <= minStock) return StockStatus.low;
    return StockStatus.safe;
  }

  StockStatus get warehouseStatus {
    if (warehouseStock <= 0) return StockStatus.empty;
    if (warehouseStock <= warehouseMinStock) return StockStatus.low;
    return StockStatus.safe;
  }

  Product copyWith({
    String? sku,
    String? barcode,
    String? plu,
    String? name,
    String? category,
    SaleType? saleType,
    String? unit,
    int? price,
    String? image,
    double? stock,
    double? minStock,
    double? warehouseStock,
    double? warehouseMinStock,
    String? warehouseZone,
    String? warehouseRack,
    bool? isActive,
    String? satuanBesar,
    String? satuanKecil,
    int? jumlahPerSatuanBesar,
    bool? kadaluarsa,
    int? hargaBeli,
    int? hargaGrosir,
    int? weightUnitFactor,
  }) {
    return Product(
      id: id,
      sku: sku ?? this.sku,
      barcode: barcode ?? this.barcode,
      plu: plu ?? this.plu,
      name: name ?? this.name,
      category: category ?? this.category,
      saleType: saleType ?? this.saleType,
      unit: unit ?? this.unit,
      price: price ?? this.price,
      image: image ?? this.image,
      stock: stock ?? this.stock,
      minStock: minStock ?? this.minStock,
      warehouseStock: warehouseStock ?? this.warehouseStock,
      warehouseMinStock: warehouseMinStock ?? this.warehouseMinStock,
      warehouseZone: warehouseZone ?? this.warehouseZone,
      warehouseRack: warehouseRack ?? this.warehouseRack,
      isActive: isActive ?? this.isActive,
      satuanBesar: satuanBesar ?? this.satuanBesar,
      satuanKecil: satuanKecil ?? this.satuanKecil,
      jumlahPerSatuanBesar: jumlahPerSatuanBesar ?? this.jumlahPerSatuanBesar,
      kadaluarsa: kadaluarsa ?? this.kadaluarsa,
      hargaBeli: hargaBeli ?? this.hargaBeli,
      hargaGrosir: hargaGrosir ?? this.hargaGrosir,
      weightUnitFactor: weightUnitFactor ?? this.weightUnitFactor,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sku': sku,
        'barcode': barcode,
        'plu': plu,
        'name': name,
        'category': category,
        'saleType': saleType.name,
        'unit': unit,
        'price': price,
        'image': image,
        'stock': stock,
        'minStock': minStock,
        'warehouseStock': warehouseStock,
        'warehouseMinStock': warehouseMinStock,
        'warehouseZone': warehouseZone,
        'warehouseRack': warehouseRack,
        'isActive': isActive,
        'satuanBesar': satuanBesar,
        'satuanKecil': satuanKecil,
        'jumlahPerSatuanBesar': jumlahPerSatuanBesar,
        'kadaluarsa': kadaluarsa,
        'hargaBeli': hargaBeli,
        'hargaGrosir': hargaGrosir,
        'weightUnitFactor': weightUnitFactor,
      };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
        id: (json['id'] ?? '').toString(),
        sku: (json['sku'] ?? '').toString(),
        barcode: (json['barcode'] ?? '').toString(),
        plu: (json['plu'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        category: (json['category'] ?? 'sembako').toString(),
        saleType: json['saleType'] == 'weight' ? SaleType.weight : SaleType.unit,
        unit: (json['unit'] ?? 'pcs').toString(),
        price: (json['price'] as num?)?.toInt() ?? 0,
        image: (json['image'] ?? '').toString(),
        stock: (json['stock'] as num?)?.toDouble() ?? 0,
        minStock: (json['minStock'] as num?)?.toDouble() ?? 0,
        warehouseStock: (json['warehouseStock'] as num?)?.toDouble() ?? 0,
        warehouseMinStock: (json['warehouseMinStock'] as num?)?.toDouble() ?? 0,
        warehouseZone: (json['warehouseZone'] ?? 'Rak Kering').toString(),
        warehouseRack: (json['warehouseRack'] ?? 'A-01').toString(),
        isActive: json['isActive'] != false,
        satuanBesar: (json['satuanBesar'] ?? 'dus').toString(),
        satuanKecil: (json['satuanKecil'] ?? 'pcs').toString(),
        jumlahPerSatuanBesar:
            (json['jumlahPerSatuanBesar'] as num?)?.toInt() ?? 1,
        kadaluarsa: json['kadaluarsa'] == true,
        hargaBeli: (json['hargaBeli'] as num?)?.toInt(),
        hargaGrosir: (json['hargaGrosir'] as num?)?.toInt(),
        weightUnitFactor: (json['weightUnitFactor'] as num?)?.toInt() ?? 1,
      );
}

class WarehouseRequestItem {
  final String productId;
  final String productName;
  final String unit;
  final bool isWeighted;
  final double qty;
  final String satuan; // 'besar' | 'kecil'
  final double? deliveredQty;
  final String note;

  const WarehouseRequestItem({
    required this.productId,
    required this.productName,
    required this.unit,
    required this.isWeighted,
    required this.qty,
    this.satuan = 'kecil',
    this.deliveredQty,
    this.note = '',
  });

  int get apiQuantity =>
      isWeighted ? (qty * 1000).round().clamp(1, 100000) : qty.round().clamp(1, 100000);

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'productName': productName,
        'unit': unit,
        'isWeighted': isWeighted,
        'qty': qty,
        'satuan': satuan,
        'deliveredQty': deliveredQty,
        'note': note,
      };

  factory WarehouseRequestItem.fromJson(Map<String, dynamic> json) =>
      WarehouseRequestItem(
        productId: (json['productId'] ?? '').toString(),
        productName: (json['productName'] ?? '').toString(),
        unit: (json['unit'] ?? 'pcs').toString(),
        isWeighted: json['isWeighted'] == true,
        qty: (json['qty'] as num?)?.toDouble() ?? 1,
        satuan: (json['satuan'] ?? 'kecil').toString(),
        deliveredQty: (json['deliveredQty'] as num?)?.toDouble(),
        note: (json['note'] ?? '').toString(),
      );
}

class WarehouseRequest {
  final String id;
  final int? serverId;
  final String? ref;
  final DateTime createdAt;
  final String requestedBy;
  final RequestPriority priority;
  final RequestStatus status;
  final List<WarehouseRequestItem> items;
  final String note;
  final String? kiosId;
  final String? kiosName;
  final String? warehouseId;
  final String? warehouseName;
  final String? neededDate; // YYYY-MM-DD
  final String? reason;
  final String? mutasiNo;
  final bool isPendingSync;

  const WarehouseRequest({
    required this.id,
    this.serverId,
    this.ref,
    required this.createdAt,
    required this.requestedBy,
    required this.priority,
    required this.status,
    required this.items,
    this.note = '',
    this.kiosId,
    this.kiosName,
    this.warehouseId,
    this.warehouseName,
    this.neededDate,
    this.reason,
    this.mutasiNo,
    this.isPendingSync = false,
  });

  WarehouseRequest copyWith({
    String? id,
    int? serverId,
    RequestStatus? status,
    String? note,
    String? reason,
    String? mutasiNo,
    bool? isPendingSync,
  }) {
    return WarehouseRequest(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      ref: ref,
      createdAt: createdAt,
      requestedBy: requestedBy,
      priority: priority,
      status: status ?? this.status,
      items: items,
      note: note ?? this.note,
      kiosId: kiosId,
      kiosName: kiosName,
      warehouseId: warehouseId,
      warehouseName: warehouseName,
      neededDate: neededDate,
      reason: reason ?? this.reason,
      mutasiNo: mutasiNo ?? this.mutasiNo,
      isPendingSync: isPendingSync ?? this.isPendingSync,
    );
  }

  Map<String, dynamic> toPermintaanApiPayload() {
    final locInt = kiosId != null ? int.tryParse(kiosId!) : null;
    final whInt = warehouseId != null ? int.tryParse(warehouseId!) : null;
    return {
      'id_lokasi': ?locInt,
      'id_lokasi_gudang': ?whInt,
      if (ref != null && ref!.isNotEmpty) 'ref': ref,
      if (neededDate != null && neededDate!.isNotEmpty) 'dibutuhkan': neededDate,
      if (note.trim().isNotEmpty) 'catatan': note.trim(),
      'items': items
          .map(
            (item) => {
              'id_barang': int.tryParse(item.productId) ?? 0,
              'satuan': item.isWeighted ? 'kecil' : item.satuan,
              'jumlah': item.apiQuantity,
              if (item.note.trim().isNotEmpty) 'catatan': item.note.trim(),
            },
          )
          .toList(),
    };
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'serverId': serverId,
        'ref': ref,
        'createdAt': createdAt.toIso8601String(),
        'requestedBy': requestedBy,
        'priority': priority.name,
        'status': status.name,
        'items': items.map((e) => e.toJson()).toList(),
        'note': note,
        'kiosId': kiosId,
        'kiosName': kiosName,
        'warehouseId': warehouseId,
        'warehouseName': warehouseName,
        'neededDate': neededDate,
        'reason': reason,
        'mutasiNo': mutasiNo,
        'isPendingSync': isPendingSync,
      };

  factory WarehouseRequest.fromJson(Map<String, dynamic> json) {
    final pName = (json['priority'] ?? 'normal').toString();
    final sName = (json['status'] ?? 'pending').toString();
    return WarehouseRequest(
      id: (json['id'] ?? '').toString(),
      serverId: (json['serverId'] as num?)?.toInt(),
      ref: json['ref']?.toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      requestedBy: (json['requestedBy'] ?? '').toString(),
      priority: RequestPriority.values.firstWhere(
        (e) => e.name == pName,
        orElse: () => RequestPriority.normal,
      ),
      status: RequestStatus.values.firstWhere(
        (e) => e.name == sName,
        orElse: () => RequestStatus.pending,
      ),
      items: (json['items'] as List<dynamic>? ?? const [])
          .map(
            (e) => WarehouseRequestItem.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList(),
      note: (json['note'] ?? '').toString(),
      kiosId: json['kiosId']?.toString(),
      kiosName: json['kiosName']?.toString(),
      warehouseId: json['warehouseId']?.toString(),
      warehouseName: json['warehouseName']?.toString(),
      neededDate: json['neededDate']?.toString(),
      reason: json['reason']?.toString(),
      mutasiNo: json['mutasiNo']?.toString(),
      isPendingSync: json['isPendingSync'] == true,
    );
  }
}

class StockMutationLog {
  final String id;
  final DateTime timestamp;
  final String productId;
  final String productName;
  final String unit;
  final bool isWeighted;
  final StockMutationType type;
  final double delta;
  final double afterStock;
  final String note;

  const StockMutationLog({
    required this.id,
    required this.timestamp,
    required this.productId,
    required this.productName,
    required this.unit,
    required this.isWeighted,
    required this.type,
    required this.delta,
    required this.afterStock,
    required this.note,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'productId': productId,
        'productName': productName,
        'unit': unit,
        'isWeighted': isWeighted,
        'type': type.name,
        'delta': delta,
        'afterStock': afterStock,
        'note': note,
      };

  factory StockMutationLog.fromJson(Map<String, dynamic> json) {
    final typeName = (json['type'] ?? '').toString();
    final matchedType = StockMutationType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => StockMutationType.sale,
    );
    return StockMutationLog(
      id: (json['id'] ?? '').toString(),
      timestamp: DateTime.tryParse((json['timestamp'] ?? '').toString()) ??
          DateTime.now(),
      productId: (json['productId'] ?? '').toString(),
      productName: (json['productName'] ?? '').toString(),
      unit: (json['unit'] ?? 'pcs').toString(),
      isWeighted: json['isWeighted'] == true,
      type: matchedType,
      delta: (json['delta'] as num?)?.toDouble() ?? 0,
      afterStock: (json['afterStock'] as num?)?.toDouble() ?? 0,
      note: (json['note'] ?? '').toString(),
    );
  }
}

/// Persistent snapshot of the active POS cashier cart so an ongoing order survives
/// Windows shutdown, restart, or power loss.
class DraftCartSnapshot {
  final String? kiosId;
  final List<CartItem> items;
  final Customer? customer;
  final DiscountState discount;
  final DiscountState tax;
  final DiscountState service;
  final String note;
  final String? paymentMethodId;
  final DateTime savedAt;

  const DraftCartSnapshot({
    this.kiosId,
    this.items = const [],
    this.customer,
    this.discount = const DiscountState(),
    this.tax = const DiscountState(mode: DiscountMode.pct),
    this.service = const DiscountState(mode: DiscountMode.pct),
    this.note = '',
    this.paymentMethodId,
    required this.savedAt,
  });

  bool get isEmpty =>
      items.isEmpty &&
      customer == null &&
      discount.value == 0 &&
      tax.value == 0 &&
      service.value == 0 &&
      note.trim().isEmpty;

  Map<String, dynamic> toJson() => {
        'kiosId': kiosId,
        'items': items.map((e) => e.toJson()).toList(),
        'customer': customer?.toJson(),
        'discount': discount.toJson(),
        'tax': tax.toJson(),
        'service': service.toJson(),
        'note': note,
        'paymentMethodId': paymentMethodId,
        'savedAt': savedAt.toIso8601String(),
      };

  factory DraftCartSnapshot.fromJson(Map<String, dynamic> json) =>
      DraftCartSnapshot(
        kiosId: json['kiosId']?.toString(),
        items: (json['items'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map((e) => CartItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        customer: json['customer'] is Map
            ? Customer.fromJson(
                Map<String, dynamic>.from(json['customer'] as Map),
              )
            : null,
        discount: json['discount'] is Map
            ? DiscountState.fromJson(
                Map<String, dynamic>.from(json['discount'] as Map),
              )
            : const DiscountState(),
        tax: json['tax'] is Map
            ? DiscountState.fromJson(
                Map<String, dynamic>.from(json['tax'] as Map),
              )
            : const DiscountState(mode: DiscountMode.pct),
        service: json['service'] is Map
            ? DiscountState.fromJson(
                Map<String, dynamic>.from(json['service'] as Map),
              )
            : const DiscountState(mode: DiscountMode.pct),
        note: (json['note'] ?? '').toString(),
        paymentMethodId: json['paymentMethodId']?.toString(),
        savedAt: DateTime.tryParse((json['savedAt'] ?? '').toString()) ??
            DateTime.now(),
      );
}

class CartItem {
  final int? detailId;
  final String productId;
  final String name;
  final String category;
  final String image;
  final SaleType saleType;
  final String unit;
  final int price;
  final double qty;
  final int subtotal;
  final int weightUnitFactor;
  final int returnedApiQty;

  const CartItem({
    this.detailId,
    required this.productId,
    required this.name,
    required this.category,
    required this.image,
    required this.saleType,
    required this.unit,
    required this.price,
    required this.qty,
    required this.subtotal,
    this.weightUnitFactor = 1,
    this.returnedApiQty = 0,
  });

  bool get isWeighted => saleType == SaleType.weight;

  /// Integer quantity to send in `POST /penjualan` `items.*.jumlah`.
  /// Backend allows up to 1,000,000 grams (1 ton) for weighted items.
  int get apiQuantity {
    final raw = isWeighted ? (qty * weightUnitFactor).round() : qty.round();
    return raw.clamp(1, 1000000);
  }

  int get remainingReturnableApiQty =>
      (apiQuantity - returnedApiQty).clamp(0, 1000000);

  CartItem copyWith({
    int? detailId,
    String? name,
    String? category,
    String? image,
    SaleType? saleType,
    String? unit,
    int? price,
    double? qty,
    int? subtotal,
    int? weightUnitFactor,
    int? returnedApiQty,
  }) {
    return CartItem(
      detailId: detailId ?? this.detailId,
      productId: productId,
      name: name ?? this.name,
      category: category ?? this.category,
      image: image ?? this.image,
      saleType: saleType ?? this.saleType,
      unit: unit ?? this.unit,
      price: price ?? this.price,
      qty: qty ?? this.qty,
      subtotal: subtotal ?? this.subtotal,
      weightUnitFactor: weightUnitFactor ?? this.weightUnitFactor,
      returnedApiQty: returnedApiQty ?? this.returnedApiQty,
    );
  }

  Map<String, dynamic> toJson() => {
        'detailId': detailId,
        'productId': productId,
        'name': name,
        'category': category,
        'image': image,
        'saleType': saleType.name,
        'unit': unit,
        'price': price,
        'qty': qty,
        'subtotal': subtotal,
        'weightUnitFactor': weightUnitFactor,
        'returnedApiQty': returnedApiQty,
      };

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
        detailId: (json['detailId'] as num?)?.toInt(),
        productId: (json['productId'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        category: (json['category'] ?? 'sembako').toString(),
        image: (json['image'] ?? '').toString(),
        saleType: json['saleType'] == 'weight' ? SaleType.weight : SaleType.unit,
        unit: (json['unit'] ?? 'pcs').toString(),
        price: (json['price'] as num?)?.toInt() ?? 0,
        qty: (json['qty'] as num?)?.toDouble() ?? 1,
        subtotal: (json['subtotal'] as num?)?.toInt() ?? 0,
        weightUnitFactor: (json['weightUnitFactor'] as num?)?.toInt() ?? 1,
        returnedApiQty: (json['returnedApiQty'] as num?)?.toInt() ?? 0,
      );
}

class DiscountState {
  final bool enabled;
  final DiscountMode mode;
  final double value;

  const DiscountState({
    this.enabled = false,
    this.mode = DiscountMode.rp,
    this.value = 0,
  });

  DiscountState copyWith({
    bool? enabled,
    DiscountMode? mode,
    double? value,
  }) {
    return DiscountState(
      enabled: enabled ?? this.enabled,
      mode: mode ?? this.mode,
      value: value ?? this.value,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'mode': mode.name,
        'value': value,
      };

  factory DiscountState.fromJson(Map<String, dynamic> json) => DiscountState(
        enabled: json['enabled'] == true,
        mode: json['mode'] == 'pct' ? DiscountMode.pct : DiscountMode.rp,
        value: (json['value'] as num?)?.toDouble() ?? 0,
      );
}

class CartTotals {
  final int subtotal;
  final int discountAmount;
  final int serviceAmount;
  final int taxAmount;
  final int total;

  const CartTotals({
    required this.subtotal,
    required this.discountAmount,
    this.serviceAmount = 0,
    this.taxAmount = 0,
    required this.total,
  });
}

class TransactionRecord {
  final String id;
  final int? serverId;
  final String? localId;
  final TransactionSyncStatus syncStatus;
  final String? syncError;
  final int retryCount;
  final DateTime timestamp;
  final String kiosId;
  final String kiosName;
  final String cashierId;
  final String cashierName;
  final String? customerId;
  final String customerName;
  final String note;
  final List<CartItem> items;
  final int subtotal;
  final int discountAmount;
  final int total;
  final int totalReturned;
  final bool isCancelled;
  final String? cancelReason;
  final String paymentMethodId;
  final String paymentMethodName;
  final String paymentAccountNumber;
  final bool isCashPayment;
  final int paidAmount;
  final int changeAmount;
  final String reference;

  const TransactionRecord({
    required this.id,
    this.serverId,
    this.localId,
    this.syncStatus = TransactionSyncStatus.synced,
    this.syncError,
    this.retryCount = 0,
    required this.timestamp,
    this.kiosId = 'kios-1',
    this.kiosName = 'Kios Pasar Baru',
    this.cashierId = 'u-kasir',
    required this.cashierName,
    this.customerId,
    required this.customerName,
    this.note = '',
    required this.items,
    required this.subtotal,
    required this.discountAmount,
    required this.total,
    this.totalReturned = 0,
    this.isCancelled = false,
    this.cancelReason,
    this.paymentMethodId = 'pm-tunai',
    this.paymentMethodName = 'Tunai',
    this.paymentAccountNumber = '',
    this.isCashPayment = true,
    required this.paidAmount,
    required this.changeAmount,
    this.reference = '',
  });

  bool get isUnsynced => syncStatus != TransactionSyncStatus.synced;
  bool get isPendingOrSyncing =>
      syncStatus == TransactionSyncStatus.pending ||
      syncStatus == TransactionSyncStatus.syncing;

  TransactionRecord copyWith({
    String? id,
    int? serverId,
    String? localId,
    TransactionSyncStatus? syncStatus,
    String? syncError,
    bool clearSyncError = false,
    int? retryCount,
    DateTime? timestamp,
    String? customerId,
    String? customerName,
    List<CartItem>? items,
    int? subtotal,
    int? discountAmount,
    int? total,
    int? totalReturned,
    bool? isCancelled,
    String? cancelReason,
    int? paidAmount,
    int? changeAmount,
  }) {
    return TransactionRecord(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      localId: localId ?? this.localId,
      syncStatus: syncStatus ?? this.syncStatus,
      syncError: clearSyncError ? null : (syncError ?? this.syncError),
      retryCount: retryCount ?? this.retryCount,
      timestamp: timestamp ?? this.timestamp,
      kiosId: kiosId,
      kiosName: kiosName,
      cashierId: cashierId,
      cashierName: cashierName,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      note: note,
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      discountAmount: discountAmount ?? this.discountAmount,
      total: total ?? this.total,
      totalReturned: totalReturned ?? this.totalReturned,
      isCancelled: isCancelled ?? this.isCancelled,
      cancelReason: cancelReason ?? this.cancelReason,
      paymentMethodId: paymentMethodId,
      paymentMethodName: paymentMethodName,
      paymentAccountNumber: paymentAccountNumber,
      isCashPayment: isCashPayment,
      paidAmount: paidAmount ?? this.paidAmount,
      changeAmount: changeAmount ?? this.changeAmount,
      reference: reference,
    );
  }

  /// Builds the exact JSON payload required by `POST /api/v1/penjualan` (`tipe: "ritel"`).
  Map<String, dynamic> toPenjualanApiPayload() {
    final lokasiInt = int.tryParse(kiosId) ?? 0;
    final customerInt = customerId != null ? int.tryParse(customerId!) : null;
    final methodInt = int.tryParse(paymentMethodId) ?? 1;
    final effectivePaid = isCashPayment ? paidAmount : total;

    return {
      'tipe': 'ritel',
      'id_lokasi': lokasiInt,
      'id_customer': ?customerInt,
      if (discountAmount > 0) 'diskon': discountAmount,
      if (note.trim().isNotEmpty) 'catatan': note.trim(),
      'items': items
          .map(
            (item) => {
              'id_barang': int.tryParse(item.productId) ?? 0,
              'jumlah': item.apiQuantity,
            },
          )
          .toList(),
      'pembayaran': {
        'id_metode_pembayaran': methodInt,
        'uang_diterima': effectivePaid < 1 ? 1 : effectivePaid,
        if (reference.trim().isNotEmpty) 'catatan': reference.trim(),
      },
    };
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'serverId': serverId,
        'localId': localId,
        'syncStatus': syncStatus.name,
        'syncError': syncError,
        'retryCount': retryCount,
        'timestamp': timestamp.toIso8601String(),
        'kiosId': kiosId,
        'kiosName': kiosName,
        'cashierId': cashierId,
        'cashierName': cashierName,
        'customerId': customerId,
        'customerName': customerName,
        'note': note,
        'items': items.map((e) => e.toJson()).toList(),
        'subtotal': subtotal,
        'discountAmount': discountAmount,
        'total': total,
        'totalReturned': totalReturned,
        'isCancelled': isCancelled,
        'cancelReason': cancelReason,
        'paymentMethodId': paymentMethodId,
        'paymentMethodName': paymentMethodName,
        'paymentAccountNumber': paymentAccountNumber,
        'isCashPayment': isCashPayment,
        'paidAmount': paidAmount,
        'changeAmount': changeAmount,
        'reference': reference,
      };

  factory TransactionRecord.fromJson(Map<String, dynamic> json) {
    final statusName = (json['syncStatus'] ?? 'synced').toString();
    final status = TransactionSyncStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => TransactionSyncStatus.synced,
    );
    return TransactionRecord(
      id: (json['id'] ?? '').toString(),
      serverId: (json['serverId'] as num?)?.toInt(),
      localId: json['localId']?.toString(),
      syncStatus: status,
      syncError: json['syncError']?.toString(),
      retryCount: (json['retryCount'] as num?)?.toInt() ?? 0,
      timestamp: DateTime.tryParse((json['timestamp'] ?? '').toString()) ??
          DateTime.now(),
      kiosId: (json['kiosId'] ?? '').toString(),
      kiosName: (json['kiosName'] ?? '').toString(),
      cashierId: (json['cashierId'] ?? '').toString(),
      cashierName: (json['cashierName'] ?? '').toString(),
      customerId: json['customerId']?.toString(),
      customerName: (json['customerName'] ?? 'Pelanggan Umum').toString(),
      note: (json['note'] ?? '').toString(),
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((e) => CartItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      subtotal: (json['subtotal'] as num?)?.toInt() ?? 0,
      discountAmount: (json['discountAmount'] as num?)?.toInt() ?? 0,
      total: (json['total'] as num?)?.toInt() ?? 0,
      totalReturned: (json['totalReturned'] as num?)?.toInt() ?? 0,
      isCancelled: json['isCancelled'] == true,
      cancelReason: json['cancelReason']?.toString(),
      paymentMethodId: (json['paymentMethodId'] ?? '1').toString(),
      paymentMethodName: (json['paymentMethodName'] ?? 'Tunai').toString(),
      paymentAccountNumber: (json['paymentAccountNumber'] ?? '').toString(),
      isCashPayment: json['isCashPayment'] != false,
      paidAmount: (json['paidAmount'] as num?)?.toInt() ?? 0,
      changeAmount: (json['changeAmount'] as num?)?.toInt() ?? 0,
      reference: (json['reference'] ?? '').toString(),
    );
  }
}

class HeldOrder {
  final String id;
  final DateTime savedAt;
  final String kiosId;
  final String? customerId;
  final String customerName;
  final String note;
  final List<CartItem> items;
  final DiscountState discount;
  final int total;

  const HeldOrder({
    required this.id,
    required this.savedAt,
    this.kiosId = 'kios-1',
    this.customerId,
    required this.customerName,
    this.note = '',
    required this.items,
    required this.discount,
    required this.total,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'savedAt': savedAt.toIso8601String(),
        'kiosId': kiosId,
        'customerId': customerId,
        'customerName': customerName,
        'note': note,
        'items': items.map((e) => e.toJson()).toList(),
        'discount': discount.toJson(),
        'total': total,
      };

  factory HeldOrder.fromJson(Map<String, dynamic> json) => HeldOrder(
        id: (json['id'] ?? '').toString(),
        savedAt: DateTime.tryParse((json['savedAt'] ?? '').toString()) ??
            DateTime.now(),
        kiosId: (json['kiosId'] ?? '').toString(),
        customerId: json['customerId']?.toString(),
        customerName: (json['customerName'] ?? 'Pelanggan Umum').toString(),
        note: (json['note'] ?? '').toString(),
        items: (json['items'] as List<dynamic>? ?? const [])
            .map((e) => CartItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        discount: json['discount'] is Map
            ? DiscountState.fromJson(
                Map<String, dynamic>.from(json['discount'] as Map),
              )
            : const DiscountState(),
        total: (json['total'] as num?)?.toInt() ?? 0,
      );
}

class PendingCustomerMutation {
  final String localId;
  final String name;
  final String phone;
  final String address;
  final DateTime createdAt;

  const PendingCustomerMutation({
    required this.localId,
    required this.name,
    this.phone = '',
    this.address = '',
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'localId': localId,
        'name': name,
        'phone': phone,
        'address': address,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PendingCustomerMutation.fromJson(Map<String, dynamic> json) =>
      PendingCustomerMutation(
        localId: (json['localId'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        phone: (json['phone'] ?? '').toString(),
        address: (json['address'] ?? '').toString(),
        createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
            DateTime.now(),
      );
}

class PosToastMessage {
  final int id;
  final String message;
  final bool isError;
  final String? actionLabel;
  final VoidCallback? onAction;

  const PosToastMessage({
    required this.id,
    required this.message,
    this.isError = false,
    this.actionLabel,
    this.onAction,
  });
}

class BarcodeMatchResult {
  final Product product;
  final double qty;
  final int? subtotalOverride;

  const BarcodeMatchResult({
    required this.product,
    required this.qty,
    this.subtotalOverride,
  });
}

class WarehouseLocation {
  final String id;
  final String name;
  final String address;

  const WarehouseLocation({
    required this.id,
    required this.name,
    this.address = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'address': address,
      };

  factory WarehouseLocation.fromJson(Map<String, dynamic> json) =>
      WarehouseLocation(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        address: (json['address'] ?? '').toString(),
      );
}

class ShiftMethodRecap {
  final String methodName;
  final String jenis;
  final int cashIn;
  final int cashOut;

  const ShiftMethodRecap({
    required this.methodName,
    required this.jenis,
    required this.cashIn,
    required this.cashOut,
  });
}

class ShiftRecap {
  final List<ShiftMethodRecap> perMethod;
  final int transactionCount;
  final int cashIn;
  final int cashOut;
  final int cashExpenses;
  final int expectedCash;

  const ShiftRecap({
    required this.perMethod,
    required this.transactionCount,
    required this.cashIn,
    required this.cashOut,
    required this.cashExpenses,
    required this.expectedCash,
  });
}

class ShiftRecord {
  final int id;
  final String userId;
  final String userName;
  final String lokasiId;
  final String lokasiName;
  final DateTime openedAt;
  final int openingCash;
  final DateTime? closedAt;
  final String? closedByName;
  final int? expectedCash;
  final int? actualCash;
  final int? difference;
  final String? note;
  final ShiftRecap? recap;

  const ShiftRecord({
    required this.id,
    required this.userId,
    required this.userName,
    required this.lokasiId,
    required this.lokasiName,
    required this.openedAt,
    required this.openingCash,
    this.closedAt,
    this.closedByName,
    this.expectedCash,
    this.actualCash,
    this.difference,
    this.note,
    this.recap,
  });

  bool get isOpen => closedAt == null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'userName': userName,
        'lokasiId': lokasiId,
        'lokasiName': lokasiName,
        'openedAt': openedAt.toIso8601String(),
        'openingCash': openingCash,
        'closedAt': closedAt?.toIso8601String(),
        'closedByName': closedByName,
        'expectedCash': expectedCash,
        'actualCash': actualCash,
        'difference': difference,
        'note': note,
      };

  factory ShiftRecord.fromJson(Map<String, dynamic> json) => ShiftRecord(
        id: (json['id'] as num).toInt(),
        userId: (json['userId'] ?? '').toString(),
        userName: (json['userName'] ?? '').toString(),
        lokasiId: (json['lokasiId'] ?? '').toString(),
        lokasiName: (json['lokasiName'] ?? '').toString(),
        openedAt: DateTime.tryParse((json['openedAt'] ?? '').toString()) ??
            DateTime.now(),
        openingCash: (json['openingCash'] as num?)?.toInt() ?? 0,
        closedAt: json['closedAt'] != null
            ? DateTime.tryParse(json['closedAt'].toString())
            : null,
        closedByName: json['closedByName']?.toString(),
        expectedCash: (json['expectedCash'] as num?)?.toInt(),
        actualCash: (json['actualCash'] as num?)?.toInt(),
        difference: (json['difference'] as num?)?.toInt(),
        note: json['note']?.toString(),
      );
}

class OpnameBatchItem {
  final int barangId;
  final String barcode;
  final String barangName;
  final String satuanKecil;
  final bool isWeighted;
  final String? expiryDate; // YYYY-MM-DD or null
  final bool isExpired;
  final int systemStock; // in small units (or grams for weighted)

  const OpnameBatchItem({
    required this.barangId,
    required this.barcode,
    required this.barangName,
    required this.satuanKecil,
    required this.isWeighted,
    this.expiryDate,
    this.isExpired = false,
    required this.systemStock,
  });
}

class OpnameDetailRecord {
  final String barangName;
  final String satuanKecil;
  final bool isWeighted;
  final String? expiryDate;
  final int systemStock;
  final int physicalStock;
  final int diff;
  final OpnameReason? reason;
  final int valueImpact;

  const OpnameDetailRecord({
    required this.barangName,
    required this.satuanKecil,
    required this.isWeighted,
    this.expiryDate,
    required this.systemStock,
    required this.physicalStock,
    required this.diff,
    this.reason,
    required this.valueImpact,
  });

  Map<String, dynamic> toJson() => {
        'barangName': barangName,
        'satuanKecil': satuanKecil,
        'isWeighted': isWeighted,
        'expiryDate': expiryDate,
        'systemStock': systemStock,
        'physicalStock': physicalStock,
        'diff': diff,
        'reason': reason?.apiValue,
        'valueImpact': valueImpact,
      };

  factory OpnameDetailRecord.fromJson(Map<String, dynamic> json) =>
      OpnameDetailRecord(
        barangName: (json['barangName'] ?? '').toString(),
        satuanKecil: (json['satuanKecil'] ?? 'pcs').toString(),
        isWeighted: json['isWeighted'] == true,
        expiryDate: json['expiryDate']?.toString(),
        systemStock: (json['systemStock'] as num?)?.toInt() ?? 0,
        physicalStock: (json['physicalStock'] as num?)?.toInt() ?? 0,
        diff: (json['diff'] as num?)?.toInt() ?? 0,
        reason: OpnameReason.fromApi(json['reason']?.toString()),
        valueImpact: (json['valueImpact'] as num?)?.toInt() ?? 0,
      );
}

class OpnameRecord {
  final int id;
  final String noOpname;
  final DateTime date;
  final String lokasiName;
  final String userName;
  final String note;
  final int valueDiff;
  final List<OpnameDetailRecord> details;

  const OpnameRecord({
    required this.id,
    required this.noOpname,
    required this.date,
    required this.lokasiName,
    required this.userName,
    this.note = '',
    required this.valueDiff,
    this.details = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'noOpname': noOpname,
        'date': date.toIso8601String(),
        'lokasiName': lokasiName,
        'userName': userName,
        'note': note,
        'valueDiff': valueDiff,
        'details': details.map((e) => e.toJson()).toList(),
      };

  factory OpnameRecord.fromJson(Map<String, dynamic> json) => OpnameRecord(
        id: (json['id'] as num?)?.toInt() ?? 0,
        noOpname: (json['noOpname'] ?? '').toString(),
        date:
            DateTime.tryParse((json['date'] ?? '').toString()) ?? DateTime.now(),
        lokasiName: (json['lokasiName'] ?? '').toString(),
        userName: (json['userName'] ?? '').toString(),
        note: (json['note'] ?? '').toString(),
        valueDiff: (json['valueDiff'] as num?)?.toInt() ?? 0,
        details: (json['details'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map(
              (e) => OpnameDetailRecord.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(),
      );
}

class ExpenseCategory {
  final String id;
  final String name;
  final bool active;

  const ExpenseCategory({
    required this.id,
    required this.name,
    this.active = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'active': active,
      };

  factory ExpenseCategory.fromJson(Map<String, dynamic> json) =>
      ExpenseCategory(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        active: json['active'] != false,
      );
}

class CashExpenseRecord {
  final int id;
  final String date; // YYYY-MM-DD
  final String categoryId;
  final String categoryName;
  final String? lokasiName;
  final int amount;
  final String description;
  final String paymentMethodName;
  final bool fromCashDrawer;
  final String userName;
  final DateTime recordedAt;
  final bool isCancelled;
  final String? cancelReason;
  final bool canCancel;

  const CashExpenseRecord({
    required this.id,
    required this.date,
    required this.categoryId,
    required this.categoryName,
    this.lokasiName,
    required this.amount,
    this.description = '',
    required this.paymentMethodName,
    this.fromCashDrawer = true,
    required this.userName,
    required this.recordedAt,
    this.isCancelled = false,
    this.cancelReason,
    this.canCancel = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'categoryId': categoryId,
        'categoryName': categoryName,
        'lokasiName': lokasiName,
        'amount': amount,
        'description': description,
        'paymentMethodName': paymentMethodName,
        'fromCashDrawer': fromCashDrawer,
        'userName': userName,
        'recordedAt': recordedAt.toIso8601String(),
        'isCancelled': isCancelled,
        'cancelReason': cancelReason,
        'canCancel': canCancel,
      };

  factory CashExpenseRecord.fromJson(Map<String, dynamic> json) =>
      CashExpenseRecord(
        id: (json['id'] as num?)?.toInt() ?? 0,
        date: (json['date'] ?? '').toString(),
        categoryId: (json['categoryId'] ?? '').toString(),
        categoryName: (json['categoryName'] ?? '').toString(),
        lokasiName: json['lokasiName']?.toString(),
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        description: (json['description'] ?? '').toString(),
        paymentMethodName: (json['paymentMethodName'] ?? 'Tunai').toString(),
        fromCashDrawer: json['fromCashDrawer'] != false,
        userName: (json['userName'] ?? '').toString(),
        recordedAt: DateTime.tryParse((json['recordedAt'] ?? '').toString()) ??
            DateTime.now(),
        isCancelled: json['isCancelled'] == true,
        cancelReason: json['cancelReason']?.toString(),
        canCancel: json['canCancel'] != false,
      );
}

// ==================== PRINTER SETTINGS (macOS & Windows) ====================

enum PrinterConnectionMode {
  systemDriver('Printer Sistem (USB / Driver OS)'),
  networkEscPos('Printer Thermal LAN / IP (ESC/POS)');

  final String label;
  const PrinterConnectionMode(this.label);
}

enum ReceiptPaperSize {
  mm58('58 mm', 'Thermal 58mm (32 karakter)', 58, 32),
  mm80('80 mm', 'Thermal 80mm (48 karakter)', 80, 48),
  a4('A4', 'Kertas A4 / Struk Besar', 210, 64);

  final String shortLabel;
  final String description;
  final double widthMm;
  final int charsPerLine;

  const ReceiptPaperSize(
    this.shortLabel,
    this.description,
    this.widthMm,
    this.charsPerLine,
  );
}

class SystemPrinterInfo {
  final String url;
  final String name;
  final String? model;
  final String? location;
  final bool isDefault;
  final bool isAvailable;

  const SystemPrinterInfo({
    required this.url,
    required this.name,
    this.model,
    this.location,
    this.isDefault = false,
    this.isAvailable = true,
  });
}

class PrinterSettings {
  final PrinterConnectionMode connectionMode;
  final String? receiptPrinterUrl;
  final String? receiptPrinterName;
  final String? reportPrinterUrl;
  final String? reportPrinterName;
  final String networkHost;
  final int networkPort;
  final ReceiptPaperSize paperSize;
  final bool directPrint;
  final bool autoPrintOnCheckout;
  final bool openCashDrawer;
  final bool autoCutPaper;
  final int copies;
  final String headerSubtitle;
  final String footerLine1;
  final String footerLine2;

  const PrinterSettings({
    this.connectionMode = PrinterConnectionMode.systemDriver,
    this.receiptPrinterUrl,
    this.receiptPrinterName,
    this.reportPrinterUrl,
    this.reportPrinterName,
    this.networkHost = '',
    this.networkPort = 9100,
    this.paperSize = ReceiptPaperSize.mm80,
    this.directPrint = true,
    this.autoPrintOnCheckout = false,
    this.openCashDrawer = false,
    this.autoCutPaper = true,
    this.copies = 1,
    this.headerSubtitle = 'Retail Sembako & Sayur Segar',
    this.footerLine1 = 'Terima kasih sudah berbelanja!',
    this.footerLine2 = 'Sayur segar setiap hari',
  });

  bool get hasReceiptPrinterConfigured {
    if (connectionMode == PrinterConnectionMode.networkEscPos) {
      return networkHost.trim().isNotEmpty && networkPort > 0;
    }
    return receiptPrinterUrl != null && receiptPrinterUrl!.trim().isNotEmpty;
  }

  String get activeReceiptPrinterLabel {
    if (connectionMode == PrinterConnectionMode.networkEscPos) {
      if (networkHost.trim().isEmpty) return 'LAN ESC/POS (Belum diatur)';
      return 'LAN ${networkHost.trim()}:$networkPort';
    }
    if (receiptPrinterName != null && receiptPrinterName!.trim().isNotEmpty) {
      return receiptPrinterName!.trim();
    }
    return 'Dialog Cetak OS';
  }

  PrinterSettings copyWith({
    PrinterConnectionMode? connectionMode,
    String? receiptPrinterUrl,
    bool clearReceiptPrinter = false,
    String? receiptPrinterName,
    String? reportPrinterUrl,
    bool clearReportPrinter = false,
    String? reportPrinterName,
    String? networkHost,
    int? networkPort,
    ReceiptPaperSize? paperSize,
    bool? directPrint,
    bool? autoPrintOnCheckout,
    bool? openCashDrawer,
    bool? autoCutPaper,
    int? copies,
    String? headerSubtitle,
    String? footerLine1,
    String? footerLine2,
  }) {
    return PrinterSettings(
      connectionMode: connectionMode ?? this.connectionMode,
      receiptPrinterUrl: clearReceiptPrinter
          ? null
          : (receiptPrinterUrl ?? this.receiptPrinterUrl),
      receiptPrinterName: clearReceiptPrinter
          ? null
          : (receiptPrinterName ?? this.receiptPrinterName),
      reportPrinterUrl: clearReportPrinter
          ? null
          : (reportPrinterUrl ?? this.reportPrinterUrl),
      reportPrinterName: clearReportPrinter
          ? null
          : (reportPrinterName ?? this.reportPrinterName),
      networkHost: networkHost ?? this.networkHost,
      networkPort: networkPort ?? this.networkPort,
      paperSize: paperSize ?? this.paperSize,
      directPrint: directPrint ?? this.directPrint,
      autoPrintOnCheckout: autoPrintOnCheckout ?? this.autoPrintOnCheckout,
      openCashDrawer: openCashDrawer ?? this.openCashDrawer,
      autoCutPaper: autoCutPaper ?? this.autoCutPaper,
      copies: (copies ?? this.copies).clamp(1, 3),
      headerSubtitle: headerSubtitle ?? this.headerSubtitle,
      footerLine1: footerLine1 ?? this.footerLine1,
      footerLine2: footerLine2 ?? this.footerLine2,
    );
  }

  Map<String, dynamic> toJson() => {
        'connectionMode': connectionMode.name,
        'receiptPrinterUrl': receiptPrinterUrl,
        'receiptPrinterName': receiptPrinterName,
        'reportPrinterUrl': reportPrinterUrl,
        'reportPrinterName': reportPrinterName,
        'networkHost': networkHost,
        'networkPort': networkPort,
        'paperSize': paperSize.name,
        'directPrint': directPrint,
        'autoPrintOnCheckout': autoPrintOnCheckout,
        'openCashDrawer': openCashDrawer,
        'autoCutPaper': autoCutPaper,
        'copies': copies,
        'headerSubtitle': headerSubtitle,
        'footerLine1': footerLine1,
        'footerLine2': footerLine2,
      };

  factory PrinterSettings.fromJson(Map<String, dynamic> json) {
    final modeStr = (json['connectionMode'] ?? 'systemDriver').toString();
    final mode = PrinterConnectionMode.values.firstWhere(
      (m) => m.name == modeStr,
      orElse: () => PrinterConnectionMode.systemDriver,
    );
    final paperStr = (json['paperSize'] ?? 'mm80').toString();
    final paper = ReceiptPaperSize.values.firstWhere(
      (p) => p.name == paperStr,
      orElse: () => ReceiptPaperSize.mm80,
    );
    final rawPort = (json['networkPort'] as num?)?.toInt() ?? 9100;
    final rawCopies = (json['copies'] as num?)?.toInt() ?? 1;
    return PrinterSettings(
      connectionMode: mode,
      receiptPrinterUrl: json['receiptPrinterUrl']?.toString(),
      receiptPrinterName: json['receiptPrinterName']?.toString(),
      reportPrinterUrl: json['reportPrinterUrl']?.toString(),
      reportPrinterName: json['reportPrinterName']?.toString(),
      networkHost: (json['networkHost'] ?? '').toString(),
      networkPort: rawPort.clamp(1, 65535),
      paperSize: paper,
      directPrint: json['directPrint'] != false,
      autoPrintOnCheckout: json['autoPrintOnCheckout'] == true,
      openCashDrawer: json['openCashDrawer'] == true,
      autoCutPaper: json['autoCutPaper'] != false,
      copies: rawCopies.clamp(1, 3),
      headerSubtitle: (json['headerSubtitle'] ?? 'Retail Sembako & Sayur Segar')
          .toString(),
      footerLine1:
          (json['footerLine1'] ?? 'Terima kasih sudah berbelanja!').toString(),
      footerLine2:
          (json['footerLine2'] ?? 'Sayur segar setiap hari').toString(),
    );
  }
}
