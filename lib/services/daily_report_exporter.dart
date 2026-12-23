import 'dart:io';
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/pos_models.dart';
import '../utils/formatters.dart';

class DailyReportExportData {
  final DateTime date;
  final String kiosName;
  final String cashierFilterLabel;
  final int totalRevenue;
  final int totalDiscount;
  final int totalTransactions;
  final int averageBasket;
  final int cashTotal;
  final int nonCashTotal;
  final String peakHourLabel;
  final List<({String name, int amount, int pct})> methodBreakdown;
  final List<({String name, int revenue, int count})> topProducts;
  final List<TransactionRecord> transactions;

  const DailyReportExportData({
    required this.date,
    required this.kiosName,
    required this.cashierFilterLabel,
    required this.totalRevenue,
    required this.totalDiscount,
    required this.totalTransactions,
    required this.averageBasket,
    required this.cashTotal,
    required this.nonCashTotal,
    required this.peakHourLabel,
    required this.methodBreakdown,
    required this.topProducts,
    required this.transactions,
  });

  String get isoDate =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String get baseFileName => 'Laporan_Harian_$isoDate';
}

class DailyReportExporter {
  DailyReportExporter._();

  /// Generates genuine `.xlsx` Excel workbook bytes with Ringkasan & Transaksi sheets.
  static Uint8List buildExcelBytes(DailyReportExportData data) {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();
    final summarySheet = excel['Ringkasan'];
    final trxSheet = excel['Transaksi'];
    if (defaultSheet != null &&
        defaultSheet != 'Ringkasan' &&
        defaultSheet != 'Transaksi') {
      excel.delete(defaultSheet);
    }

    final headerStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: ExcelColor.fromHexString('#1B6B4A'),
    );
    final boldStyle = CellStyle(bold: true);
    final titleStyle = CellStyle(
      bold: true,
      fontSize: 13,
      fontColorHex: ExcelColor.fromHexString('#1B6B4A'),
    );

    // ===== Sheet 1: Ringkasan & Insight =====
    summarySheet.appendRow([TextCellValue('LAPORAN HARIAN — KIOS SAYUR SEGAR')]);
    summarySheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
        .cellStyle = titleStyle;
    summarySheet.appendRow([
      TextCellValue('Tanggal'),
      TextCellValue(formatFullDateId(data.date)),
    ]);
    summarySheet.appendRow([
      TextCellValue('Kios'),
      TextCellValue(data.kiosName),
    ]);
    summarySheet.appendRow([
      TextCellValue('Filter Kasir'),
      TextCellValue(data.cashierFilterLabel),
    ]);
    summarySheet.appendRow([
      TextCellValue('Diekspor Pada'),
      TextCellValue(formatReceiptDate(DateTime.now())),
    ]);
    summarySheet.appendRow([TextCellValue('')]);

