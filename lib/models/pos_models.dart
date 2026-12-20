import 'package:flutter/foundation.dart';

enum AppPage { pos, products, stock }

enum StockStatus { safe, low, empty }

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
  final bool isActive;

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
    this.isActive = true,
  });

  bool get isWeighted => saleType == SaleType.weight;

  StockStatus get stockStatus {
    if (stock <= 0) return StockStatus.empty;
    if (stock <= minStock) return StockStatus.low;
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
    bool? isActive,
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
      isActive: isActive ?? this.isActive,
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
  });

  bool get isWeighted => saleType == SaleType.weight;

  CartItem copyWith({
    String? name,
    String? category,
    String? image,
    SaleType? saleType,
    String? unit,
    int? price,
    double? qty,
    int? subtotal,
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
    );
  }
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
}

class CartTotals {
  final int subtotal;
  final int discountAmount;
  final int total;

  const CartTotals({
    required this.subtotal,
    required this.discountAmount,
    required this.total,
  });
}

class TransactionRecord {
  final String id;
  final DateTime timestamp;
  final String cashierName;
  final String shiftId;
  final String shiftLabel;
  final String customerName;
  final List<CartItem> items;
  final int subtotal;
  final int discountAmount;
  final int total;
  final PaymentMethod paymentMethod;
  final int paidAmount;
  final int changeAmount;
  final String reference;

  const TransactionRecord({
    required this.id,
    required this.timestamp,
    required this.cashierName,
    required this.shiftId,
    required this.shiftLabel,
    required this.customerName,
    required this.items,
    required this.subtotal,
    required this.discountAmount,
    required this.total,
    required this.paymentMethod,
    required this.paidAmount,
    required this.changeAmount,
    this.reference = '',
  });
}

class HeldOrder {
  final String id;
  final DateTime savedAt;
  final String customerName;
  final List<CartItem> items;
  final DiscountState discount;
  final int total;

  const HeldOrder({
    required this.id,
    required this.savedAt,
    required this.customerName,
    required this.items,
    required this.discount,
    required this.total,
  });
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
