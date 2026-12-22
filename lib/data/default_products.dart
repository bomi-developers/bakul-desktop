import '../models/pos_models.dart';

const String kDefaultServerUrl = 'http://localhost:8000/api/v1';

const List<EmployeeUser> kDemoUsers = [
  EmployeeUser(
    id: 'u-kasir-1',
    name: 'Rina Wijaya',
    username: 'kasir',
    email: 'rina.kasir@sayursegar.id',
    phone: '0812-3400-1122',
    role: UserRole.kasir,
    password: '123',
  ),
  EmployeeUser(
    id: 'u-kasir-2',
    name: 'Andi Pratama',
    username: 'andi',
    email: 'andi.kasir@sayursegar.id',
    phone: '0813-8821-4400',
    role: UserRole.kasir,
    password: '123',
  ),
  EmployeeUser(
    id: 'u-admin-1',
    name: 'Budi Santoso',
    username: 'admin',
    email: 'admin@sayursegar.id',
    phone: '0811-2290-7788',
    role: UserRole.admin,
    password: '123',
  ),
  EmployeeUser(
    id: 'u-gudang-1',
    name: 'Dedi Kurniawan',
    username: 'gudang',
    email: 'gudang@sayursegar.id',
    phone: '0815-6677-9900',
    role: UserRole.gudang,
    password: '123',
  ),
];

const List<KiosLocation> kDemoKiosList = [
  KiosLocation(
    id: 'kios-1',
    code: 'KIOS-01',
    name: 'Kios Pasar Baru',
    address: 'Jl. Pasar Baru No. 18, Jakarta Pusat',
    phone: '0812-3456-7890',
  ),
  KiosLocation(
    id: 'kios-2',
    code: 'KIOS-02',
    name: 'Kios Sudirman Fresh',
    address: 'Jl. Jend. Sudirman Kav. 42, Jakarta Selatan',
    phone: '0812-8877-6611',
  ),
  KiosLocation(
    id: 'kios-3',
    code: 'KIOS-03',
    name: 'Kios Kemang Timur',
    address: 'Jl. Kemang Timur Raya No. 9, Jakarta Selatan',
    phone: '0813-4422-9010',
  ),
];

const List<PaymentMethodOption> kDemoPaymentMethods = [
  PaymentMethodOption(
    id: 'pm-tunai',
    code: 'TUNAI',
    name: 'Tunai',
    isCash: true,
    description: 'Pembayaran uang tunai langsung di kasir',
  ),
  PaymentMethodOption(
    id: 'pm-qris',
    code: 'QRIS',
    name: 'QRIS Kios',
    isQris: true,
    accountNumber: 'ID1024098871204 (NMID)',
    accountHolder: 'KIOS SAYUR SEGAR',
    description: 'Scan QRIS semua e-wallet & mobile banking',
  ),
  PaymentMethodOption(
    id: 'pm-bca',
    code: 'TF-BCA',
    name: 'Transfer BCA',
    accountNumber: '8210-4451-90',
    accountHolder: 'PT Sayur Segar Nusantara',
    description: 'Transfer rekening Bank Central Asia',
  ),
  PaymentMethodOption(
    id: 'pm-mandiri',
    code: 'TF-MDR',
    name: 'Transfer Mandiri',
    accountNumber: '137-00-9812445-1',
    accountHolder: 'PT Sayur Segar Nusantara',
    description: 'Transfer rekening Bank Mandiri',
  ),
  PaymentMethodOption(
    id: 'pm-edc',
    code: 'EDC',
    name: 'Debit / EDC',
    accountNumber: 'EDC-BCA #00412',
    accountHolder: 'Kios Sayur Segar',
    description: 'Pembayaran kartu debit melalui mesin EDC',
  ),
];

