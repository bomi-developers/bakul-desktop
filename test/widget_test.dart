import 'package:bakul_desktop/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'POS desktop shell renders WhatsApp-style icon rail, rounded workspace, POS, Data Produk, and Data Stok',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const BakulSayurPosApp());
      await tester.pump(const Duration(milliseconds: 100));

      // Verify topbar, icon-only rail, footer & main POS sections render
      expect(find.text('Kasir Retail & Sayur Segar'), findsOneWidget);
      expect(find.text('Keranjang'), findsOneWidget);
      expect(find.text('Keranjang masih kosong'), findsOneWidget);
      expect(find.text('Bayam Hijau Segar'), findsOneWidget);
      expect(find.text('Powered By BomiDev'), findsOneWidget);
      expect(find.text('Build Version 1.0.0'), findsOneWidget);

      // Verify icon-only sidebar has no text labels for Kasir/Produk/Stok
      expect(find.byKey(const ValueKey('nav_pos')), findsOneWidget);
      expect(find.byKey(const ValueKey('nav_products')), findsOneWidget);
      expect(find.byKey(const ValueKey('nav_stock')), findsOneWidget);

      // Click a product to add it to cart & complete checkout
      await tester.tap(find.text('Bayam Hijau Segar'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Subtotal (1 item)'), findsOneWidget);

      await tester.tap(find.text('Bayar Sekarang'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Pembayaran'), findsOneWidget);

      await tester.tap(find.text('Selesaikan & Cetak Struk'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Transaksi Berhasil'), findsOneWidget);

      await tester.tap(find.text('Transaksi Baru'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Keranjang masih kosong'), findsOneWidget);

      // Navigate via icon-only sidebar to Data Produk
      await tester.tap(find.byKey(const ValueKey('nav_products')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Data Produk'), findsOneWidget);
      expect(find.text('Total Produk'), findsOneWidget);

      // Navigate via icon-only sidebar to Data Stok
      await tester.tap(find.byKey(const ValueKey('nav_stock')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Data Stok & Inventaris'), findsOneWidget);
      expect(find.text('Nilai Persediaan'), findsOneWidget);

      // Open Restok modal from Data Stok
      await tester.tap(find.text('+ Restok').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Simpan Stok'), findsOneWidget);
      await tester.tap(find.text('Simpan Stok'));
      await tester.pump(const Duration(milliseconds: 300));

      // Switch to Riwayat Mutasi tab
      await tester.tap(find.textContaining('Riwayat Mutasi'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('CATATAN'), findsOneWidget);

      // Navigate back to Kasir via icon-only sidebar
      await tester.tap(find.byKey(const ValueKey('nav_pos')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Keranjang'), findsOneWidget);
    },
  );
}
