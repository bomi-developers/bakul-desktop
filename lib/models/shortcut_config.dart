import 'package:flutter/services.dart';

enum ShortcutGroup {
  catalog('Pencarian & Katalog'),
  categories('Kategori Cepat'),
  cart('Keranjang & Checkout'),
  actions('Aksi Kasir & Modal'),
  navigation('Navigasi Halaman');

  final String label;
  const ShortcutGroup(this.label);
}

enum PosShortcutAction {
  // Catalog
  focusSearch(
    group: ShortcutGroup.catalog,
    label: 'Cari Produk / Scan Barcode',
    description: 'Fokus ke kolom pencarian & barcode',
  ),
  addSelectedProduct(
    group: ShortcutGroup.catalog,
    label: 'Tambah Produk Disorot',
    description: 'Masukkan produk yang dipilih panah ke keranjang',
  ),
  weightSelectedProduct(
    group: ShortcutGroup.catalog,
    label: 'Timbang Produk Disorot',
    description: 'Buka modal timbangan pada produk yang dipilih',
  ),
  toggleWeightedOnly(
    group: ShortcutGroup.catalog,
    label: 'Toggle Khusus Timbangan',
    description: 'Tampilkan hanya barang timbangan (kg)',
  ),
  resetFilters(
    group: ShortcutGroup.catalog,
    label: 'Reset Filter & Pencarian',
    description: 'Kembalikan katalog ke kategori Semua',
  ),

  // Categories
  catAll(
    group: ShortcutGroup.categories,
    label: 'Kategori: Semua',
    description: 'Tampilkan semua kategori produk',
  ),
  catSayur(
    group: ShortcutGroup.categories,
    label: 'Kategori: Sayur Segar',
    description: 'Filter kategori Sayur Segar',
  ),
  catBuahUmbi(
    group: ShortcutGroup.categories,
    label: 'Kategori: Buah & Umbi',
    description: 'Filter kategori Buah & Umbi',
  ),
  catLauk(
    group: ShortcutGroup.categories,
    label: 'Kategori: Lauk & Segar',
    description: 'Filter kategori Lauk & Segar',
  ),
  catSembako(
    group: ShortcutGroup.categories,
    label: 'Kategori: Sembako & Retail',
    description: 'Filter kategori Sembako & Retail',
  ),
  catMinuman(
    group: ShortcutGroup.categories,
    label: 'Kategori: Minuman & Lainnya',
    description: 'Filter kategori Minuman & Lainnya',
  ),

  // Cart & Checkout
  checkout(
    group: ShortcutGroup.cart,
    label: 'Bayar Sekarang (Checkout)',
    description: 'Buka modal pembayaran kasir',
  ),
  focusCustomer(
    group: ShortcutGroup.cart,
    label: 'Pilih / Kelola Customer',
    description: 'Buka modal pemilih customer (default Pelanggan Umum)',
  ),
  focusDiscount(
    group: ShortcutGroup.cart,
    label: 'Atur Diskon Belanja',
    description: 'Buka pop-up pengaturan diskon transaksi',
  ),
  removeDiscount(
    group: ShortcutGroup.cart,
    label: 'Hapus Diskon',
    description: 'Reset diskon aktif menjadi 0',
  ),
  increaseQty(
    group: ShortcutGroup.cart,
    label: 'Tambah Qty Item Keranjang',
    description: 'Tambah +1 satuan atau +250g pada item aktif',
  ),
  decreaseQty(
    group: ShortcutGroup.cart,
    label: 'Kurangi Qty Item Keranjang',
    description: 'Kurangi -1 satuan atau -250g pada item aktif',
  ),
  editCartWeight(
    group: ShortcutGroup.cart,
    label: 'Ubah Berat Item Keranjang',
    description: 'Buka modal timbangan untuk item aktif di keranjang',
  ),
  removeCartItem(
    group: ShortcutGroup.cart,
    label: 'Hapus Item Keranjang Aktif',
    description: 'Hapus baris yang sedang terpilih di keranjang',
  ),