List<Customer> createDemoCustomers() => const [
      Customer(
        id: 'cust-1',
        name: 'Ibu Sari',
        phone: '0812-9011-4432',
        address: 'Jl. Kelinci Raya No. 12',
        note: 'Langganan sayur pagi',
      ),
      Customer(
        id: 'cust-2',
        name: 'Warung Makan Berkah',
        phone: '0813-7745-2100',
        address: 'Jl. Antara No. 45, Pasar Baru',
        note: 'Belanja bahan dapur rutin',
      ),
      Customer(
        id: 'cust-3',
        name: 'Pak Hendra',
        phone: '0856-9120-8811',
        address: 'Komplek Kemayoran Blok C4',
        note: 'Sering beli buah & telur',
      ),
      Customer(
        id: 'cust-4',
        name: 'Bu Lestari',
        phone: '0817-2204-5591',
        address: 'Jl. Gunung Sahari II No. 8',
        note: 'Pembeli sembako mingguan',
      ),
      Customer(
        id: 'cust-5',
        name: 'Katering Melati',
        phone: '0811-9801-3344',
        address: 'Jl. Kesehatan No. 21, Gambir',
        note: 'Butuh struk lengkap untuk pembukuan',
      ),
    ];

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
  // Sayur Segar (Chiller Sayur)
  Product(id: 'p-bayam', sku: 'SYR-001', barcode: '899100100001', plu: '00001', name: 'Bayam Hijau Segar', category: 'sayur', saleType: SaleType.unit, unit: 'ikat', price: 3500, stock: 24, minStock: 8, warehouseStock: 85, warehouseMinStock: 25, warehouseZone: 'Chiller', warehouseRack: 'CH-01'),
  Product(id: 'p-kangkung', sku: 'SYR-002', barcode: '899100100002', plu: '00002', name: 'Kangkung Akar', category: 'sayur', saleType: SaleType.unit, unit: 'ikat', price: 3000, stock: 18, minStock: 6, warehouseStock: 70, warehouseMinStock: 20, warehouseZone: 'Chiller', warehouseRack: 'CH-01'),
  Product(id: 'p-sawi', sku: 'SYR-003', barcode: '899100100003', plu: '00003', name: 'Sawi Hijau / Caisim', category: 'sayur', saleType: SaleType.unit, unit: 'ikat', price: 4000, stock: 5, minStock: 6, warehouseStock: 55, warehouseMinStock: 20, warehouseZone: 'Chiller', warehouseRack: 'CH-02'),
  Product(id: 'p-tomat', sku: 'SYR-004', barcode: '899100100004', plu: '00004', name: 'Tomat Merah Segar', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 14000, stock: 12.5, minStock: 4, warehouseStock: 64, warehouseMinStock: 15, warehouseZone: 'Chiller', warehouseRack: 'CH-03'),
  Product(id: 'p-cabai-rawit', sku: 'SYR-005', barcode: '899100100005', plu: '00005', name: 'Cabai Rawit Merah', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 56000, stock: 2.2, minStock: 3, warehouseStock: 18, warehouseMinStock: 10, warehouseZone: 'Chiller', warehouseRack: 'CH-04'),
  Product(id: 'p-cabai-keriting', sku: 'SYR-006', barcode: '899100100006', plu: '00006', name: 'Cabai Merah Keriting', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 44000, stock: 6.5, minStock: 2.5, warehouseStock: 24, warehouseMinStock: 10, warehouseZone: 'Chiller', warehouseRack: 'CH-04'),
  Product(id: 'p-brokoli', sku: 'SYR-007', barcode: '899100100007', plu: '00007', name: 'Brokoli Segar', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 28000, stock: 0, minStock: 2, warehouseStock: 26, warehouseMinStock: 8, warehouseZone: 'Chiller', warehouseRack: 'CH-05'),
  Product(id: 'p-kol', sku: 'SYR-008', barcode: '899100100008', plu: '00008', name: 'Kol / Kubis Putih', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 10000, stock: 15, minStock: 4, warehouseStock: 50, warehouseMinStock: 15, warehouseZone: 'Chiller', warehouseRack: 'CH-05'),
  Product(id: 'p-buncis', sku: 'SYR-009', barcode: '899100100009', plu: '00009', name: 'Buncis Baby', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 18000, stock: 8.5, minStock: 3, warehouseStock: 11, warehouseMinStock: 12, warehouseZone: 'Chiller', warehouseRack: 'CH-06'),
  Product(id: 'p-timun', sku: 'SYR-010', barcode: '899100100010', plu: '00010', name: 'Mentimun Hijau', category: 'sayur', saleType: SaleType.weight, unit: 'kg', price: 11000, stock: 14, minStock: 4, warehouseStock: 45, warehouseMinStock: 15, warehouseZone: 'Chiller', warehouseRack: 'CH-06'),

  // Buah & Umbi (Rak Kering / Sejuk)
  Product(id: 'p-wortel', sku: 'BUM-001', barcode: '899100100011', plu: '00011', name: 'Wortel Brastagi', category: 'buah-umbi', saleType: SaleType.weight, unit: 'kg', price: 16000, stock: 16, minStock: 5, warehouseStock: 60, warehouseMinStock: 20, warehouseZone: 'Rak Kering', warehouseRack: 'RK-01'),
  Product(id: 'p-kentang', sku: 'BUM-002', barcode: '899100100012', plu: '00012', name: 'Kentang Dieng', category: 'buah-umbi', saleType: SaleType.weight, unit: 'kg', price: 19000, stock: 22, minStock: 6, warehouseStock: 95, warehouseMinStock: 25, warehouseZone: 'Rak Kering', warehouseRack: 'RK-01'),
  Product(id: 'p-bamer', sku: 'BUM-003', barcode: '899100100013', plu: '00013', name: 'Bawang Merah Brebes', category: 'buah-umbi', saleType: SaleType.weight, unit: 'kg', price: 38000, stock: 3.5, minStock: 4, warehouseStock: 40, warehouseMinStock: 15, warehouseZone: 'Rak Kering', warehouseRack: 'RK-02'),
  Product(id: 'p-baput', sku: 'BUM-004', barcode: '899100100014', plu: '00014', name: 'Bawang Putih Kating', category: 'buah-umbi', saleType: SaleType.weight, unit: 'kg', price: 42000, stock: 9, minStock: 3, warehouseStock: 35, warehouseMinStock: 12, warehouseZone: 'Rak Kering', warehouseRack: 'RK-02'),
  Product(id: 'p-jeruk', sku: 'BUM-005', barcode: '899100100015', plu: '00015', name: 'Jeruk Peras Manis', category: 'buah-umbi', saleType: SaleType.weight, unit: 'kg', price: 22000, stock: 11, minStock: 4, warehouseStock: 48, warehouseMinStock: 15, warehouseZone: 'Chiller', warehouseRack: 'CH-07'),
  Product(id: 'p-pisang', sku: 'BUM-006', barcode: '899100100016', plu: '00016', name: 'Pisang Cavendish', category: 'buah-umbi', saleType: SaleType.unit, unit: 'sisir', price: 24000, stock: 10, minStock: 3, warehouseStock: 9, warehouseMinStock: 10, warehouseZone: 'Rak Kering', warehouseRack: 'RK-03'),

  // Lauk & Segar (Cold Storage)
  Product(id: 'p-telur', sku: 'LUK-001', barcode: '899100100017', plu: '00017', name: 'Telur Ayam Negeri', category: 'lauk', saleType: SaleType.weight, unit: 'kg', price: 29000, stock: 28, minStock: 8, warehouseStock: 120, warehouseMinStock: 30, warehouseZone: 'Rak Kering', warehouseRack: 'RK-04'),
  Product(id: 'p-tempe', sku: 'LUK-002', barcode: '899100100018', plu: '00018', name: 'Tempe Mendoan / Papan', category: 'lauk', saleType: SaleType.unit, unit: 'papan', price: 6000, stock: 20, minStock: 6, warehouseStock: 60, warehouseMinStock: 20, warehouseZone: 'Chiller', warehouseRack: 'CH-08'),
  Product(id: 'p-tahu', sku: 'LUK-003', barcode: '899100100019', plu: '00019', name: 'Tahu Putih Segar (isi 10)', category: 'lauk', saleType: SaleType.unit, unit: 'bungkus', price: 8000, stock: 15, minStock: 5, warehouseStock: 45, warehouseMinStock: 15, warehouseZone: 'Chiller', warehouseRack: 'CH-08'),
  Product(id: 'p-ayam', sku: 'LUK-004', barcode: '899100100020', plu: '00020', name: 'Daging Ayam Potong', category: 'lauk', saleType: SaleType.weight, unit: 'kg', price: 38000, stock: 4, minStock: 5, warehouseStock: 32, warehouseMinStock: 12, warehouseZone: 'Chiller', warehouseRack: 'FR-01'),

  // Sembako & Retail
  Product(id: 'p-beras-5kg', sku: 'RTL-001', barcode: '899100100021', plu: '00021', name: 'Beras Ramos Pulen 5 kg', category: 'sembako', saleType: SaleType.unit, unit: 'sak', price: 74000, stock: 16, minStock: 4, warehouseStock: 75, warehouseMinStock: 20, warehouseZone: 'Sembako', warehouseRack: 'SB-01'),
  Product(id: 'p-beras-curah', sku: 'RTL-002', barcode: '899100100022', plu: '00022', name: 'Beras Curah Medium', category: 'sembako', saleType: SaleType.weight, unit: 'kg', price: 14500, stock: 45, minStock: 10, warehouseStock: 250, warehouseMinStock: 50, warehouseZone: 'Sembako', warehouseRack: 'SB-01'),
  Product(id: 'p-minyak', sku: 'RTL-003', barcode: '899100100023', plu: '00023', name: 'Minyak Goreng Pouch 1L', category: 'sembako', saleType: SaleType.unit, unit: 'pouch', price: 17500, stock: 30, minStock: 8, warehouseStock: 144, warehouseMinStock: 36, warehouseZone: 'Sembako', warehouseRack: 'SB-02'),
  Product(id: 'p-gula', sku: 'RTL-004', barcode: '899100100024', plu: '00024', name: 'Gula Pasir Kristal 1 kg', category: 'sembako', saleType: SaleType.unit, unit: 'pack', price: 18000, stock: 24, minStock: 6, warehouseStock: 100, warehouseMinStock: 25, warehouseZone: 'Sembako', warehouseRack: 'SB-02'),
  Product(id: 'p-mie', sku: 'RTL-005', barcode: '899100100025', plu: '00025', name: 'Mie Instan Goreng', category: 'sembako', saleType: SaleType.unit, unit: 'pcs', price: 3500, stock: 80, minStock: 20, warehouseStock: 320, warehouseMinStock: 80, warehouseZone: 'Sembako', warehouseRack: 'SB-03'),
  Product(id: 'p-kecap', sku: 'RTL-006', barcode: '899100100026', plu: '00026', name: 'Kecap Manis 275ml', category: 'sembako', saleType: SaleType.unit, unit: 'botol', price: 15500, stock: 18, minStock: 5, warehouseStock: 60, warehouseMinStock: 18, warehouseZone: 'Sembako', warehouseRack: 'SB-03'),
  Product(id: 'p-garam', sku: 'RTL-007', barcode: '899100100027', plu: '00027', name: 'Garam Dapur Beryodium', category: 'sembako', saleType: SaleType.unit, unit: 'pack', price: 4500, stock: 26, minStock: 6, warehouseStock: 90, warehouseMinStock: 20, warehouseZone: 'Sembako', warehouseRack: 'SB-04'),
  Product(id: 'p-kopi', sku: 'RTL-008', barcode: '899100100028', plu: '00028', name: 'Kopi Bubuk Sachet (isi 10)', category: 'sembako', saleType: SaleType.unit, unit: 'renteng', price: 16000, stock: 14, minStock: 4, warehouseStock: 12, warehouseMinStock: 15, warehouseZone: 'Sembako', warehouseRack: 'SB-04'),

  // Minuman & Lainnya
  Product(id: 'p-air', sku: 'MNM-001', barcode: '899100100029', plu: '00029', name: 'Air Mineral 600ml', category: 'minuman', saleType: SaleType.unit, unit: 'botol', price: 4000, stock: 48, minStock: 12, warehouseStock: 240, warehouseMinStock: 48, warehouseZone: 'Sembako', warehouseRack: 'MN-01'),
  Product(id: 'p-teh', sku: 'MNM-002', barcode: '899100100030', plu: '00030', name: 'Teh Botol Melati 350ml', category: 'minuman', saleType: SaleType.unit, unit: 'botol', price: 5500, stock: 32, minStock: 10, warehouseStock: 168, warehouseMinStock: 36, warehouseZone: 'Sembako', warehouseRack: 'MN-01'),
  Product(id: 'p-sabun', sku: 'MNM-003', barcode: '899100100031', plu: '00031', name: 'Sabun Cuci Piring 650ml', category: 'minuman', saleType: SaleType.unit, unit: 'pouch', price: 14000, stock: 12, minStock: 4, warehouseStock: 48, warehouseMinStock: 15, warehouseZone: 'Rak Kering', warehouseRack: 'MN-02'),
  Product(id: 'p-tisu', sku: 'MNM-004', barcode: '899100100032', plu: '00032', name: 'Tisu Wajah 250 Sheet', category: 'minuman', saleType: SaleType.unit, unit: 'pack', price: 13500, stock: 0, minStock: 4, warehouseStock: 42, warehouseMinStock: 12, warehouseZone: 'Rak Kering', warehouseRack: 'MN-02'),
];

