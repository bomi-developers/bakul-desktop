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
    this.permissions = const [],
  });

  bool hasPermission(String code) =>
      role.isAdmin || permissions.contains(code);

  bool get canAccessPos =>
      permissions.isNotEmpty
          ? permissions.contains('penjualan.ritel')
          : role.canAccessPos;

  EmployeeUser copyWith({
    String? name,
    String? email,
    String? phone,
    String? password,
    String? roleName,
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
      permissions: (json['permissions'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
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
  received('Diterima');

  final String label;
  const RequestStatus(this.label);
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

  const WarehouseRequestItem({
    required this.productId,
    required this.productName,
    required this.unit,
    required this.isWeighted,
    required this.qty,
  });
}

class WarehouseRequest {
  final String id;
  final DateTime createdAt;
  final String requestedBy;
  final RequestPriority priority;
  final RequestStatus status;
  final List<WarehouseRequestItem> items;
  final String note;

  const WarehouseRequest({
    required this.id,
    required this.createdAt,
    required this.requestedBy,
    required this.priority,
    required this.status,
    required this.items,
    this.note = '',
  });

  WarehouseRequest copyWith({
    RequestStatus? status,
    String? note,
  }) {
    return WarehouseRequest(
      id: id,
      createdAt: createdAt,
      requestedBy: requestedBy,
      priority: priority,
      status: status ?? this.status,
      items: items,
      note: note ?? this.note,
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
}

class CartItem {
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

  const CartItem({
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
  });

  bool get isWeighted => saleType == SaleType.weight;

  /// Integer quantity to send in `POST /penjualan` `items.*.jumlah`.
  int get apiQuantity {
    final raw = isWeighted ? (qty * weightUnitFactor).round() : qty.round();
    return raw.clamp(1, 100000);
  }

  CartItem copyWith({
    String? name,
    String? category,
    String? image,
    SaleType? saleType,
    String? unit,
    int? price,
    double? qty,
    int? subtotal,
    int? weightUnitFactor,
  }) {
    return CartItem(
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
    );
  }

  Map<String, dynamic> toJson() => {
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
      };

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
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