  // Cashier Actions
  holdOrder(
    group: ShortcutGroup.actions,
    label: 'Tahan Pesanan (Draft)',
    description: 'Simpan keranjang aktif ke daftar pesanan ditahan',
  ),
  openHeldOrders(
    group: ShortcutGroup.actions,
    label: 'Lihat Pesanan Ditahan',
    description: 'Buka modal daftar pesanan draft',
  ),
  openHistory(
    group: ShortcutGroup.actions,
    label: 'Riwayat Transaksi',
    description: 'Buka modal riwayat, filter tanggal & pencarian struk',
  ),
  openKiosPicker(
    group: ShortcutGroup.actions,
    label: 'Ganti Kios Aktif',
    description: 'Buka dialog pemilihan kios aktif',
  ),
  openScanner(
    group: ShortcutGroup.actions,
    label: 'Pengaturan & Tes Scanner',
    description: 'Buka modal barcode scanner',
  ),
  openAccount(
    group: ShortcutGroup.actions,
    label: 'Menu Akun Saya',
    description: 'Info pegawai, ganti password, dan logout',
  ),
  clearCart(
    group: ShortcutGroup.actions,
    label: 'Kosongkan Keranjang',
    description: 'Hapus seluruh isi keranjang aktif',
  ),
  openShortcuts(
    group: ShortcutGroup.actions,
    label: 'Pengaturan Pintasan Keyboard',
    description: 'Buka modal atur & kustomisasi shortcut',
  ),

  // Navigation (6 active pages: Kasir, Produk, Stok, Permintaan Gudang, Stok Gudang, Laporan)
  navPos(
    group: ShortcutGroup.navigation,
    label: 'Menu: Kasir Kios (POS)',
    description: 'Pindah ke halaman utama Kasir',
  ),
  navProducts(
    group: ShortcutGroup.navigation,
    label: 'Menu: Cek Produk Kios',
    description: 'Pindah ke halaman cek harga & katalog kios',
  ),
  navStock(
    group: ShortcutGroup.navigation,
    label: 'Menu: Stok Kios',
    description: 'Pindah ke halaman stok kios (input stok khusus Admin)',
  ),
  navWarehouseRequests(
    group: ShortcutGroup.navigation,
    label: 'Menu: Permintaan Gudang',
    description: 'Pindah ke halaman permintaan barang dari gudang',
  ),
  navWarehouseStock(
    group: ShortcutGroup.navigation,
    label: 'Menu: Stok Gudang Pusat',
    description: 'Pindah ke halaman pantau stok gudang pusat',
  ),
  navDailyReport(
    group: ShortcutGroup.navigation,
    label: 'Menu: Laporan Kasir Harian',
    description: 'Pindah ke halaman laporan transaksi harian',
  );

  final ShortcutGroup group;
  final String label;
  final String description;

  const PosShortcutAction({
    required this.group,
    required this.label,
    required this.description,
  });
}

class ShortcutCombo {
  final LogicalKeyboardKey key;
  final bool ctrl;
  final bool alt;
  final bool shift;

  const ShortcutCombo(
    this.key, {
    this.ctrl = false,
    this.alt = false,
    this.shift = false,
  });

  bool get hasModifier => ctrl || alt || shift;

  bool get isFunctionKey =>
      key == LogicalKeyboardKey.f1 ||
      key == LogicalKeyboardKey.f2 ||
      key == LogicalKeyboardKey.f3 ||
      key == LogicalKeyboardKey.f4 ||
      key == LogicalKeyboardKey.f5 ||
      key == LogicalKeyboardKey.f6 ||
      key == LogicalKeyboardKey.f7 ||
      key == LogicalKeyboardKey.f8 ||
      key == LogicalKeyboardKey.f9 ||
      key == LogicalKeyboardKey.f10 ||
      key == LogicalKeyboardKey.f11 ||
      key == LogicalKeyboardKey.f12;

  bool get worksWhileTyping => ctrl || alt || isFunctionKey;