    final kpiHeaderRow = summarySheet.maxRows;
    summarySheet.appendRow([
      TextCellValue('Indikator'),
      TextCellValue('Nilai'),
    ]);
    for (var c = 0; c < 2; c++) {
      summarySheet
          .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: kpiHeaderRow))
          .cellStyle = headerStyle;
    }
    summarySheet.appendRow([
      TextCellValue('Total Omzet (Rp)'),
      IntCellValue(data.totalRevenue),
    ]);
    summarySheet.appendRow([
      TextCellValue('Total Diskon (Rp)'),
      IntCellValue(data.totalDiscount),
    ]);
    summarySheet.appendRow([
      TextCellValue('Jumlah Transaksi'),
      IntCellValue(data.totalTransactions),
    ]);
    summarySheet.appendRow([
      TextCellValue('Rata-rata Belanja (Rp)'),
      IntCellValue(data.averageBasket),
    ]);
    summarySheet.appendRow([
      TextCellValue('Pembayaran Tunai (Rp)'),
      IntCellValue(data.cashTotal),
    ]);
    summarySheet.appendRow([
      TextCellValue('Pembayaran Non-Tunai (Rp)'),
      IntCellValue(data.nonCashTotal),
    ]);
    summarySheet.appendRow([
      TextCellValue('Jam Tersibuk'),
      TextCellValue(data.peakHourLabel),
    ]);
    summarySheet.appendRow([TextCellValue('')]);

    // Payment breakdown
    final methodHeaderRow = summarySheet.maxRows;
    summarySheet.appendRow([
      TextCellValue('Metode Pembayaran'),
      TextCellValue('Nominal (Rp)'),
      TextCellValue('Persentase'),
    ]);
    for (var c = 0; c < 3; c++) {
      summarySheet
          .cell(
            CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: methodHeaderRow,
            ),
          )
          .cellStyle = headerStyle;
    }
    for (final m in data.methodBreakdown) {
      summarySheet.appendRow([
        TextCellValue(m.name),
        IntCellValue(m.amount),
        TextCellValue('${m.pct}%'),
      ]);
    }
    summarySheet.appendRow([TextCellValue('')]);

    // Top products
    if (data.topProducts.isNotEmpty) {
      final topHeaderRow = summarySheet.maxRows;
      summarySheet.appendRow([
        TextCellValue('Produk Terlaris'),
        TextCellValue('Frekuensi'),
        TextCellValue('Omzet (Rp)'),
      ]);
      for (var c = 0; c < 3; c++) {
        summarySheet
            .cell(
              CellIndex.indexByColumnRow(
                columnIndex: c,
                rowIndex: topHeaderRow,
              ),
            )
            .cellStyle = headerStyle;
      }
      for (final p in data.topProducts.take(10)) {
        summarySheet.appendRow([
          TextCellValue(p.name),
          IntCellValue(p.count),
          IntCellValue(p.revenue),
        ]);
      }
    }

    summarySheet.setColumnWidth(0, 28);
    summarySheet.setColumnWidth(1, 22);
    summarySheet.setColumnWidth(2, 16);

    // ===== Sheet 2: Daftar Transaksi =====
    final trxHeaders = [
      'No',
      'No. Invoice',
      'Waktu',
      'Pelanggan',
      'Kasir',
      'Jumlah Item',
      'Metode Pembayaran',
      'Subtotal (Rp)',
      'Diskon (Rp)',
      'Total (Rp)',
      'Status',
    ];
    trxSheet.appendRow(trxHeaders.map(TextCellValue.new).toList());
    for (var c = 0; c < trxHeaders.length; c++) {
      trxSheet
          .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0))
          .cellStyle = headerStyle;
    }

    for (var i = 0; i < data.transactions.length; i++) {
      final t = data.transactions[i];
      final status = t.isCancelled
          ? 'Dibatalkan'
          : (t.isUnsynced ? t.syncStatus.label : 'Lunas');
      trxSheet.appendRow([
        IntCellValue(i + 1),
        TextCellValue(t.id),
        TextCellValue(formatTimeId(t.timestamp)),
        TextCellValue(t.customerName),
        TextCellValue(t.cashierName),
        IntCellValue(t.items.length),
        TextCellValue(t.paymentMethodName),
        IntCellValue(t.subtotal),
        IntCellValue(t.discountAmount),
        IntCellValue(t.total),
        TextCellValue(status),
      ]);
    }

    // Total footer row
    final totalRowIdx = trxSheet.maxRows;
    trxSheet.appendRow([
      TextCellValue(''),
      TextCellValue('TOTAL'),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      IntCellValue(
        data.transactions.fold<int>(0, (s, t) => s + t.items.length),
      ),
      TextCellValue(''),
      IntCellValue(data.transactions.fold<int>(0, (s, t) => s + t.subtotal)),
      IntCellValue(data.totalDiscount),
      IntCellValue(data.totalRevenue),
      TextCellValue('${data.totalTransactions} struk'),
    ]);
    for (var c = 0; c < trxHeaders.length; c++) {
      trxSheet
          .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: totalRowIdx))
          .cellStyle = boldStyle;
    }

    trxSheet.setColumnWidth(0, 6);
    trxSheet.setColumnWidth(1, 20);
    trxSheet.setColumnWidth(2, 10);
    trxSheet.setColumnWidth(3, 22);
    trxSheet.setColumnWidth(4, 18);
    trxSheet.setColumnWidth(5, 12);
    trxSheet.setColumnWidth(6, 18);
    trxSheet.setColumnWidth(7, 15);
    trxSheet.setColumnWidth(8, 13);
    trxSheet.setColumnWidth(9, 15);
    trxSheet.setColumnWidth(10, 15);

    final encoded = excel.encode();
    return Uint8List.fromList(encoded ?? const []);
  }

  /// Generates crisp, print-ready A4 PDF bytes for Daily Report.
  static Future<Uint8List> buildPdfBytes(DailyReportExportData data) async {
    final doc = pw.Document(
      title: 'Laporan Harian ${data.isoDate}',
      author: 'Sayur Segar POS',
    );

    final primary = PdfColor.fromHex('#1B6B4A');
    final primarySoft = PdfColor.fromHex('#EAF5EF');
    final border = PdfColor.fromHex('#D9E2DC');
    final subtle = PdfColor.fromHex('#F6F9F7');
    final muted = PdfColor.fromHex('#64746B');
    final dark = PdfColor.fromHex('#16211B');

    pw.Widget kpiBox(String label, String value, String sub) {
      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(9),
          decoration: pw.BoxDecoration(
            color: subtle,
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            border: pw.Border.all(color: border),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                label,
                style: pw.TextStyle(fontSize: 8.5, color: muted),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                value,
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: dark,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                sub,
                style: pw.TextStyle(fontSize: 7.5, color: muted),
              ),
            ],
          ),
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        footer: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: border)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Dicetak dari Sayur Segar POS | ${formatReceiptDate(DateTime.now())}',
                style: pw.TextStyle(fontSize: 8, color: muted),
              ),
              pw.Text(
                'Hal ${context.pageNumber} / ${context.pagesCount}',
                style: pw.TextStyle(fontSize: 8, color: muted),
              ),
            ],
          ),
        ),
        build: (context) => [
          // Header Banner
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: primary,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'LAPORAN HARIAN KASIR',
                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      '${data.kiosName}  |  ${data.cashierFilterLabel}',
                      style: const pw.TextStyle(
                        fontSize: 9.5,
                        color: PdfColors.white,
                      ),
                    ),
                  ],
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: pw.BoxDecoration(
                    color: primarySoft,
                    borderRadius: const pw.BorderRadius.all(
                      pw.Radius.circular(5),
                    ),
                  ),
                  child: pw.Text(
                    formatFullDateId(data.date),
                    style: pw.TextStyle(
                      fontSize: 9.5,
                      fontWeight: pw.FontWeight.bold,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // 4 KPI Summary Cards
          pw.Row(
            children: [
              kpiBox(
                'Total Omzet',
                formatRupiah(data.totalRevenue),
                data.totalDiscount > 0
                    ? 'Diskon: ${formatRupiah(data.totalDiscount)}'
                    : 'Pendapatan bersih',
              ),
              pw.SizedBox(width: 8),
              kpiBox(
                'Jumlah Transaksi',
                '${data.totalTransactions} struk',
                'Jam ramai: ${data.peakHourLabel.replaceAll('–', '-')}',
              ),
              pw.SizedBox(width: 8),
              kpiBox(
                'Rata-rata Belanja',
                formatRupiah(data.averageBasket),
                'Nilai per transaksi',
              ),
              pw.SizedBox(width: 8),
              kpiBox(
                'Non-Tunai',
                formatRupiah(data.nonCashTotal),
                'Tunai: ${formatRupiah(data.cashTotal)}',
              ),
            ],
          ),
          pw.SizedBox(height: 12),

          // Insights: Payment Breakdown & Top Products
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    borderRadius: const pw.BorderRadius.all(
                      pw.Radius.circular(6),
                    ),
                    border: pw.Border.all(color: border),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Komposisi Metode Pembayaran',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: dark,
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      ...data.methodBreakdown.map(
                        (m) => pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 2),
                          child: pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text(
                                m.name,
                                style: const pw.TextStyle(fontSize: 8.5),
                              ),
                              pw.Text(
                                '${formatRupiah(m.amount)} (${m.pct}%)',
                                style: pw.TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    borderRadius: const pw.BorderRadius.all(
                      pw.Radius.circular(6),
                    ),
                    border: pw.Border.all(color: border),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Produk Terlaris',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: dark,
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      if (data.topProducts.isEmpty)
                        pw.Text(
                          'Belum ada data item terjual',
                          style: pw.TextStyle(fontSize: 8.5, color: muted),
                        )
                      else
                        ...data.topProducts.take(5).map(
                              (p) => pw.Padding(
                                padding:
                                    const pw.EdgeInsets.symmetric(vertical: 2),
                                child: pw.Row(
                                  mainAxisAlignment:
                                      pw.MainAxisAlignment.spaceBetween,
                                  children: [
                                    pw.Expanded(
                                      child: pw.Text(
                                        '${p.name} (${p.count}x)',
                                        style:
                                            const pw.TextStyle(fontSize: 8.5),
                                      ),
                                    ),
                                    pw.Text(
                                      formatRupiah(p.revenue),
                                      style: pw.TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: pw.FontWeight.bold,
                                        color: primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 14),

          pw.Text(
            'Daftar Transaksi (${data.transactions.length})',
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              color: dark,
            ),
          ),
          pw.SizedBox(height: 6),

          if (data.transactions.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              alignment: pw.Alignment.center,
              decoration: pw.BoxDecoration(
                color: subtle,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                border: pw.Border.all(color: border),
              ),
              child: pw.Text(
                'Tidak ada transaksi pada tanggal ini.',
                style: pw.TextStyle(fontSize: 9.5, color: muted),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(color: primary),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              oddRowDecoration: pw.BoxDecoration(color: subtle),
              border: pw.TableBorder.all(color: border, width: 0.5),
              headers: const [
                'Invoice',
                'Waktu',
                'Pelanggan',
                'Kasir',
                'Metode',
                'Status',
                'Total',
              ],
              data: data.transactions.map((t) {
                final status = t.isCancelled
                    ? 'Batal'
                    : (t.isUnsynced ? 'Offline' : 'Lunas');
                return [
                  t.id,
                  formatTimeId(t.timestamp),
                  t.customerName,
                  t.cashierName,
                  t.paymentMethodName,
                  status,
                  formatRupiah(t.total),
                ];
              }).toList(),
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.center,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerLeft,
                4: pw.Alignment.centerLeft,
                5: pw.Alignment.center,
                6: pw.Alignment.centerRight,
              },
            ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<Directory> _resolveExportDir({Directory? customDir}) async {
    if (customDir != null) return customDir;
    try {
      final dl = await getDownloadsDirectory();
      if (dl != null) return dl;
    } catch (_) {}
    return getApplicationDocumentsDirectory();
  }

  static Future<String> exportExcelToFile(
    DailyReportExportData data, {
    Directory? customDir,
  }) async {
    final bytes = buildExcelBytes(data);
    final dir = await _resolveExportDir(customDir: customDir);
    if (!await dir.exists()) await dir.create(recursive: true);
    final path =
        '${dir.path}${Platform.pathSeparator}${data.baseFileName}.xlsx';
    await File(path).writeAsBytes(bytes, flush: true);
    return path;
  }

  static Future<String> exportPdfToFile(
    DailyReportExportData data, {
    Directory? customDir,
  }) async {
    final bytes = await buildPdfBytes(data);
    final dir = await _resolveExportDir(customDir: customDir);
    if (!await dir.exists()) await dir.create(recursive: true);
    final path = '${dir.path}${Platform.pathSeparator}${data.baseFileName}.pdf';
    await File(path).writeAsBytes(bytes, flush: true);
    return path;
  }

  static Future<void> printReport(DailyReportExportData data) async {
    await Printing.layoutPdf(
      name: data.baseFileName,
      onLayout: (_) => buildPdfBytes(data),
    );
  }

  static Future<void> openFileInOs(String filePath) async {
    if (kIsWeb) return;
    try {
      if (Platform.isMacOS) {
        await Process.run('open', [filePath]);
      } else if (Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', filePath]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [filePath]);
      }
    } catch (_) {}
  }
}