/// Returns slightly varied in-memory stock per kios so switching Kios Aktif
/// gives realistic visual feedback in the UI prototype.
List<Product> productsForKios(String kiosId) {
  if (kiosId == 'kios-1') return List<Product>.from(kDefaultProducts);
  final factor = kiosId == 'kios-2' ? 0.8 : 1.25;
  return kDefaultProducts.asMap().entries.map((e) {
    final p = e.value;
    if (p.stock == 0 && e.key % 3 == 0) return p;
    final adjusted = p.isWeighted
        ? double.parse(((p.stock * factor) + (e.key % 3)).toStringAsFixed(1))
        : ((p.stock * factor).round() + (e.key % 4)).toDouble();
    return p.copyWith(stock: adjusted < 0 ? 0 : adjusted);
  }).toList();
}

List<TransactionRecord> createDemoTransactions() {
  final now = DateTime.now();
  final yesterday = now.subtract(const Duration(days: 1));
  final twoDaysAgo = now.subtract(const Duration(days: 2));

  return [
    TransactionRecord(
      id: 'INV-2026-0112',
      timestamp: now.subtract(const Duration(minutes: 10)),
      kiosId: 'kios-1',
      kiosName: 'Kios Pasar Baru',
      cashierId: 'u-kasir-1',
      cashierName: 'Rina Wijaya',
      customerId: 'cust-4',
      customerName: 'Bu Lestari',
      note: 'Pisahkan plastik beras & minyak',
      items: const [
        CartItem(productId: 'p-beras-5kg', name: 'Beras Ramos Pulen 5 kg', category: 'sembako', image: '', saleType: SaleType.unit, unit: 'sak', price: 74000, qty: 1, subtotal: 74000),
        CartItem(productId: 'p-minyak', name: 'Minyak Goreng Pouch 1L', category: 'sembako', image: '', saleType: SaleType.unit, unit: 'pouch', price: 17500, qty: 2, subtotal: 35000),
        CartItem(productId: 'p-gula', name: 'Gula Pasir Kristal 1 kg', category: 'sembako', image: '', saleType: SaleType.unit, unit: 'pack', price: 18000, qty: 1, subtotal: 18000),
      ],
      subtotal: 127000,
      discountAmount: 2000,
      total: 125000,
      paymentMethodId: 'pm-bca',
      paymentMethodName: 'Transfer BCA',
      paymentAccountNumber: '8210-4451-90',
      isCashPayment: false,
      paidAmount: 125000,
      changeAmount: 0,
      reference: 'BCA a.n. Lestari',
    ),
    TransactionRecord(
      id: 'INV-2026-0111',
      timestamp: now.subtract(const Duration(minutes: 26)),
      kiosId: 'kios-1',
      kiosName: 'Kios Pasar Baru',
      cashierId: 'u-kasir-2',
      cashierName: 'Andi Pratama',
      customerName: 'Pelanggan Umum',
      items: const [
        CartItem(productId: 'p-ayam', name: 'Daging Ayam Potong', category: 'lauk', image: '', saleType: SaleType.weight, unit: 'kg', price: 38000, qty: 1.5, subtotal: 57000),
        CartItem(productId: 'p-cabai-rawit', name: 'Cabai Rawit Merah', category: 'sayur', image: '', saleType: SaleType.weight, unit: 'kg', price: 56000, qty: 0.25, subtotal: 14000),
        CartItem(productId: 'p-bamer', name: 'Bawang Merah Brebes', category: 'buah-umbi', image: '', saleType: SaleType.weight, unit: 'kg', price: 38000, qty: 0.5, subtotal: 19000),
      ],
      subtotal: 90000,
      discountAmount: 0,
      total: 90000,
      paymentMethodId: 'pm-tunai',
      paymentMethodName: 'Tunai',
      isCashPayment: true,
      paidAmount: 100000,
      changeAmount: 10000,
    ),
    TransactionRecord(
      id: 'INV-2026-0110',
      timestamp: now.subtract(const Duration(minutes: 42)),
      kiosId: 'kios-1',
      kiosName: 'Kios Pasar Baru',
      cashierId: 'u-kasir-1',
      cashierName: 'Rina Wijaya',
      customerId: 'cust-3',
      customerName: 'Pak Hendra',
      items: const [
        CartItem(productId: 'p-pisang', name: 'Pisang Cavendish', category: 'buah-umbi', image: '', saleType: SaleType.unit, unit: 'sisir', price: 24000, qty: 2, subtotal: 48000),
        CartItem(productId: 'p-jeruk', name: 'Jeruk Peras Manis', category: 'buah-umbi', image: '', saleType: SaleType.weight, unit: 'kg', price: 22000, qty: 1.0, subtotal: 22000),
        CartItem(productId: 'p-air', name: 'Air Mineral 600ml', category: 'minuman', image: '', saleType: SaleType.unit, unit: 'botol', price: 4000, qty: 4, subtotal: 16000),
      ],
      subtotal: 86000,
      discountAmount: 0,
      total: 86000,
      paymentMethodId: 'pm-qris',
      paymentMethodName: 'QRIS Kios',
      paymentAccountNumber: 'ID1024098871204 (NMID)',
      isCashPayment: false,
      paidAmount: 86000,
      changeAmount: 0,
    ),
    TransactionRecord(
      id: 'INV-2026-0109',
      timestamp: now.subtract(const Duration(hours: 1, minutes: 10)),
      kiosId: 'kios-1',
      kiosName: 'Kios Pasar Baru',
      cashierId: 'u-kasir-1',
      cashierName: 'Rina Wijaya',
      customerId: 'cust-1',
      customerName: 'Ibu Sari',
      note: 'Pilih bayam yang masih segar',
      items: const [
        CartItem(productId: 'p-bayam', name: 'Bayam Hijau Segar', category: 'sayur', image: '', saleType: SaleType.unit, unit: 'ikat', price: 3500, qty: 2, subtotal: 7000),
        CartItem(productId: 'p-tomat', name: 'Tomat Merah Segar', category: 'sayur', image: '', saleType: SaleType.weight, unit: 'kg', price: 14000, qty: 0.5, subtotal: 7000),
        CartItem(productId: 'p-minyak', name: 'Minyak Goreng Pouch 1L', category: 'sembako', image: '', saleType: SaleType.unit, unit: 'pouch', price: 17500, qty: 1, subtotal: 17500),
      ],
      subtotal: 31500,
      discountAmount: 1500,
      total: 30000,
      paymentMethodId: 'pm-qris',
      paymentMethodName: 'QRIS Kios',
      paymentAccountNumber: 'ID1024098871204 (NMID)',
      isCashPayment: false,
      paidAmount: 30000,
      changeAmount: 0,
    ),
    TransactionRecord(
      id: 'INV-2026-0108',
      timestamp: now.subtract(const Duration(hours: 1, minutes: 45)),
      kiosId: 'kios-1',
      kiosName: 'Kios Pasar Baru',
      cashierId: 'u-kasir-2',
      cashierName: 'Andi Pratama',
      customerId: 'cust-2',
      customerName: 'Warung Makan Berkah',
      note: 'Order bahan makan siang',
      items: const [
        CartItem(productId: 'p-telur', name: 'Telur Ayam Negeri', category: 'lauk', image: '', saleType: SaleType.weight, unit: 'kg', price: 29000, qty: 2.0, subtotal: 58000),
        CartItem(productId: 'p-tempe', name: 'Tempe Mendoan / Papan', category: 'lauk', image: '', saleType: SaleType.unit, unit: 'papan', price: 6000, qty: 5, subtotal: 30000),
        CartItem(productId: 'p-tahu', name: 'Tahu Putih Segar (isi 10)', category: 'lauk', image: '', saleType: SaleType.unit, unit: 'bungkus', price: 8000, qty: 3, subtotal: 24000),
      ],
      subtotal: 112000,
      discountAmount: 2000,
      total: 110000,
      paymentMethodId: 'pm-mandiri',
      paymentMethodName: 'Transfer Mandiri',
      paymentAccountNumber: '137-00-9812445-1',
      isCashPayment: false,
      paidAmount: 110000,
      changeAmount: 0,
      reference: 'Mandiri Ref 8821',
    ),
    TransactionRecord(
      id: 'INV-2026-0107',
      timestamp: now.subtract(const Duration(hours: 2, minutes: 15)),
      kiosId: 'kios-1',
      kiosName: 'Kios Pasar Baru',
      cashierId: 'u-admin-1',
      cashierName: 'Budi Santoso',
      customerName: 'Pelanggan Umum',
      items: const [
        CartItem(productId: 'p-wortel', name: 'Wortel Brastagi', category: 'buah-umbi', image: '', saleType: SaleType.weight, unit: 'kg', price: 16000, qty: 1.0, subtotal: 16000),
        CartItem(productId: 'p-kentang', name: 'Kentang Dieng', category: 'buah-umbi', image: '', saleType: SaleType.weight, unit: 'kg', price: 19000, qty: 1.5, subtotal: 28500),
        CartItem(productId: 'p-kol', name: 'Kol / Kubis Putih', category: 'sayur', image: '', saleType: SaleType.weight, unit: 'kg', price: 10000, qty: 1.0, subtotal: 10000),
      ],
      subtotal: 54500,
      discountAmount: 0,
      total: 54500,
      paymentMethodId: 'pm-edc',
      paymentMethodName: 'Debit / EDC',
      paymentAccountNumber: 'EDC-BCA #00412',
      isCashPayment: false,
      paidAmount: 54500,
      changeAmount: 0,
      reference: 'EDC Appr 4092',
    ),
    TransactionRecord(
      id: 'INV-2026-0106',
      timestamp: now.subtract(const Duration(hours: 2, minutes: 45)),
      kiosId: 'kios-1',
      kiosName: 'Kios Pasar Baru',
      cashierId: 'u-kasir-1',
      cashierName: 'Rina Wijaya',
      customerName: 'Pelanggan Umum',
      items: const [
        CartItem(productId: 'p-mie', name: 'Mie Instan Goreng', category: 'sembako', image: '', saleType: SaleType.unit, unit: 'pcs', price: 3500, qty: 6, subtotal: 21000),
        CartItem(productId: 'p-kopi', name: 'Kopi Bubuk Sachet (isi 10)', category: 'sembako', image: '', saleType: SaleType.unit, unit: 'renteng', price: 16000, qty: 1, subtotal: 16000),
      ],
      subtotal: 37000,
      discountAmount: 0,
      total: 37000,
      paymentMethodId: 'pm-tunai',
      paymentMethodName: 'Tunai',
      isCashPayment: true,
      paidAmount: 50000,
      changeAmount: 13000,
    ),
    // Yesterday's transactions (for date filter & pagination testing)
    TransactionRecord(
      id: 'INV-2026-0105',
      timestamp: DateTime(yesterday.year, yesterday.month, yesterday.day, 16, 20),
      kiosId: 'kios-1',
      kiosName: 'Kios Pasar Baru',
      cashierId: 'u-kasir-2',
      cashierName: 'Andi Pratama',
      customerId: 'cust-5',
      customerName: 'Katering Melati',
      note: 'Pengambilan sore',
      items: const [
        CartItem(productId: 'p-beras-curah', name: 'Beras Curah Medium', category: 'sembako', image: '', saleType: SaleType.weight, unit: 'kg', price: 14500, qty: 10.0, subtotal: 145000),
        CartItem(productId: 'p-baput', name: 'Bawang Putih Kating', category: 'buah-umbi', image: '', saleType: SaleType.weight, unit: 'kg', price: 42000, qty: 1.0, subtotal: 42000),
      ],
      subtotal: 187000,
      discountAmount: 5000,
      total: 182000,
      paymentMethodId: 'pm-bca',
      paymentMethodName: 'Transfer BCA',
      paymentAccountNumber: '8210-4451-90',
      isCashPayment: false,
      paidAmount: 182000,
      changeAmount: 0,
      reference: 'BCA Katering Melati',
    ),
    TransactionRecord(
      id: 'INV-2026-0104',
      timestamp: DateTime(yesterday.year, yesterday.month, yesterday.day, 11, 15),
      kiosId: 'kios-1',
      kiosName: 'Kios Pasar Baru',
      cashierId: 'u-kasir-1',
      cashierName: 'Rina Wijaya',
      customerId: 'cust-1',
      customerName: 'Ibu Sari',
      items: const [
        CartItem(productId: 'p-kangkung', name: 'Kangkung Akar', category: 'sayur', image: '', saleType: SaleType.unit, unit: 'ikat', price: 3000, qty: 3, subtotal: 9000),
        CartItem(productId: 'p-timun', name: 'Mentimun Hijau', category: 'sayur', image: '', saleType: SaleType.weight, unit: 'kg', price: 11000, qty: 1.0, subtotal: 11000),
        CartItem(productId: 'p-kecap', name: 'Kecap Manis 275ml', category: 'sembako', image: '', saleType: SaleType.unit, unit: 'botol', price: 15500, qty: 1, subtotal: 15500),
      ],
      subtotal: 35500,
      discountAmount: 0,
      total: 35500,
      paymentMethodId: 'pm-tunai',
      paymentMethodName: 'Tunai',
      isCashPayment: true,
      paidAmount: 40000,
      changeAmount: 4500,
    ),
    TransactionRecord(
      id: 'INV-2026-0103',
      timestamp: DateTime(yesterday.year, yesterday.month, yesterday.day, 9, 40),
      kiosId: 'kios-1',
      kiosName: 'Kios Pasar Baru',
      cashierId: 'u-admin-1',
      cashierName: 'Budi Santoso',
      customerName: 'Pelanggan Umum',
      items: const [
        CartItem(productId: 'p-teh', name: 'Teh Botol Melati 350ml', category: 'minuman', image: '', saleType: SaleType.unit, unit: 'botol', price: 5500, qty: 4, subtotal: 22000),
        CartItem(productId: 'p-sabun', name: 'Sabun Cuci Piring 650ml', category: 'minuman', image: '', saleType: SaleType.unit, unit: 'pouch', price: 14000, qty: 2, subtotal: 28000),
      ],
      subtotal: 50000,
      discountAmount: 0,
      total: 50000,
      paymentMethodId: 'pm-qris',
      paymentMethodName: 'QRIS Kios',
      paymentAccountNumber: 'ID1024098871204 (NMID)',
      isCashPayment: false,
      paidAmount: 50000,
      changeAmount: 0,
    ),
    // 2 days ago
    TransactionRecord(
      id: 'INV-2026-0102',
      timestamp: DateTime(twoDaysAgo.year, twoDaysAgo.month, twoDaysAgo.day, 14, 5),
      kiosId: 'kios-1',
      kiosName: 'Kios Pasar Baru',
      cashierId: 'u-kasir-1',
      cashierName: 'Rina Wijaya',
      customerId: 'cust-2',
      customerName: 'Warung Makan Berkah',
      items: const [
        CartItem(productId: 'p-cabai-keriting', name: 'Cabai Merah Keriting', category: 'sayur', image: '', saleType: SaleType.weight, unit: 'kg', price: 44000, qty: 1.0, subtotal: 44000),
        CartItem(productId: 'p-garam', name: 'Garam Dapur Beryodium', category: 'sembako', image: '', saleType: SaleType.unit, unit: 'pack', price: 4500, qty: 4, subtotal: 18000),
      ],
      subtotal: 62000,
      discountAmount: 0,
      total: 62000,
      paymentMethodId: 'pm-tunai',
      paymentMethodName: 'Tunai',
      isCashPayment: true,
      paidAmount: 100000,
      changeAmount: 38000,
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
      note: 'Penjualan INV-2026-0109 (Rina Wijaya)',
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
      note: 'Pengiriman dari Gudang Pusat (#REQ-001)',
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
      note: 'Sortir daun layu sebelum buka kios',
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
      note: 'Stok opname awal hari oleh Admin',
    ),
  ];
}

