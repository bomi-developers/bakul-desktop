import '../models/pos_models.dart';

const Map<String, ShiftInfo> kShifts = {
  'shift-1': ShiftInfo(
    id: 'shift-1',
    name: 'Shift 1',
    period: 'Pagi',
    shortLabel: 'Shift 1 • Pagi',
    fullLabel: 'Shift 1 (Pagi)',
    hours: '06:00–14:00',
    defaultCashier: 'Rina Wijaya',
  ),
  'shift-2': ShiftInfo(
    id: 'shift-2',
    name: 'Shift 2',
    period: 'Sore',
    shortLabel: 'Shift 2 • Sore',
    fullLabel: 'Shift 2 (Sore)',
    hours: '14:00–22:00',
    defaultCashier: 'Andi Pratama',
  ),
};

const List<CategoryDef> kCategories = [
  CategoryDef(id: 'all', label: 'Semua'),
  CategoryDef(id: 'sayur', label: 'Sayur Segar'),
  CategoryDef(id: 'buah-umbi', label: 'Buah & Umbi'),
  CategoryDef(id: 'lauk', label: 'Lauk & Segar'),
  CategoryDef(id: 'sembako', label: 'Sembako & Retail'),
  CategoryDef(id: 'minuman', label: 'Minuman & Lainnya'),
];

String categoryLabelById(String id) {
  for (final cat in kCategories) {
    if (cat.id == id) return cat.label;
  }
  return 'Lainnya';
}

