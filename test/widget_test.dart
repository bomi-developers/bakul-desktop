import 'package:bakul_desktop/main.dart';
import 'package:bakul_desktop/utils/desktop_image_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'POS desktop shell renders all 6 sidebar pages and supports full interactive flows',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SayurSegarPosApp());
      await tester.pump(const Duration(milliseconds: 100));

      // Verify POS & footer render (without old Kasir Retail & Sayur Segar text)
      expect(find.text('Kasir Retail & Sayur Segar'), findsNothing);
      expect(find.text('Keranjang'), findsOneWidget);
      expect(find.text('Powered By BomiDev'), findsOneWidget);
      expect(find.text('Build Version 1.0.0'), findsOneWidget);

      // Verify all 6 icon-only nav buttons exist
      expect(find.byKey(const ValueKey('nav_pos')), findsOneWidget);
      expect(find.byKey(const ValueKey('nav_products')), findsOneWidget);
      expect(find.byKey(const ValueKey('nav_stock')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('nav_warehouse_requests')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('nav_warehouse_stock')), findsOneWidget);
      expect(find.byKey(const ValueKey('nav_daily_report')), findsOneWidget);

      // 1. Checkout flow on Kasir + Diskon / Tax / Service popup
      await tester.tap(find.text('Bayam Hijau Segar'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Subtotal (1 item)'), findsOneWidget);

      // Open Tax popup from cart footer icon button, pick 11% PPN & apply
      await tester.tap(find.byKey(const ValueKey('btn_charge_tax')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Atur Tax / Pajak (PPN)'), findsOneWidget);
      await tester.tap(find.text('11% (PPN)'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Terapkan (Enter)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Tax / PPN (11%)'), findsOneWidget);

      // Open Service popup, pick 5% & apply
      await tester.tap(find.byKey(const ValueKey('btn_charge_service')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Atur Biaya Service'), findsOneWidget);
      await tester.tap(find.text('5%'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Terapkan (Enter)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Service (5%)'), findsOneWidget);

      await tester.tap(find.text('Bayar Sekarang'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.textContaining('Selesaikan & Cetak Struk'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Transaksi Berhasil'), findsOneWidget);
      await tester.tap(find.textContaining('Transaksi Baru'));
      await tester.pump(const Duration(milliseconds: 300));

      // 2. Data Produk + local image file upload in Produk Baru modal
      await tester.tap(find.byKey(const ValueKey('nav_products')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Data Produk'), findsOneWidget);
      expect(find.text('Total Produk'), findsOneWidget);

      DesktopImagePicker.testPickerOverride = () async =>
          r'D:\Jefri\BakulSayur\bakul-desktop\assets\images\icon-sayur-segar.png';
      addTearDown(() => DesktopImagePicker.testPickerOverride = null);
      await tester.tap(find.text('Tambah Produk'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Unggah Foto'), findsOneWidget);
      await tester.tap(find.text('Unggah Foto'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('icon-sayur-segar.png'), findsOneWidget);
      expect(find.text('Hapus Foto'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // 3. Data Stok Toko
      await tester.tap(find.byKey(const ValueKey('nav_stock')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Data Stok Toko'), findsOneWidget);
      expect(find.text('Nilai Persediaan'), findsOneWidget);

      // 4. Permintaan Barang Gudang
      await tester.tap(find.byKey(const ValueKey('nav_warehouse_requests')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Permintaan Barang Gudang'), findsOneWidget);
      expect(find.text('Stok Toko Kritis'), findsOneWidget);

      await tester.tap(find.text('Minta Barang Kritis'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Buat Permintaan Barang ke Gudang'), findsOneWidget);
      await tester.tap(find.textContaining('Kirim Permintaan'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('#REQ-004'), findsOneWidget);

      // 5. Stok Gudang Pusat
      await tester.tap(find.byKey(const ValueKey('nav_warehouse_stock')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Stok Gudang Pusat'), findsOneWidget);
      expect(find.text('Nilai Aset Gudang'), findsOneWidget);

      // 6. Laporan Transaksi Harian
      await tester.tap(find.byKey(const ValueKey('nav_daily_report')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Laporan Transaksi Harian'), findsOneWidget);
      expect(find.text('Total Omzet Hari Ini'), findsOneWidget);

      await tester.tap(find.text('Lihat Struk').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Transaksi Berhasil'), findsOneWidget);
      await tester.tap(find.textContaining('Transaksi Baru'));
      await tester.pump(const Duration(milliseconds: 300));

      // Back to Kasir
      await tester.tap(find.byKey(const ValueKey('nav_pos')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Keranjang'), findsOneWidget);
    },
  );

  testWidgets(
    'Zero-mouse keyboard shortcut flow works end-to-end on POS Kasir',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SayurSegarPosApp());
      await tester.pump(const Duration(milliseconds: 100));

      // ArrowDown multiple times auto-scrolls the product grid so selected item stays visible
      for (var i = 0; i < 6; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pump(const Duration(milliseconds: 250));
      final gridView = tester.widget<GridView>(find.byType(GridView));
      expect(gridView.controller!.offset, greaterThan(0));

      // ArrowRight selects next item -> Enter adds it to cart
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Subtotal (1 item)'), findsOneWidget);

      // '=' / '+' increments quantity to 2
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('2x'), findsOneWidget);

      // F2 opens Payment Modal -> F2 completes checkout -> Enter closes receipt
      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Pembayaran'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Transaksi Berhasil'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Keranjang masih kosong'), findsOneWidget);

      // Tap the '?' shortcut settings button right above profile avatar
      await tester.tap(find.byKey(const ValueKey('nav_shortcuts')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Pengaturan Pintasan Keyboard POS'), findsOneWidget);

      // Live-customize 'Bayar Sekarang (Checkout)' shortcut from F2 -> Ctrl+B
      await tester.enterText(find.byType(TextField).last, 'Bayar Sekarang');
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('F2').last);
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Tekan...'), findsOneWidget);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump(const Duration(milliseconds: 200));

      // Both the modal badge AND the live Bayar Sekarang button badge update to Ctrl+B
      expect(find.text('Ctrl+B'), findsNWidgets(2));
      expect(find.text('Reset Semua Default'), findsOneWidget);

      await tester.tap(find.text('Selesai'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Pengaturan Pintasan Keyboard POS'), findsNothing);
    },
  );
}