  bool matches(KeyEvent event, HardwareKeyboard hw) {
    final ctrlOrCmd = hw.isControlPressed || hw.isMetaPressed;
    if (ctrl != ctrlOrCmd) return false;
    if (alt != hw.isAltPressed) return false;

    final k = event.logicalKey;

    if (!ctrl &&
        !alt &&
        (key == LogicalKeyboardKey.equal || key == LogicalKeyboardKey.add)) {
      return k == LogicalKeyboardKey.equal ||
          k == LogicalKeyboardKey.add ||
          k == LogicalKeyboardKey.numpadAdd;
    }

    if (!ctrl && !alt && key == LogicalKeyboardKey.minus) {
      return k == LogicalKeyboardKey.minus ||
          k == LogicalKeyboardKey.numpadSubtract;
    }

    if (key == LogicalKeyboardKey.enter &&
        (k == LogicalKeyboardKey.enter ||
            k == LogicalKeyboardKey.numpadEnter)) {
      return shift == hw.isShiftPressed;
    }

    if (shift != hw.isShiftPressed) return false;
    return k == key;
  }

  bool sameBinding(ShortcutCombo other) {
    return key == other.key &&
        ctrl == other.ctrl &&
        alt == other.alt &&
        shift == other.shift;
  }

  String get displayLabel {
    final parts = <String>[];
    if (ctrl) parts.add('Ctrl');
    if (alt) parts.add('Alt');
    if (shift) parts.add('Shift');
    parts.add(keyLabel(key));
    return parts.join('+');
  }

  Map<String, dynamic> toJson() => {
        'keyId': key.keyId,
        'ctrl': ctrl,
        'alt': alt,
        'shift': shift,
      };

  static ShortcutCombo? fromJson(Map<String, dynamic> json) {
    final rawKeyId = json['keyId'];
    final keyId = rawKeyId is int
        ? rawKeyId
        : (rawKeyId is num ? rawKeyId.toInt() : null);
    if (keyId == null || keyId <= 0) return null;
    final key =
        LogicalKeyboardKey.findKeyByKeyId(keyId) ?? LogicalKeyboardKey(keyId);
    if (isModifierOnlyKey(key)) return null;
    return ShortcutCombo(
      key,
      ctrl: json['ctrl'] == true,
      alt: json['alt'] == true,
      shift: json['shift'] == true,
    );
  }

  static bool isModifierOnlyKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.controlLeft ||
        key == LogicalKeyboardKey.controlRight ||
        key == LogicalKeyboardKey.control ||
        key == LogicalKeyboardKey.altLeft ||
        key == LogicalKeyboardKey.altRight ||
        key == LogicalKeyboardKey.alt ||
        key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight ||
        key == LogicalKeyboardKey.shift ||
        key == LogicalKeyboardKey.metaLeft ||
        key == LogicalKeyboardKey.metaRight ||
        key == LogicalKeyboardKey.meta;
  }

  static String keyLabel(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      return 'Enter';
    }
    if (key == LogicalKeyboardKey.space) return 'Space';
    if (key == LogicalKeyboardKey.delete) return 'Del';
    if (key == LogicalKeyboardKey.backspace) return 'Bksp';
    if (key == LogicalKeyboardKey.escape) return 'Esc';
    if (key == LogicalKeyboardKey.tab) return 'Tab';
    if (key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.add ||
        key == LogicalKeyboardKey.numpadAdd) {
      return '+';
    }
    if (key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      return '-';
    }
    if (key == LogicalKeyboardKey.slash) return '/';
    if (key == LogicalKeyboardKey.arrowUp) return '↑';
    if (key == LogicalKeyboardKey.arrowDown) return '↓';
    if (key == LogicalKeyboardKey.arrowLeft) return '←';
    if (key == LogicalKeyboardKey.arrowRight) return '→';

    final raw = key.keyLabel;
    if (raw.isEmpty) return '?';
    if (raw.length == 1) return raw.toUpperCase();
    return raw;
  }
}