const List<Product> kDefaultProducts = [
  // Sayur Segar
  Product(id: 'p-bayam', sku: 'SYR-001', barcode: '899100100001', plu: '00001', name: 'Bayam Hijau Segar', category: 'sayur', saleType: SaleType.unit, unit: 'ikat', price: 3500, stock: 24, minStock: 8),
  Product(id: 'p-kangkung', sku: 'SYR-002', barcode: '899100100002', plu: '00002', name: 'Kangkung Akar', category: 'sayur', saleType: SaleType.unit, unit: 'ikat', price: 3000, stock: 18, minStock: 6),
  Product(id: 'p-sawi', sku: 'SYR-003', barcode: '899100100003', plu: '00003', name: 'Sawi Hijau / Caisim', category: 'sayur', saleType: SaleType.unit, unit: 'ikat', price: 4000, stock: 5, minStock: 6),
  Product(id: 'p-tomat', sku: 'SYR-004', barcode: '899100100004', plu: '00004', name: 'Tomat Merah Segar', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 14000, stock: 12.5, minStock: 4),
  Product(id: 'p-cabai-rawit', sku: 'SYR-005', barcode: '899100100005', plu: '00005', name: 'Cabai Rawit Merah', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 56000, stock: 2.2, minStock: 3),
  Product(id: 'p-cabai-keriting', sku: 'SYR-006', barcode: '899100100006', plu: '00006', name: 'Cabai Merah Keriting', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 44000, stock: 6.5, minStock: 2.5),
  Product(id: 'p-brokoli', sku: 'SYR-007', barcode: '899100100007', plu: '00007', name: 'Brokoli Segar', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 28000, stock: 0, minStock: 2),
  Product(id: 'p-kol', sku: 'SYR-008', barcode: '899100100008', plu: '00008', name: 'Kol / Kubis Putih', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 10000, stock: 15, minStock: 4),
  Product(id: 'p-buncis', sku: 'SYR-009', barcode: '899100100009', plu: '00009', name: 'Buncis Baby', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 18000, stock: 8.5, minStock: 3),
  Product(id: 'p-timun', sku: 'SYR-010', barcode: '899100100010', plu: '00010', name: 'Mentimun Hijau', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 11000, stock: 14, minStock: 4),

  // Buah & Umbi
  Product(id: 'p-wortel', sku: 'BUM-001', barcode: '899100100011', plu: '00011', name: 'Wortel Brastagi', category: 'buah-umbi', saleType: SaleType.weight, unit: 'kg', price: 16000, stock: 16, minStock: 5),
  Product(id: 'p-kentang', sku: 'BUM-002', barcode: '899100100012', plu: '00012', name: 'Kentang Dieng', category: 'buah-umbi', saleType: SaleType.weight, unit: 'kg', price: 19000, stock: 22, minStock: 6),
  Product(id: 'p-bamer', sku: 'BUM-003', barcode: '899100100013', plu: '00013', name: 'Bawang Merah Brebes', category: 'buah-umbi', saleType: SaleType.weight, unit: 'kg', price: 38000, stock: 3.5, minStock: 4),
  Product(id: 'p-baput', sku: 'BUM-004', barcode: '899100100014', plu: '00014', name: 'Bawang Putih Kating', category: 'buah-umbi', saleType: SaleType.weight, unit: 'kg', price: 42000, stock: 9, minStock: 3),
  Product(id: 'p-jeruk', sku: 'BUM-005', barcode: '899100100015', plu: '00015', name: 'Jeruk Peras Manis', category: 'buah-umbi', saleType: SaleType.weight, unit: 'kg', price: 22000, stock: 11, minStock: 4),
  Product(id: 'p-pisang', sku: 'BUM-006', barcode: '899100100016', plu: '00016', name: 'Pisang Cavendish', category: 'buah-umbi', saleType: SaleType.unit, unit: 'sisir', price: 24000, stock: 10, minStock: 3),

  // Lauk & Segar
  Product(id: 'p-telur', sku: 'LUK-001', barcode: '899100100017', plu: '00017', name: 'Telur Ayam Negeri', category: 'lauk', saleType: SaleType.weight, unit: 'kg', price: 29000, stock: 28, minStock: 8),
  Product(id: 'p-tempe', sku: 'LUK-002', barcode: '899100100018', plu: '00018', name: 'Tempe Mendoan / Papan', category: 'lauk', saleType: SaleType.unit, unit: 'papan', price: 6000, stock: 20, minStock: 6),
  Product(id: 'p-tahu', sku: 'LUK-003', barcode: '899100100019', plu: '00019', name: 'Tahu Putih Segar (isi 10)', category: 'lauk', saleType: SaleType.unit, unit: 'bungkus', price: 8000, stock: 15, minStock: 5),
  Product(id: 'p-ayam', sku: 'LUK-004', barcode: '899100100020', plu: '00020', name: 'Daging Ayam Potong', category: 'lauk', saleType: SaleType.weight, unit: 'kg', price: 38000, stock: 4, minStock: 5),

  // Sembako & Retail
  Product(id: 'p-beras-5kg', sku: 'RTL-001', barcode: '899100100021', plu: '00021', name: 'Beras Ramos Pulen 5 kg', category: 'sembako', saleType: SaleType.unit, unit: 'sak', price: 74000, stock: 16, minStock: 4),
  Product(id: 'p-beras-curah', sku: 'RTL-002', barcode: '899100100022', plu: '00022', name: 'Beras Curah Medium', category: 'sembako', saleType: SaleType.weight, unit: 'kg', price: 14500, stock: 45, minStock: 10),
  Product(id: 'p-minyak', sku: 'RTL-003', barcode: '899100100023', plu: '00023', name: 'Minyak Goreng Pouch 1L', category: 'sembako', saleType: SaleType.unit, unit: 'pouch', price: 17500, stock: 30, minStock: 8),
  Product(id: 'p-gula', sku: 'RTL-004', barcode: '899100100024', plu: '00024', name: 'Gula Pasir Kristal 1 kg', category: 'sembako', saleType: SaleType.unit, unit: 'pack', price: 18000, stock: 24, minStock: 6),
  Product(id: 'p-mie', sku: 'RTL-005', barcode: '899100100025', plu: '00025', name: 'Mie Instan Goreng', category: 'sembako', saleType: SaleType.unit, unit: 'pcs', price: 3500, stock: 80, minStock: 20),
  Product(id: 'p-kecap', sku: 'RTL-006', barcode: '899100100026', plu: '00026', name: 'Kecap Manis 275ml', category: 'sembako', saleType: SaleType.unit, unit: 'botol', price: 15500, stock: 18, minStock: 5),
  Product(id: 'p-garam', sku: 'RTL-007', barcode: '899100100027', plu: '00027', name: 'Garam Dapur Beryodium', category: 'sembako', saleType: SaleType.unit, unit: 'pack', price: 4500, stock: 26, minStock: 6),
  Product(id: 'p-kopi', sku: 'RTL-008', barcode: '899100100028', plu: '00028', name: 'Kopi Bubuk Sachet (isi 10)', category: 'sembako', saleType: SaleType.unit, unit: 'renteng', price: 16000, stock: 14, minStock: 4),

  // Minuman & Lainnya
  Product(id: 'p-air', sku: 'MNM-001', barcode: '899100100029', plu: '00029', name: 'Air Mineral 600ml', category: 'minuman', saleType: SaleType.unit, unit: 'botol', price: 4000, stock: 48, minStock: 12),
  Product(id: 'p-teh', sku: 'MNM-002', barcode: '899100100030', plu: '00030', name: 'Teh Botol Melati 350ml', category: 'minuman', saleType: SaleType.unit, unit: 'botol', price: 5500, stock: 32, minStock: 10),
  Product(id: 'p-sabun', sku: 'MNM-003', barcode: '899100100031', plu: '00031', name: 'Sabun Cuci Piring 650ml', category: 'minuman', saleType: SaleType.unit, unit: 'pouch', price: 14000, stock: 12, minStock: 4),
  Product(id: 'p-tisu', sku: 'MNM-004', barcode: '899100100032', plu: '00032', name: 'Tisu Wajah 250 Sheet', category: 'minuman', saleType: SaleType.unit, unit: 'pack', price: 13500, stock: 0, minStock: 4),
];