List<WarehouseRequest> createDemoWarehouseRequests() {
  final now = DateTime.now();
  return [
    WarehouseRequest(
      id: '#REQ-003',
      createdAt: now.subtract(const Duration(minutes: 15)),
      requestedBy: 'Rina Wijaya',
      priority: RequestPriority.urgent,
      status: RequestStatus.pending,
      items: const [
        WarehouseRequestItem(productId: 'p-brokoli', productName: 'Brokoli Segar', unit: 'kg', isWeighted: true, qty: 6),
        WarehouseRequestItem(productId: 'p-tisu', productName: 'Tisu Wajah 250 Sheet', unit: 'pack', isWeighted: false, qty: 12),
      ],
      note: 'Stok display kios sudah 0, mohon kirim kloter siang',
    ),
    WarehouseRequest(
      id: '#REQ-002',
      createdAt: now.subtract(const Duration(hours: 1, minutes: 5)),
      requestedBy: 'Rina Wijaya',
      priority: RequestPriority.normal,
      status: RequestStatus.shipped,
      items: const [
        WarehouseRequestItem(productId: 'p-cabai-rawit', productName: 'Cabai Rawit Merah', unit: 'kg', isWeighted: true, qty: 5),
        WarehouseRequestItem(productId: 'p-bamer', productName: 'Bawang Merah Brebes', unit: 'kg', isWeighted: true, qty: 8),
        WarehouseRequestItem(productId: 'p-sawi', productName: 'Sawi Hijau / Caisim', unit: 'ikat', isWeighted: false, qty: 15),
      ],
      note: 'Restok harian sayur & bumbu dapur',
    ),
    WarehouseRequest(
      id: '#REQ-001',
      createdAt: now.subtract(const Duration(hours: 3, minutes: 20)),
      requestedBy: 'Rina Wijaya',
      priority: RequestPriority.normal,
      status: RequestStatus.received,
      items: const [
        WarehouseRequestItem(productId: 'p-bayam', productName: 'Bayam Hijau Segar', unit: 'ikat', isWeighted: false, qty: 15),
        WarehouseRequestItem(productId: 'p-minyak', productName: 'Minyak Goreng Pouch 1L', unit: 'pouch', isWeighted: false, qty: 20),
      ],
      note: 'Pengiriman kloter pagi selesai diterima kasir',
    ),
  ];
}