Map<PosShortcutAction, ShortcutCombo> createDefaultShortcuts() {
  return {
    // Catalog
    PosShortcutAction.focusSearch: const ShortcutCombo(LogicalKeyboardKey.f1),
    PosShortcutAction.addSelectedProduct:
        const ShortcutCombo(LogicalKeyboardKey.enter),
    PosShortcutAction.weightSelectedProduct:
        const ShortcutCombo(LogicalKeyboardKey.keyW),
    PosShortcutAction.toggleWeightedOnly:
        const ShortcutCombo(LogicalKeyboardKey.keyB, alt: true),
    PosShortcutAction.resetFilters:
        const ShortcutCombo(LogicalKeyboardKey.keyX, alt: true),

    // Categories
    PosShortcutAction.catAll:
        const ShortcutCombo(LogicalKeyboardKey.keyQ, alt: true),
    PosShortcutAction.catSayur:
        const ShortcutCombo(LogicalKeyboardKey.keyA, alt: true),
    PosShortcutAction.catBuahUmbi:
        const ShortcutCombo(LogicalKeyboardKey.keyS, alt: true),
    PosShortcutAction.catLauk:
        const ShortcutCombo(LogicalKeyboardKey.keyL, alt: true),
    PosShortcutAction.catSembako:
        const ShortcutCombo(LogicalKeyboardKey.keyR, alt: true),
    PosShortcutAction.catMinuman:
        const ShortcutCombo(LogicalKeyboardKey.keyM, alt: true),

    // Cart & Checkout
    PosShortcutAction.checkout: const ShortcutCombo(LogicalKeyboardKey.f2),
    PosShortcutAction.focusCustomer: const ShortcutCombo(LogicalKeyboardKey.f3),
    PosShortcutAction.focusDiscount: const ShortcutCombo(LogicalKeyboardKey.f4),
    PosShortcutAction.removeDiscount:
        const ShortcutCombo(LogicalKeyboardKey.f4, shift: true),
    PosShortcutAction.increaseQty:
        const ShortcutCombo(LogicalKeyboardKey.equal),
    PosShortcutAction.decreaseQty:
        const ShortcutCombo(LogicalKeyboardKey.minus),
    PosShortcutAction.editCartWeight:
        const ShortcutCombo(LogicalKeyboardKey.keyT, alt: true),
    PosShortcutAction.removeCartItem:
        const ShortcutCombo(LogicalKeyboardKey.delete),

    // Cashier Actions
    PosShortcutAction.holdOrder: const ShortcutCombo(LogicalKeyboardKey.f5),
    PosShortcutAction.openHeldOrders:
        const ShortcutCombo(LogicalKeyboardKey.f6),
    PosShortcutAction.openHistory: const ShortcutCombo(LogicalKeyboardKey.f7),
    PosShortcutAction.openKiosPicker:
        const ShortcutCombo(LogicalKeyboardKey.f8),
    PosShortcutAction.openScanner: const ShortcutCombo(LogicalKeyboardKey.f9),
    PosShortcutAction.openAccount: const ShortcutCombo(LogicalKeyboardKey.f10),
    PosShortcutAction.clearCart: const ShortcutCombo(LogicalKeyboardKey.f11),
    PosShortcutAction.openShortcuts:
        const ShortcutCombo(LogicalKeyboardKey.f12),

    // Navigation
    PosShortcutAction.navPos:
        const ShortcutCombo(LogicalKeyboardKey.digit1, ctrl: true),
    PosShortcutAction.navProducts:
        const ShortcutCombo(LogicalKeyboardKey.digit2, ctrl: true),
    PosShortcutAction.navStock:
        const ShortcutCombo(LogicalKeyboardKey.digit3, ctrl: true),
    PosShortcutAction.navWarehouseRequests:
        const ShortcutCombo(LogicalKeyboardKey.digit4, ctrl: true),
    PosShortcutAction.navWarehouseStock:
        const ShortcutCombo(LogicalKeyboardKey.digit5, ctrl: true),
    PosShortcutAction.navDailyReport:
        const ShortcutCombo(LogicalKeyboardKey.digit6, ctrl: true),
  };
}