List<TransactionRecord> createDemoTransactions() {
  final now = DateTime.now();
  return [
    TransactionRecord(
      id: '#TRX-002',
      timestamp: now.subtract(const Duration(minutes: 18)),
      cashierName: 'Rina Wijaya',
      shiftId: 'shift-1',
      shiftLabel: 'Shift 1 (Pagi)',
      customerName: 'Ibu Sari',
      items: const [
        CartItem(
          productId: 'p-bayam',
          name: 'Bayam Hijau Segar',
          category: 'sayur',
          image: '',
          saleType: SaleType.unit,
          unit: 'ikat',
          price: 3500,
          qty: 2,
          subtotal: 7000,
        ),
        CartItem(
          productId: 'p-tomat',
          name: 'Tomat Merah Segar',
          category: 'sayur',
          image: '',
          saleType: SaleType.weight,
          unit: 'kg',
          price: 14000,
          qty: 0.5,
          subtotal: 7000,
        ),
        CartItem(
          productId: 'p-minyak',
          name: 'Minyak Goreng Pouch 1L',
          category: 'sembako',
          image: '',
          saleType: SaleType.unit,
          unit: 'pouch',
          price: 17500,
          qty: 1,
          subtotal: 17500,
        ),
      ],
      subtotal: 31500,
      discountAmount: 1500,
      total: 30000,
      paymentMethod: PaymentMethod.qris,
      paidAmount: 30000,
      changeAmount: 0,
    ),
    TransactionRecord(
      id: '#TRX-001',
      timestamp: now.subtract(const Duration(minutes: 47)),
      cashierName: 'Rina Wijaya',
      shiftId: 'shift-1',
      shiftLabel: 'Shift 1 (Pagi)',
      customerName: 'Pelanggan Umum',
      items: const [
        CartItem(
          productId: 'p-telur',
          name: 'Telur Ayam Negeri',
          category: 'lauk',
          image: '',
          saleType: SaleType.weight,
          unit: 'kg',
          price: 29000,
          qty: 1.0,
          subtotal: 29000,
        ),
        CartItem(
          productId: 'p-tempe',
          name: 'Tempe Mendoan / Papan',
          category: 'lauk',
          image: '',
          saleType: SaleType.unit,
          unit: 'papan',
          price: 6000,
          qty: 2,
          subtotal: 12000,
        ),
      ],
      subtotal: 41000,
      discountAmount: 0,
      total: 41000,
      paymentMethod: PaymentMethod.tunai,
      paidAmount: 50000,
      changeAmount: 9000,
    ),
  ];
}

List<StockMutationLog> createDemoStockLogs() {
  final now = DateTime.now();
  return [
    StockMutationLog(
      id: 'LOG-104',
      timestamp: now.subtract(const Duration(minutes: 18)),
      productId: 'p-tomat',
      productName: 'Tomat Merah Segar',
      unit: 'kg',
      isWeighted: true,
      type: StockMutationType.sale,
      delta: -0.5,
      afterStock: 12.5,
      note: 'Penjualan #TRX-002 (Rina Wijaya)',
    ),
    StockMutationLog(
      id: 'LOG-103',
      timestamp: now.subtract(const Duration(minutes: 55)),
      productId: 'p-bayam',
      productName: 'Bayam Hijau Segar',
      unit: 'ikat',
      isWeighted: false,
      type: StockMutationType.restock,
      delta: 15,
      afterStock: 24,
      note: 'Pengiriman pagi dari supplier Pasar Induk',
    ),
    StockMutationLog(
      id: 'LOG-102',
      timestamp: now.subtract(const Duration(hours: 2, minutes: 10)),
      productId: 'p-sawi',
      productName: 'Sawi Hijau / Caisim',
      unit: 'ikat',
      isWeighted: false,
      type: StockMutationType.shrink,
      delta: -3,
      afterStock: 5,
      note: 'Sortir daun layu sebelum buka toko',
    ),
    StockMutationLog(
      id: 'LOG-101',
      timestamp: now.subtract(const Duration(hours: 3)),
      productId: 'p-telur',
      productName: 'Telur Ayam Negeri',
      unit: 'kg',
      isWeighted: true,
      type: StockMutationType.opname,
      delta: 28,
      afterStock: 28,
      note: 'Stok opname awal shift pagi',
    ),
  ];
}
