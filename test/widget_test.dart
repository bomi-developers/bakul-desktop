import 'package:bakul_desktop/main.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Login guard (rejects gudang), Kios picker, Cashier POS flow, Read-Only pages, Account & 401 modal',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SayurSegarPosApp(useDemoMode: true));
      await tester.pump(const Duration(milliseconds: 100));

      // 1. Starts on Login Screen with Connected/Disconnected pill (no Server URL config & no demo buttons)
      expect(find.text('Masuk ke Kasir Kios'), findsOneWidget);
      expect(find.byKey(const ValueKey('btn_login_connection_status')), findsOneWidget);
      expect(find.text('Connected'), findsWidgets);
      expect(find.text('Kasir (kasir)'), findsNothing);
      expect(find.textContaining('localhost:8000'), findsNothing);
      expect(find.text('Powered By BomiDev'), findsOneWidget);

      // Toggle Connected -> Disconnected -> Connected preview
      await tester.tap(find.byKey(const ValueKey('btn_login_connection_status')));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Disconnected'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('btn_login_connection_status')));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Connected'), findsWidgets);

      // 2. Test Gudang role is blocked from Cashier POS (typed manually)
      await tester.enterText(find.byKey(const ValueKey('input_login_user')), 'gudang');
      await tester.enterText(find.byKey(const ValueKey('input_login_pass')), '123');
      await tester.tap(find.byKey(const ValueKey('btn_login_submit')));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.textContaining('Akses ditolak'), findsOneWidget);
      expect(find.text('Masuk ke Kasir Kios'), findsOneWidget);

      // 3. Login as Kasir manually -> Mandatory Kios Picker appears
      await tester.enterText(find.byKey(const ValueKey('input_login_user')), 'kasir');
      await tester.enterText(find.byKey(const ValueKey('input_login_pass')), '123');
      await tester.tap(find.byKey(const ValueKey('btn_login_submit')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Pilih Kios Aktif'), findsOneWidget);

      await tester.tap(find.text('Mulai Kasir di Kios Ini'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // 4. Verify all 6 sidebar menus visible (including Warehouse Requests & Warehouse Stock)
      expect(find.byKey(const ValueKey('nav_pos')), findsOneWidget);
      expect(find.byKey(const ValueKey('nav_products')), findsOneWidget);
      expect(find.byKey(const ValueKey('nav_stock')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('nav_warehouse_requests')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('nav_warehouse_stock')), findsOneWidget);
      expect(find.byKey(const ValueKey('nav_daily_report')), findsOneWidget);

      // Topbar has Kios pill, Account pill, Connection pill, and NO "+ Produk Baru"; POS catalog has Refresh button
      expect(find.byKey(const ValueKey('btn_topbar_kios')), findsOneWidget);
      expect(find.byKey(const ValueKey('btn_topbar_account')), findsOneWidget);
      expect(find.byKey(const ValueKey('btn_connection_status')), findsOneWidget);
      expect(find.byKey(const ValueKey('btn_pos_refresh')), findsOneWidget);
      expect(find.text('Produk Baru'), findsNothing);

      // Cart Panel hides Tax, Service & duplicate payment chips; shows Customer Picker + Note + Diskon
      expect(find.byKey(const ValueKey('btn_cart_customer_picker')), findsOneWidget);
      expect(find.byKey(const ValueKey('input_cart_note')), findsOneWidget);
      expect(find.byKey(const ValueKey('btn_charge_discount')), findsOneWidget);
      expect(find.byKey(const ValueKey('btn_charge_tax')), findsNothing);
      expect(find.byKey(const ValueKey('btn_charge_service')), findsNothing);
      expect(find.text('QRIS Kios'), findsNothing);

      // 5. Select Customer + Add product + Dynamic Payment Method (Transfer BCA shows no_rekening)
      await tester.tap(find.byKey(const ValueKey('btn_cart_customer_picker')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Pilih & Kelola Customer'), findsOneWidget);
      await tester.tap(find.text('Ibu Sari'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Ibu Sari'), findsOneWidget);

      await tester.tap(find.text('Bayam Hijau Segar'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Subtotal (1 item)'), findsOneWidget);

      await tester.tap(find.text('Bayar Sekarang'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Pembayaran'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('pay_method_pm-bca')));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('8210-4451-90'), findsOneWidget);

      await tester.tap(find.textContaining('Selesaikan & Cetak Struk'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Transaksi Berhasil'), findsOneWidget);
      await tester.tap(find.textContaining('Transaksi Baru'));
      await tester.pump(const Duration(milliseconds: 200));

      // 6. Verify Kasir permissions: Products read-only, Stock cannot input (+ Restok hidden) but can request warehouse
      await tester.tap(find.byKey(const ValueKey('nav_products')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Data Produk Kios'), findsOneWidget);
      expect(find.text('Tambah Produk'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('nav_stock')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Stok Kios'), findsOneWidget);
      expect(find.text('+ Restok'), findsNothing);
      expect(find.text('Minta Gudang'), findsWidgets);

      // Kasir can open Warehouse Requests & monitor Warehouse Stock
      await tester.tap(find.byKey(const ValueKey('nav_warehouse_requests')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Permintaan Barang Gudang'), findsOneWidget);
      await tester.tap(find.text('Minta Barang Kritis'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Buat Permintaan Barang ke Gudang'), findsOneWidget);
      await tester.tap(find.textContaining('Kirim Permintaan'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('#REQ-004'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('nav_warehouse_stock')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Stok Gudang Pusat'), findsOneWidget);
      expect(find.text('Minta ke Kios'), findsWidgets);

      // 7. Open Printer Settings modal from sidebar (macOS & Windows), switch paper size & save
      expect(find.byKey(const ValueKey('nav_printer')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('nav_printer')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.textContaining('Pengaturan Printer'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('paper_size_mm58')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Simpan Pengaturan'));
      await tester.pump(const Duration(milliseconds: 200));

      // 8. Daily Report as Kasir -> calendar strip defaults to today, export buttons visible, print preview lets pick paper & margin
      await tester.tap(find.byKey(const ValueKey('nav_daily_report')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('btn_report_date_picker')), findsOneWidget);
      expect(find.byKey(const ValueKey('btn_report_export_excel')), findsOneWidget);
      expect(find.byKey(const ValueKey('btn_report_export_pdf')), findsOneWidget);
      expect(find.byKey(const ValueKey('btn_report_print')), findsOneWidget);
      expect(find.textContaining('Transaksi Hari Ini'), findsOneWidget);
      expect(find.byKey(const ValueKey('dropdown_report_cashier_filter')), findsNothing);

      // Open Report Print Preview -> switch paper to F4 & margin to Lebar -> print
      await tester.tap(find.byKey(const ValueKey('btn_report_print')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('modal_report_print_preview')), findsOneWidget);
      expect(find.text('Pratinjau Cetak Laporan Harian'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('report_paper_f4')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const ValueKey('report_margin_wide')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('F4 / Folio'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('btn_confirm_print_report')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('modal_report_print_preview')), findsNothing);

      // Open Desktop Date Picker (NOT Android Material DatePicker) & pick 'Kemarin'
      await tester.tap(find.byKey(const ValueKey('btn_report_date_picker')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('modal_desktop_date_picker')), findsOneWidget);
      expect(find.text('Select date'), findsNothing);
      await tester.tap(find.text('Kemarin'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('modal_desktop_date_picker')), findsNothing);
      expect(find.textContaining('Transaksi Hari Ini'), findsNothing);

      // Return to Today via top calendar strip chip
      await tester.tap(find.text('Hari Ini'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Transaksi Hari Ini'), findsOneWidget);

      // Click yesterday in the top calendar strip -> switches away from "Hari Ini" and shows yesterday's data
      final yest = DateTime.now().subtract(const Duration(days: 1));
      final yestKey =
          'cal_day_${yest.year}-${yest.month.toString().padLeft(2, '0')}-${yest.day.toString().padLeft(2, '0')}';
      await tester.tap(find.byKey(ValueKey(yestKey)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Transaksi Hari Ini'), findsNothing);
      expect(find.text('Hari Ini'), findsOneWidget);

      // 8. Account Modal -> Logout (with destructive confirmation dialog) -> Login as Admin -> Daily Report shows Cashier filter
      await tester.tap(find.byKey(const ValueKey('btn_topbar_account')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Akun Saya'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('btn_account_logout')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Keluar dari Akun?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('btn_confirm_logout')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Masuk ke Kasir Kios'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('input_login_user')), 'admin');
      await tester.enterText(find.byKey(const ValueKey('input_login_pass')), '123');
      await tester.tap(find.byKey(const ValueKey('btn_login_submit')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('Mulai Kasir di Kios Ini'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Admin sees "+ Produk Baru" on POS topbar & can add/edit products on ProductsPage
      expect(find.text('Produk Baru'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('nav_products')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Tambah Produk'), findsOneWidget);
      await tester.tap(find.text('Tambah Produk'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Unggah Foto'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pump(const Duration(milliseconds: 200));

      // Admin CAN input kios stock (+ Restok & Atur visible)
      await tester.tap(find.byKey(const ValueKey('nav_stock')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('+ Restok'), findsWidgets);
      expect(find.text('Atur'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('nav_daily_report')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('dropdown_report_cashier_filter')), findsOneWidget);

      // 9. History modal with search & pagination
      await tester.tap(find.text('Riwayat'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('input_history_search')), findsOneWidget);
      expect(find.textContaining('Hal 1 /'), findsOneWidget);
      await tester.tap(find.text('Tutup'));
      await tester.pump(const Duration(milliseconds: 200));

      // 10. Simulate 401 Session Expired modal -> returns cleanly to Login
      await tester.tap(find.byKey(const ValueKey('btn_connection_status')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Simulasi Sesi 401'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Sesi Berakhir (401)'), findsOneWidget);
      await tester.tap(find.text('Login Kembali'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Masuk ke Kasir Kios'), findsOneWidget);

      // Drain toast timers cleanly
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets(
    'Zero-mouse keyboard shortcut flow works on POS Kasir after login',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SayurSegarPosApp(useDemoMode: true));
      await tester.pump(const Duration(milliseconds: 100));

      // Type 'kasir' / '123' -> login + pick kios
      await tester.enterText(find.byKey(const ValueKey('input_login_user')), 'kasir');
      await tester.enterText(find.byKey(const ValueKey('input_login_pass')), '123');
      await tester.tap(find.byKey(const ValueKey('btn_login_submit')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('Mulai Kasir di Kios Ini'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // ArrowRight + Enter adds 2nd product
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Subtotal (1 item)'), findsOneWidget);

      // F2 opens PaymentModal
      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Pembayaran'), findsOneWidget);

      // Enter completes sale
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Transaksi Berhasil'), findsOneWidget);

      // Enter closes receipt
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Keranjang masih kosong'), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
    },
  );
}
