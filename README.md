# Sayur Segar POS — Aplikasi Kasir Desktop (`bakul-desktop`)

Aplikasi **Point of Sale (POS) Desktop** modern untuk operasional **Kios Sayur Segar & Retail Sembako**, dibangun menggunakan **Flutter Desktop** untuk **Windows** dan **macOS**.

Dirancang khusus untuk kecepatan kerja kasir dengan dukungan penuh **barcode scanner (termasuk barcode timbangan digital)**, **pintasan keyboard yang dapat dikustomisasi**, **arsitektur Offline-First dengan Asynchronous Sync Engine**, **multi-kios**, serta **kontrol akses berbasis role (Kasir & Admin)**.

---

## Daftar Isi

1. [Gambaran Umum & Keunggulan](#1-gambaran-umum--keunggulan)
2. [Teknologi & Dependensi](#2-teknologi--dependensi)
3. [Kontrol Akses Berbasis Role (RBAC)](#3-kontrol-akses-berbasis-role-rbac)
4. [Fitur & Modul Aplikasi](#4-fitur--modul-aplikasi)
5. [Arsitektur Offline-First & Sync Engine](#5-arsitektur-offline-first--sync-engine)
6. [Integrasi API v1 (`bakul-backend-web`)](#6-integrasi-api-v1-bakul-backend-web)
7. [Daftar Pintasan Keyboard (Shortcuts)](#7-daftar-pintasan-keyboard-shortcuts)
8. [Struktur Proyek](#8-struktur-proyek)
9. [Prasyarat & Cara Menjalankan](#9-prasyarat--cara-menjalankan)
10. [Panduan Build (Windows & macOS)](#10-panduan-build-windows--macos)
11. [Pengujian & Kualitas Kode](#11-pengujian--kualitas-kode)
12. [Optimasi Performa Desktop](#12-optimasi-performa-desktop)
13. [Lisensi & Kredit](#13-lisensi--kredit)

---

## 1. Gambaran Umum & Keunggulan

- **Desain Desktop Modern (WhatsApp Desktop / L-Frame Style):** Topbar dan sidebar rail ikon menyatu mulus dengan workspace konten bersudut membulat (*rounded sheet*), ergonomis untuk layar desktop maupun laptop MacBook/Windows.
- **Zero-Mouse Cashier Workflow:** Hampir seluruh alur kasir — pencarian, navigasi katalog dengan panah & auto-scroll, input berat/nominal, pilih customer, diskon, checkout, hingga cetak struk — dapat dijalankan tanpa menyentuh mouse.
- **Offline-First & Tahan Putus Koneksi:** Transaksi penjualan dan pendaftaran customer baru tetap dapat diproses saat internet/server terputus, tersimpan aman di disk lokal (atomic JSON write), lalu otomatis disinkronkan secara FIFO saat koneksi kembali pulih.
- **Multi-Kios:** Mendukung pemilihan lokasi kios aktif saat login pertama dan pergantian kios kapan saja melalui topbar.
- **Cross-Platform Native Desktop:** Siap dikompilasi untuk **Windows (`sayur_segar_pos.exe`)** dan **macOS (`.app`)** dengan ikon aplikasi native, judul jendela kustom, serta native OS file picker untuk unggah foto produk.

---

## 2. Teknologi & Dependensi

| Komponen | Teknologi / Paket | Keterangan |
|---|---|---|
| **Framework** | Flutter Desktop (SDK Dart `^3.14.0`) | Target platform `windows` dan `macos` |
| **UI Kit** | `material_ui: ^1.1.0` | Komponen UI Material terbaru |
| **HTTP Client** | `dio: ^5.8.0` | REST API client, interceptor Bearer token, timeout, & deteksi 401 |
| **Local Metadata** | `shared_preferences: ^2.5.3` | Penyimpanan sesi token, preferensi interval refresh, & URL server |
| **Local Cache Storage** | `path_provider: ^2.1.5` | Direktori `Application Support` untuk cache master & antrean offline |
| **State Management** | `ChangeNotifier` (`PosController`) | Ringan, reaktif, dan bebas boilerplate |
| **Desktop File Picker** | `DesktopImagePicker` (`dart:io` native) | PowerShell `OpenFileDialog` (Windows) & `osascript` (macOS) tanpa plugin tambahan |

---

## 3. Kontrol Akses Berbasis Role (RBAC)

Aplikasi menerapkan pembatasan akses ketat sejak proses login (`POST /auth/login`):

| Fitur / Modul | Role `Kasir` | Role `Admin` | Role `Gudang` |
|---|:---:|:---:|:---:|
| Login ke Aplikasi Desktop POS | Diizinkan | Diizinkan | **Ditolak (Blokir)** |
| Transaksi Kasir (POS), Timbangan, Diskon, Struk | Ya | Ya | Tidak |
| Pilih Kios Aktif & Ganti Kios | Ya | Ya | Tidak |
| Pilih, Tambah & Edit Customer | Ya | Ya | Tidak |
| Riwayat Transaksi & Cetak Ulang Struk | Ya | Ya | Tidak |
| Cek Harga & Data Produk Kios | Lihat Saja | **Tambah, Edit, Aktif/Nonaktif, Hapus, Upload Foto** | Tidak |
| Stok Kios | Lihat Saja + **Minta Gudang** | **Input Restok, Opname, Susut, Riwayat Mutasi** + Minta Gudang | Tidak |
| Permintaan Barang ke Gudang | Ya | Ya | Tidak |
| Pantau Stok Gudang Pusat | Lihat Saja + **Minta ke Kios** | Lihat + Minta ke Kios + Penyesuaian | Tidak |
| Laporan Kasir Harian | Transaksi Sendiri | **Semua Kasir + Dropdown Filter Kasir** | Tidak |

> **Catatan:** Akun dengan role `Gudang` diarahkan menggunakan aplikasi Web Backoffice (`bakul-backend-web`).

### Akun Demo (Mode Demo / Pengujian Lokal)

Saat dijalankan dalam `useDemoMode: true` (misalnya pada widget test), tersedia akun demo berikut:

| Username | Password | Role | Perilaku |
|---|---|---|---|
| `kasir` | `123` | `Kasir` | Masuk mode Kasir Kios |
| `andi` | `123` | `Kasir` | Kasir alternatif untuk uji filter laporan |
| `admin` | `123` | `Admin` | Akses penuh Admin (Master Produk, Input Stok Kios, Filter Kasir) |
| `gudang` | `123` | `Gudang` | Ditolak masuk dengan pesan validasi role |

---

## 4. Fitur & Modul Aplikasi

### A. Autentikasi, Kios & Akun
1. **Layar Login (`LoginScreen`)**
   - Desain split 2-kolom dengan brand showcase di kiri dan form login modern di kanan.
   - Indikator status koneksi real-time **`Connected` / `Disconnected`** di pojok kanan atas.
   - Validasi akun role `gudang` otomatis ditolak dengan alert informatif.
2. **Pemilih Kios Aktif (`KiosPickerModal`)**
   - Otomatis tampil saat pertama kali login (wajib pilih kios sebelum mulai transaksi).
   - Dapat diganti sewaktu-waktu lewat pill **Kios Aktif** di topbar (disertai peringatan jika keranjang belanja masih berisi item).
3. **Menu Akun Saya (`AccountModal`)**
   - Dapat diakses lewat pill nama pegawai di topbar atau avatar pojok kiri bawah.
   - Menampilkan **Info Pegawai** (nama, username, email, role, kios aktif, status koneksi), form **Ganti Password** (`PUT /auth/password`), dan tombol **Logout** (`POST /auth/logout`).
4. **Status Koneksi, Sinkronisasi & Sesi 401 (`ConnectionStatusPill`, `SessionExpiredModal`)**
   - Pill topbar menampilkan status `Connected`, `Syncing...`, `Disconnected`, atau `Sesi 401`, lengkap dengan badge jumlah transaksi yang menunggu sinkronisasi.
   - Klik pill untuk membuka panel detail sinkronisasi, interval refresh master data (`1`, `5`, `10`, `15`, `30` menit), paksa sinkron ulang antrean, atau coba ulang transaksi gagal.
   - Dialog **Sesi Berakhir (401)** muncul otomatis ketika token kedaluwarsa dan mengarahkan pengguna login kembali dengan aman.

### B. 6 Halaman Utama Sidebar
1. **Kasir Kios / POS (`Ctrl+1`)**
   - **Hero Search & Barcode Bar:** Pencarian cepat nama/SKU/barcode + dukungan **Barcode Scanner** fisik maupun simulasi, termasuk parsing **barcode timbangan digital EAN-13 prefix `20` / `21` (berat gram) dan `22` (harga nominal)**.
   - **Filter Kategori & Toggle Khusus Timbangan:** Filter cepat kategori produk dan filter khusus barang timbangan (`kg`).
   - **Modal Timbangan Digital (`WeightModal`):** 3 mode input — **Input Berat (`kg`)**, **Input Gram (`g`)**, dan **Beli Nominal (`Rp`)** dengan chip preset cepat.
   - **Panel Keranjang (`CartPanel`):** Pemilih Customer (`F3`, default **Pelanggan Umum**), kolom **Catatan Transaksi**, tombol **Diskon** (nominal `Rp` atau persentase `%`), stepper qty satuan / `±250g`, fitur **Tahan Pesanan (Draft)** (`F5`/`F6`), dan tombol checkout **Bayar Sekarang (`F2`)**.
   - **Modal Pembayaran Dinamis (`PaymentModal`):** Daftar metode pembayaran dinamis dari server (`GET /metode-pembayaran`) seperti Tunai, QRIS Kios, Transfer BCA, Transfer Mandiri, Debit EDC. Metode tunai menampilkan kalkulator kembalian & chip uang cepat; metode non-tunai menampilkan **`no_rekening`**, atas nama rekening, dan tombol **Salin**.
   - **Struk Thermal 80mm (`ReceiptModal`):** Pratinjau struk lengkap (logo, kios, no. invoice, kasir, pelanggan, catatan, rincian item, diskon, metode bayar/kembalian) dengan shortcut cetak (`P` / `Ctrl+P`).
2. **Data Produk Kios (`Ctrl+2`)**
   - **Kasir:** Cek harga jual, satuan/timbangan, barcode, SKU, dan stok kios aktif (*read-only*).
   - **Admin:** Tambah produk baru (`ProductFormModal`), edit produk, unggah foto produk dari file lokal atau URL, aktif/nonaktifkan produk di kasir, atur stok, dan hapus produk.
3. **Stok Kios (`Ctrl+3`)**
   - 4 kartu KPI (Stok Aman, Stok Menipis, Stok Habis, Nilai Persediaan) + progress bar tingkat stok vs batas minimum.
   - **Kasir:** Monitoring stok kios + tombol cepat **`Minta Gudang`** dan **`Minta Kritis`**.
   - **Admin:** Tambah/atur stok kios (**`+ Restok`**, **`Atur`** opname/susut via `StockAdjustModal`) serta tab **Riwayat Mutasi**.
4. **Permintaan Barang Gudang (`Ctrl+4`)**
   - Buat permintaan barang ke gudang (`WarehouseRequestModal`), fitur **Isi Otomatis Barang Kritis**, prioritas (*Mendesak* / *Normal*), pelacakan status (*Menunggu* → *Dikirim* → *Diterima*), dan penerimaan barang ke stok kios.
5. **Stok Gudang Pusat (`Ctrl+5`)**
   - Pantau ketersediaan stok gudang pusat per zona simpan (*Chiller*, *Rak Kering*, *Sembako*) dan kode rak, lengkap dengan tombol **`Minta ke Kios`**.
6. **Laporan Kasir Harian (`Ctrl+6`)**
   - Pemilih tanggal interaktif (`<` / Kalender / `>` / Hari Ini).
   - Dropdown **Filter Kasir** khusus untuk role **Admin**.
   - Filter metode pembayaran dinamis, 4 kartu KPI omzet, grafik **Komposisi Metode Pembayaran**, daftar **Produk Terlaris**, dan tabel transaksi dengan tombol **Lihat Struk**.

### C. Modal Pendukung Lainnya
- **Riwayat Transaksi (`HistoryModal`, `F7`):** Filter tanggal (Semua / Hari Ini / Pilih Tanggal), pencarian no. invoice/customer, pagination, dan muat detail struk via `GET /penjualan/{id}`.
- **Pemilih & Kelola Customer (`CustomerPickerModal`, `F3`):** Cari customer, pilih cepat *Pelanggan Umum*, tambah customer baru, dan edit data customer (nama, no. HP, alamat).
- **Pesanan Ditahan (`HeldOrdersModal`, `F6`):** Simpan keranjang sementara ke draft per kios dan lanjutkan kembali kapan saja.
- **Scanner Modal (`ScannerModal`, `F9`):** Pengaturan bunyi beep scanner dan panel simulasi uji scan barcode satuan & timbangan.
- **Kustomisasi Pintasan Keyboard (`ShortcutsModal`, `F12` atau ikon `?`):** Rekam ulang tombol pintasan secara langsung (*live key recorder*) dengan deteksi konflik otomatis dan tombol reset default.

---

## 5. Arsitektur Offline-First & Sync Engine

Aplikasi memakai pola **Repository + Local Cache + Asynchronous Sync Engine**:

```text
UI Widgets / Screens
        │
        ▼
  PosController (ChangeNotifier)
        │
        ├──► SyncEngine (FIFO Queue + Periodic Master Refresh)
        │         │
        │         ├──► LocalStorage (DiskLocalStorage / MemoryLocalStorage)
        │         │      ├── SharedPreferences (token, user, activeKios, serverUrl, interval)
        │         │      └── Atomic JSON Files (bakul_pos_cache/)
        │         │            ├── kios_list.json
        │         │            ├── payment_methods.json
        │         │            ├── customers.json
        │         │            ├── products_<kiosId>.json
        │         │            ├── pending_customers.json
        │         │            ├── pending_transactions.json
        │         │            ├── transactions_cache.json
        │         │            └── held_orders.json
        │         │
        │         └──► PosRepository
        │                ├── ApiPosRepository (Production -> Dio ApiClient)
        │                └── MockPosRepository (Demo & Automated Tests)
```

### Alur Kerja Sinkronisasi
1. **Checkout Instan (Offline-Capable):** Saat kasir menyelesaikan pembayaran, transaksi langsung ditulis secara atomic (`*.tmp` → `rename`) ke `pending_transactions.json`, stok lokal dikurangi secara optimis agar tidak *oversell*, dan struk langsung tampil tanpa menunggu jaringan.
2. **Background Flush (FIFO):** `SyncEngine` mem-flush antrean `pending_customers` terlebih dahulu (serta me-remap `customerId` lokal ke ID server), lalu mengirim `pending_transactions` secara berurutan ke `POST /penjualan`.
3. **Retry Otomatis:** Jika jaringan terputus atau timeout, retry berjalan otomatis setiap **15 detik** (`ApiConfig.syncRetryInterval`). Jika server menolak permanen (misal `422` stok kurang), transaksi ditandai `failed` beserta pesan error dari server agar dapat ditinjau/diulang manual.
4. **Auto-Refresh Master Data:** Master data (kios, barang & stok kios, metode pembayaran, customer) disegarkan berkala (default **5 menit**, dapat diatur ke `1`, `5`, `10`, `15`, atau `30` menit) dengan tetap mempertahankan pengurangan stok dari transaksi offline yang belum tersinkron.

---

## 6. Integrasi API v1 (`bakul-backend-web`)

Konfigurasi default berada di [`lib/config/api_config.dart`](lib/config/api_config.dart):
- **Default Base URL:** `ApiConfig.defaultBaseUrl`
- **Timeouts:** Connect `8s`, Receive `15s`, Send `15s`
- **Auth Header:** `Authorization: Bearer <token>` (otomatis disisipkan oleh `Dio` interceptor)

### Daftar Endpoint yang Digunakan (`lib/services/api_client.dart`)

| Modul | Method | Endpoint | Fungsi |
|---|---|---|---|
| **Auth** | `POST` | `/auth/login` | Login pegawai (`email`, `password`, `perangkat`) |
| **Auth** | `GET` | `/auth/me` | Ambil profil pegawai & cek validitas token / ping server |
| **Auth** | `PUT` | `/auth/password` | Ubah password pegawai |
| **Auth** | `POST` | `/auth/logout` | Revoke token sesi |
| **Master** | `GET` | `/kios` | Ambil daftar seluruh kios aktif (auto-paginated) |
| **Master** | `GET` | `/metode-pembayaran` | Ambil daftar metode pembayaran & `no_rekening` |
| **Produk** | `GET` | `/barang?id_lokasi={kiosId}` | Ambil katalog & stok produk per kios |
| **Produk** | `GET` | `/barang/barcode/{code}?id_lokasi={kiosId}` | Cari barang langsung berdasarkan barcode |
| **Produk (Admin)** | `POST` | `/barang` | Tambah master produk baru |
| **Produk (Admin)** | `PUT` | `/barang/{id}` | Perbarui data produk |
| **Produk (Admin)** | `DELETE` | `/barang/{id}` | Hapus produk |
| **Produk (Admin)** | `POST` | `/barang/{id}/gambar` | Unggah gambar produk (`multipart/form-data`) |
| **Customer** | `GET` | `/customer` | Ambil/cari daftar customer |
| **Customer** | `POST` | `/customer` | Tambah customer baru |
| **Customer** | `PUT` | `/customer/{id}` | Perbarui data customer |
| **Penjualan** | `POST` | `/penjualan` | Simpan transaksi penjualan |
| **Penjualan** | `GET` | `/penjualan` | Riwayat transaksi (filter tanggal `dari`/`sampai`, cari `q`, pagination) |
| **Penjualan** | `GET` | `/penjualan/{id}` | Detail lengkap transaksi & item struk |
| **Laporan** | `GET` | `/laporan/kasir-harian` | Rekap laporan kasir harian (`tanggal`, opsional `id_user` untuk Admin) |

---

## 7. Daftar Pintasan Keyboard (Shortcuts)

Semua pintasan di bawah ini dapat **dikustomisasi langsung oleh pengguna** melalui tombol **`F12`** atau ikon **`?`** di pojok kiri bawah sidebar.

### Pencarian & Katalog
| Shortcut Default | Aksi |
|---|---|
| `F1` / `Ctrl+F` / `/` | Fokus kolom pencarian & scan barcode |
| `↑` `↓` `←` `→` | Navigasi grid produk (auto-scroll otomatis) |
| `Enter` | Tambahkan produk yang disorot ke keranjang |
| `W` | Buka modal timbangan pada produk yang disorot |
| `Alt+B` | Toggle filter *Khusus Timbangan* |
| `Alt+X` | Reset filter & pencarian |
| `Esc` | Bersihkan pencarian / keluar dari fokus input |

### Kategori Cepat
| Shortcut Default | Kategori |
|---|---|
| `Alt+Q` | Semua Kategori |
| `Alt+A` | Sayur Segar |
| `Alt+S` | Buah & Umbi |
| `Alt+L` | Lauk & Segar |
| `Alt+R` | Sembako & Retail |
| `Alt+M` | Minuman & Lainnya |

### Keranjang & Checkout
| Shortcut Default | Aksi |
|---|---|
| `F2` | Bayar Sekarang (buka Modal Pembayaran) |
| `F3` | Buka Pemilih / Kelola Customer |
| `F4` | Atur Diskon Belanja |
| `Shift+F4` | Hapus Diskon aktif |
| `Alt+↑` / `Alt+↓` | Pilih item di daftar keranjang (auto-scroll) |
| `+` / `=` | Tambah qty item keranjang (+1 satuan / +250g) |
| `-` | Kurangi qty item keranjang (-1 satuan / -250g) |
| `Alt+T` | Ubah berat item timbangan di keranjang |
| `Del` / `Ctrl+Backspace` | Hapus item keranjang yang terpilih |

### Aksi Kasir, Modal & Navigasi Halaman
| Shortcut Default | Aksi |
|---|---|
| `F5` | Tahan pesanan saat ini ke Draft |
| `F6` | Lihat daftar Pesanan Ditahan |
| `F7` | Buka Riwayat Transaksi |
| `F8` | Buka Dialog Ganti Kios Aktif |
| `F9` | Pengaturan & Tes Barcode Scanner |
| `F10` | Buka Menu Akun Saya |
| `F11` | Kosongkan Keranjang |
| `F12` | Pengaturan & Kustomisasi Pintasan Keyboard |
| `Ctrl+1` | Halaman Kasir Kios (POS) |
| `Ctrl+2` | Halaman Data Produk Kios |
| `Ctrl+3` | Halaman Stok Kios |
| `Ctrl+4` | Halaman Permintaan Barang Gudang |
| `Ctrl+5` | Halaman Stok Gudang Pusat |
| `Ctrl+6` | Halaman Laporan Kasir Harian |

> **Shortcut di dalam Modal Pembayaran:** `Alt+1..5` pilih metode pembayaran, `F1` / `Alt+P` isi Uang Pas, `F2` / `Enter` selesaikan transaksi.
> **Shortcut di dalam Modal Struk:** `P` / `Ctrl+P` cetak struk, `Enter` / `Space` mulai transaksi baru.

---

## 8. Struktur Proyek

```text
bakul-desktop/
├── assets/
│   └── images/
│       ├── logo-sayur-segar.png          # Logo horizontal utama (topbar, login, struk)
│       └── icon-sayur-segar.png          # Emblem ikon kotak (brand badge & native icon)
├── lib/
│   ├── main.dart                         # Entry point aplikasi (SayurSegarPosApp)
│   ├── config/
│   │   └── api_config.dart               # Konfigurasi baseUrl, timeout, & interval sync
│   ├── data/
│   │   └── default_products.dart         # Data demo produk, user, kios, customer, & transaksi
│   ├── models/
│   │   ├── api_dtos.dart                 # DTO parser JSON untuk seluruh response API v1
│   │   ├── pos_models.dart               # Model domain utama (Product, CartItem, TransactionRecord, dll.)
│   │   └── shortcut_config.dart          # Definisi aksi & key-binding shortcut keyboard
│   ├── repositories/
│   │   ├── pos_repository.dart           # Kontrak abstrak PosRepository
│   │   ├── api_pos_repository.dart       # Implementasi produksi (REST API v1)
│   │   └── mock_pos_repository.dart      # Implementasi demo & pengujian
│   ├── services/
│   │   ├── api_client.dart               # Dio HTTP client + Bearer token & 401 interceptor
│   │   ├── api_exception.dart            # Normalisasi error jaringan, validasi 422, 401, & server
│   │   ├── local_storage.dart            # DiskLocalStorage (atomic JSON + SharedPreferences) & MemoryLocalStorage
│   │   └── sync_engine.dart              # Offline-first FIFO queue & scheduled master refresh
│   ├── state/
│   │   └── pos_controller.dart           # Controller state utama aplikasi (auth, POS, sync, stok, gudang)
│   ├── theme/
│   │   └── pos_theme.dart                # Palet warna Emerald & gaya tipografi desktop
│   ├── utils/
│   │   ├── desktop_image_picker.dart     # Native OS file picker (Windows PowerShell & macOS AppleScript)
│   │   └── formatters.dart               # Format Rupiah, desimal berat, tanggal/jam Indonesia
│   ├── screens/
│   │   ├── login_screen.dart             # Layar Login 2-kolom + status koneksi Connected/Disconnected
│   │   └── pos_screen.dart               # Shell utama (Auth Gate, TopBar, NavRail, Workspace, Shortcuts)
│   └── widgets/
│       ├── cart_panel.dart               # Panel keranjang, pemilih customer, catatan, & diskon
│       ├── catalog_section.dart          # Katalog produk responsif dengan keyboard auto-scroll
│       ├── connection_status_pill.dart   # Indikator koneksi & modal detail antrean sinkronisasi
│       ├── daily_report_page.dart        # Laporan Kasir Harian + date picker & filter kasir admin
│       ├── desktop_nav_rail.dart         # Sidebar ikon-only 6 halaman + ? shortcut + avatar akun
│       ├── pos_topbar.dart               # Topbar fleksibel (logo, judul, kios, akun, koneksi, aksi)
│       ├── product_avatar.dart           # Avatar produk (foto lokal/network + monogram fallback)
│       ├── product_card.dart             # Kartu produk di katalog POS
│       ├── products_page.dart            # Halaman Data Produk Kios (Admin CRUD / Kasir Read-Only)
│       ├── search_hero_bar.dart          # Kolom pencarian & scan barcode utama
│       ├── smooth_scroll_view.dart       # Smooth 60fps desktop mouse-wheel ScrollController
│       ├── stock_page.dart               # Halaman Stok Kios (Admin input stok / Kasir pantau & minta)
│       ├── toast_overlay.dart            # Notifikasi toast bawah-tengah
│       ├── warehouse_requests_page.dart  # Halaman Permintaan Barang ke Gudang
│       ├── warehouse_stock_page.dart     # Halaman Pantau Stok Gudang Pusat
│       └── modals/
│           ├── account_modal.dart            # Menu Akun Saya (Profil, Ganti Password, Logout)
│           ├── charge_adjustment_modal.dart  # Modal Diskon (Rp / %)
│           ├── customer_picker_modal.dart    # Modal Pilih, Tambah & Edit Customer
│           ├── held_orders_modal.dart        # Modal Daftar Pesanan Ditahan (Draft)
│           ├── history_modal.dart            # Modal Riwayat Transaksi (Filter Tgl, Cari, Pagination)
│           ├── kios_picker_modal.dart        # Modal Pilih / Ganti Kios Aktif
│           ├── modal_shell.dart              # Shell modal ringan (FadeTransition + RepaintBoundary)
│           ├── payment_modal.dart            # Modal Pembayaran Dinamis + Info No. Rekening
│           ├── product_form_modal.dart       # Modal Tambah/Edit Produk + Upload Foto
│           ├── receipt_modal.dart            # Modal Struk Thermal 80mm
│           ├── scanner_modal.dart            # Modal Pengaturan & Simulasi Barcode Scanner
│           ├── server_settings_modal.dart    # Modal Pengaturan & Ping Server URL
│           ├── session_expired_modal.dart    # Dialog Sesi Berakhir (401)
│           ├── shortcuts_modal.dart          # Modal Kustomisasi Pintasan Keyboard
│           ├── stock_adjust_modal.dart       # Modal Restok / Susut / Opname Stok (Admin)
│           ├── warehouse_request_modal.dart  # Modal Buat Permintaan Barang ke Gudang
│           └── weight_modal.dart             # Modal Timbangan (kg / gram / nominal Rp)
├── windows/                              # Konfigurasi runner, CMake, & ikon aplikasi Windows
├── macos/                                # Konfigurasi runner, MainFlutterWindow.swift, & AppIcon macOS
└── test/
    ├── offline_sync_and_api_test.dart    # Unit & integration test SyncEngine, LocalStorage & API DTO
    └── widget_test.dart                  # Automated widget tests & pengujian alur end-to-end
```

---

## 9. Prasyarat & Cara Menjalankan

### Prasyarat
- **Flutter SDK** `>= 3.24` (diuji pada Flutter `3.50.0` / Dart `3.14.0`)
- **Windows:** Visual Studio 2022 dengan workload *Desktop development with C++* (aktifkan **Windows Developer Mode** jika menjalankan build dengan plugin symlink seperti `shared_preferences` / `path_provider`).
- **macOS:** Xcode terbaru + CocoaPods (`sudo gem install cocoapods` atau `brew install cocoapods`).

### Instalasi Dependensi
```bash
flutter pub get
```

### Menjalankan Aplikasi di Desktop

**Windows:**
```bash
# Mode Debug (mendukung Hot Reload 'r' & Hot Restart 'R')
flutter run -d windows

# Mode Profile / Release (performa penuh AOT 60fps+)
flutter run -d windows --profile
```

**macOS:**
```bash
flutter run -d macos

# Mode Profile / Release
flutter run -d macos --profile
```

---

## 10. Panduan Build (Windows & macOS)

### Build Release untuk Windows
```bash
flutter build windows --release
```
Hasil build tersedia di:
```text
build/windows/x64/runner/Release/sayur_segar_pos.exe
```
*(Salin seluruh isi folder `Release/` termasuk file `.dll` dan folder `data/` saat mendistribusikan aplikasi.)*

### Build Release untuk macOS
```bash
flutter build macos --release
```
Hasil bundle aplikasi tersedia di:
```text
build/macos/Build/Products/Release/bakul_desktop.app
```

---

## 11. Pengujian & Kualitas Kode

Jalankan static analysis dan widget test untuk memastikan seluruh kode bebas error:

```bash
# Static analysis (harus 0 issues)
flutter analyze

# Menjalankan seluruh automated widget & integration tests
flutter test
```

---

## 12. Optimasi Performa Desktop

Beberapa optimasi khusus desktop yang diterapkan agar UI tetap mulus pada 60fps+:
- **Smooth Mouse-Wheel Scroll (`SmoothDesktopScrollController`):** Menginterpolasi guliran roda mouse diskrit di Windows agar halus sambil mempertahankan gesture trackpad native macOS.
- **Zero-Lag Modal Shell (`PosModalShell`):** Menggunakan `FadeTransition` GPU-composited pada `RepaintBoundary` tanpa `BackdropFilter` maupun `ScaleTransition` berulang, serta `Clip.hardEdge`.
- **Isolated Hover State:** Menggunakan `ValueNotifier<bool>` + `ValueListenableBuilder(child: ...)` pada kartu produk dan baris tabel agar hover tidak memicu rebuild widget anak.
- **Pre-Sorted & Bounded List Cache:** Daftar produk di modal permintaan gudang disortir sekali saat dibuka dengan `itemExtent` tetap dan `scrollCacheExtent` terukur.

---

## 13. Lisensi & Kredit

- **Aplikasi:** Sayur Segar POS — Kasir Retail (`bakul-desktop`)
- **Build Version:** `1.0.0`
- **Dikembangkan oleh:** **Powered By BomiDev**
