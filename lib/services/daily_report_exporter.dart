import 'dart:io';
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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

enum ReportPaperType {
  a4('A4', '210 x 297 mm', 210, 297, false),
  a5('A5', '148 x 210 mm', 148, 210, false),
  letter('Letter', '216 x 279 mm', 216, 279, false),
  f4('F4 / Folio', '215 x 330 mm', 215, 330, false),
  thermal80('Thermal 80mm', '80 mm roll', 80, 220, true),
  thermal58('Thermal 58mm', '58 mm roll', 58, 220, true);

  final String label;
  final String sizeLabel;
  final double widthMm;
  final double heightMm;
  final bool isThermal;

  const ReportPaperType(
    this.label,
    this.sizeLabel,
    this.widthMm,
    this.heightMm,
    this.isThermal,
  );
}

enum ReportMarginPreset {
  narrow('Sempit', 8),
  normal('Normal', 14),
  wide('Lebar', 22),
  custom('Kustom', 14);

  final String label;
  final double defaultMm;

  const ReportMarginPreset(this.label, this.defaultMm);
}

class ReportPrintOptions {
  final ReportPaperType paperType;
  final bool isLandscape;
  final ReportMarginPreset marginPreset;
  final double marginTopMm;
  final double marginBottomMm;
  final double marginLeftMm;
  final double marginRightMm;
  final int copies;

  const ReportPrintOptions({
    this.paperType = ReportPaperType.a4,
    this.isLandscape = false,
    this.marginPreset = ReportMarginPreset.normal,
    this.marginTopMm = 14,
    this.marginBottomMm = 14,
    this.marginLeftMm = 14,
    this.marginRightMm = 14,
    this.copies = 1,
  });

  bool get effectiveLandscape => !paperType.isThermal && isLandscape;

  double get effectiveWidthMm =>
      effectiveLandscape ? paperType.heightMm : paperType.widthMm;

  double get effectiveHeightMm =>
      effectiveLandscape ? paperType.widthMm : paperType.heightMm;

  /// Strictly finite `PdfPageFormat` for both macOS & Windows printing.
  PdfPageFormat toPdfPageFormat({int transactionCount = 0}) {
    if (paperType.isThermal) {
      final is58 = paperType == ReportPaperType.thermal58;
      final estHeight =
          (120.0 + (transactionCount * (is58 ? 8.5 : 7.5)) + marginTopMm + marginBottomMm)
              .clamp(130.0, 1400.0);
      return PdfPageFormat(
        paperType.widthMm * PdfPageFormat.mm,
        estHeight * PdfPageFormat.mm,
        marginTop: marginTopMm.clamp(1, 20) * PdfPageFormat.mm,
        marginBottom: marginBottomMm.clamp(1, 20) * PdfPageFormat.mm,
        marginLeft: marginLeftMm.clamp(1, 15) * PdfPageFormat.mm,
        marginRight: marginRightMm.clamp(1, 15) * PdfPageFormat.mm,
      );
    }

    return PdfPageFormat(
      effectiveWidthMm * PdfPageFormat.mm,
      effectiveHeightMm * PdfPageFormat.mm,
      marginTop: marginTopMm.clamp(0, 50) * PdfPageFormat.mm,
      marginBottom: marginBottomMm.clamp(0, 50) * PdfPageFormat.mm,
      marginLeft: marginLeftMm.clamp(0, 50) * PdfPageFormat.mm,
      marginRight: marginRightMm.clamp(0, 50) * PdfPageFormat.mm,
    );
  }

  String get cacheKey =>
      '${paperType.name}|$effectiveLandscape|${marginTopMm.toStringAsFixed(1)}|'
      '${marginBottomMm.toStringAsFixed(1)}|${marginLeftMm.toStringAsFixed(1)}|'
      '${marginRightMm.toStringAsFixed(1)}';

  ReportPrintOptions copyWith({
    ReportPaperType? paperType,
    bool? isLandscape,
    ReportMarginPreset? marginPreset,
    double? marginTopMm,
    double? marginBottomMm,
    double? marginLeftMm,
    double? marginRightMm,
    int? copies,
  }) {
    return ReportPrintOptions(
      paperType: paperType ?? this.paperType,
      isLandscape: isLandscape ?? this.isLandscape,
      marginPreset: marginPreset ?? this.marginPreset,
      marginTopMm: marginTopMm ?? this.marginTopMm,
      marginBottomMm: marginBottomMm ?? this.marginBottomMm,
      marginLeftMm: marginLeftMm ?? this.marginLeftMm,
      marginRightMm: marginRightMm ?? this.marginRightMm,
      copies: (copies ?? this.copies).clamp(1, 5),
    );
  }
}

class DailyReportExporter {
  DailyReportExporter._();

  static pw.Font? _sansRegular;
  static pw.Font? _sansBold;
  static pw.Font? _monoRegular;
  static pw.Font? _monoBold;

  static Future<({pw.Font regular, pw.Font bold})> _loadSansFonts() async {
    if (_sansRegular != null && _sansBold != null) {
      return (regular: _sansRegular!, bold: _sansBold!);
    }
    try {
      final regData = await rootBundle.load('assets/fonts/Roboto-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/Roboto-Bold.ttf');
      _sansRegular = pw.Font.ttf(regData);
      _sansBold = pw.Font.ttf(boldData);
      return (regular: _sansRegular!, bold: _sansBold!);
    } catch (_) {
      return (regular: pw.Font.helvetica(), bold: pw.Font.helveticaBold());
    }
  }

  static Future<({pw.Font regular, pw.Font bold})> _loadMonoFonts() async {
    if (_monoRegular != null && _monoBold != null) {
      return (regular: _monoRegular!, bold: _monoBold!);
    }
    try {
      final regData =
          await rootBundle.load('assets/fonts/RobotoMono-Regular.ttf');
      final boldData =
          await rootBundle.load('assets/fonts/RobotoMono-Bold.ttf');
      _monoRegular = pw.Font.ttf(regData);
      _monoBold = pw.Font.ttf(boldData);
      return (regular: _monoRegular!, bold: _monoBold!);
    } catch (_) {
      return (regular: pw.Font.courier(), bold: pw.Font.courierBold());
    }
  }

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

  /// Generates crisp, print-ready PDF bytes for Daily Report with chosen paper size & margins.
  static Future<Uint8List> buildPdfBytes(
    DailyReportExportData data, {
    ReportPrintOptions options = const ReportPrintOptions(),
  }) async {
    if (options.paperType.isThermal) {
      return _buildThermalReportPdfBytes(data, options);
    }

    final fonts = await _loadSansFonts();
    final pageFormat = options.toPdfPageFormat(
      transactionCount: data.transactions.length,
    );
    final isCompact = options.paperType == ReportPaperType.a5 &&
        !options.effectiveLandscape;
    final scale = isCompact ? 0.84 : 1.0;

    final doc = pw.Document(
      title: 'Laporan Harian ${data.isoDate}',
      author: 'Sayur Segar POS',
      theme: pw.ThemeData.withFont(
        base: fonts.regular,
        bold: fonts.bold,
      ),
    );

    final primary = PdfColor.fromHex('#1B6B4A');
    final headerBg = PdfColor.fromHex('#EDF4F0');
    final border = PdfColor.fromHex('#B9C7BF');
    final subtle = PdfColor.fromHex('#F8FAF9');
    final muted = PdfColor.fromHex('#526158');
    final dark = PdfColor.fromHex('#16211B');

    final sectionTitleStyle = pw.TextStyle(
      fontSize: 9.5 * scale,
      fontWeight: pw.FontWeight.bold,
      color: dark,
    );
    final thStyle = pw.TextStyle(
      fontSize: 8.2 * scale,
      fontWeight: pw.FontWeight.bold,
      color: dark,
    );
    final tdStyle = pw.TextStyle(
      fontSize: 8.0 * scale,
      color: dark,
    );
    final tdBoldStyle = pw.TextStyle(
      fontSize: 8.0 * scale,
      fontWeight: pw.FontWeight.bold,
      color: dark,
    );
    final cellPad = pw.EdgeInsets.symmetric(
      horizontal: 6 * scale,
      vertical: 4.5 * scale,
    );

    pw.Widget cell(
      String text, {
      pw.TextStyle? style,
      pw.Alignment alignment = pw.Alignment.centerLeft,
      PdfColor? bg,
    }) {
      return pw.Container(
        color: bg,
        padding: cellPad,
        alignment: alignment,
        child: pw.Text(text, style: style ?? tdStyle),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        margin: pw.EdgeInsets.fromLTRB(
          options.marginLeftMm.clamp(0, 50) * PdfPageFormat.mm,
          options.marginTopMm.clamp(0, 50) * PdfPageFormat.mm,
          options.marginRightMm.clamp(0, 50) * PdfPageFormat.mm,
          options.marginBottomMm.clamp(0, 50) * PdfPageFormat.mm,
        ),
        footer: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: border, width: 0.6)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Dicetak dari Sayur Segar POS | ${formatReceiptDate(DateTime.now())}',
                style: pw.TextStyle(fontSize: 7.5 * scale, color: muted),
              ),
              pw.Text(
                'Hal ${context.pageNumber} / ${context.pagesCount}',
                style: pw.TextStyle(fontSize: 7.5 * scale, color: muted),
              ),
            ],
          ),
        ),
        build: (context) => [
          // Clean Formal Document Title (no card/banner box)
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'LAPORAN HARIAN KASIR',
                    style: pw.TextStyle(
                      fontSize: 13.5 * scale,
                      fontWeight: pw.FontWeight.bold,
                      color: primary,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    '${data.kiosName}  |  Filter Kasir: ${data.cashierFilterLabel}',
                    style: pw.TextStyle(fontSize: 8.5 * scale, color: muted),
                  ),
                ],
              ),
              pw.Text(
                formatFullDateId(data.date),
                style: pw.TextStyle(
                  fontSize: 9.2 * scale,
                  fontWeight: pw.FontWeight.bold,
                  color: dark,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 5 * scale),
          pw.Divider(color: primary, thickness: 1.2, height: 1),
          pw.SizedBox(height: 10 * scale),

          // 1. Ringkasan Harian (Table)
          pw.Text('1. Ringkasan Harian', style: sectionTitleStyle),
          pw.SizedBox(height: 4 * scale),
          pw.Table(
            border: pw.TableBorder.all(color: border, width: 0.6),
            columnWidths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(2.0),
              2: pw.FlexColumnWidth(2.2),
              3: pw.FlexColumnWidth(2.0),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: headerBg),
                children: [
                  cell('Indikator', style: thStyle),
                  cell(
                    'Nilai',
                    style: thStyle,
                    alignment: pw.Alignment.centerRight,
                  ),
                  cell('Indikator', style: thStyle),
                  cell(
                    'Nilai',
                    style: thStyle,
                    alignment: pw.Alignment.centerRight,
                  ),
                ],
              ),
              pw.TableRow(
                children: [
                  cell('Total Omzet'),
                  cell(
                    formatRupiah(data.totalRevenue),
                    style: tdBoldStyle,
                    alignment: pw.Alignment.centerRight,
                  ),
                  cell('Jumlah Transaksi'),
                  cell(
                    '${data.totalTransactions} struk',
                    style: tdBoldStyle,
                    alignment: pw.Alignment.centerRight,
                  ),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: subtle),
                children: [
                  cell('Total Diskon'),
                  cell(
                    formatRupiah(data.totalDiscount),
                    alignment: pw.Alignment.centerRight,
                  ),
                  cell('Rata-rata Belanja'),
                  cell(
                    formatRupiah(data.averageBasket),
                    alignment: pw.Alignment.centerRight,
                  ),
                ],
              ),
              pw.TableRow(
                children: [
                  cell('Pembayaran Tunai'),
                  cell(
                    formatRupiah(data.cashTotal),
                    alignment: pw.Alignment.centerRight,
                  ),
                  cell('Pembayaran Non-Tunai'),
                  cell(
                    formatRupiah(data.nonCashTotal),
                    alignment: pw.Alignment.centerRight,
                  ),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: subtle),
                children: [
                  cell('Jam Tersibuk'),
                  cell(
                    data.peakHourLabel.replaceAll('–', '-'),
                    alignment: pw.Alignment.centerRight,
                  ),
                  cell('Tanggal Laporan'),
                  cell(
                    data.isoDate,
                    alignment: pw.Alignment.centerRight,
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 11 * scale),

          // 2. Komposisi Metode Pembayaran (Table)
          pw.Text('2. Komposisi Metode Pembayaran', style: sectionTitleStyle),
          pw.SizedBox(height: 4 * scale),
          pw.Table(
            border: pw.TableBorder.all(color: border, width: 0.6),
            columnWidths: const {
              0: pw.FixedColumnWidth(26),
              1: pw.FlexColumnWidth(4),
              2: pw.FlexColumnWidth(1.4),
              3: pw.FlexColumnWidth(2.2),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: headerBg),
                children: [
                  cell('No', style: thStyle, alignment: pw.Alignment.center),
                  cell('Metode Pembayaran', style: thStyle),
                  cell(
                    'Porsi',
                    style: thStyle,
                    alignment: pw.Alignment.centerRight,
                  ),
                  cell(
                    'Nominal',
                    style: thStyle,
                    alignment: pw.Alignment.centerRight,
                  ),
                ],
              ),
              if (data.methodBreakdown.isEmpty)
                pw.TableRow(
                  children: [
                    cell('-', alignment: pw.Alignment.center),
                    cell('Belum ada data pembayaran'),
                    cell('0%', alignment: pw.Alignment.centerRight),
                    cell(formatRupiah(0), alignment: pw.Alignment.centerRight),
                  ],
                )
              else
                ...data.methodBreakdown.asMap().entries.map((entry) {
                  final i = entry.key;
                  final m = entry.value;
                  return pw.TableRow(
                    decoration: i.isOdd ? pw.BoxDecoration(color: subtle) : null,
                    children: [
                      cell('${i + 1}', alignment: pw.Alignment.center),
                      cell(m.name),
                      cell(
                        '${m.pct}%',
                        alignment: pw.Alignment.centerRight,
                      ),
                      cell(
                        formatRupiah(m.amount),
                        style: tdBoldStyle,
                        alignment: pw.Alignment.centerRight,
                      ),
                    ],
                  );
                }),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: headerBg),
                children: [
                  cell(''),
                  cell('TOTAL PENERIMAAN', style: tdBoldStyle),
                  cell(
                    '100%',
                    style: tdBoldStyle,
                    alignment: pw.Alignment.centerRight,
                  ),
                  cell(
                    formatRupiah(data.totalRevenue),
                    style: tdBoldStyle,
                    alignment: pw.Alignment.centerRight,
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 11 * scale),

          // 3. Produk Terlaris (Table)
          pw.Text('3. Produk Terlaris', style: sectionTitleStyle),
          pw.SizedBox(height: 4 * scale),
          pw.Table(
            border: pw.TableBorder.all(color: border, width: 0.6),
            columnWidths: const {
              0: pw.FixedColumnWidth(26),
              1: pw.FlexColumnWidth(4.2),
              2: pw.FlexColumnWidth(1.4),
              3: pw.FlexColumnWidth(2.2),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: headerBg),
                children: [
                  cell('No', style: thStyle, alignment: pw.Alignment.center),
                  cell('Nama Produk', style: thStyle),
                  cell(
                    'Frekuensi',
                    style: thStyle,
                    alignment: pw.Alignment.centerRight,
                  ),
                  cell(
                    'Total Omzet',
                    style: thStyle,
                    alignment: pw.Alignment.centerRight,
                  ),
                ],
              ),
              if (data.topProducts.isEmpty)
                pw.TableRow(
                  children: [
                    cell('-', alignment: pw.Alignment.center),
                    cell('Belum ada data item terjual'),
                    cell('0x', alignment: pw.Alignment.centerRight),
                    cell(formatRupiah(0), alignment: pw.Alignment.centerRight),
                  ],
                )
              else
                ...data.topProducts.take(10).toList().asMap().entries.map((entry) {
                  final i = entry.key;
                  final p = entry.value;
                  return pw.TableRow(
                    decoration: i.isOdd ? pw.BoxDecoration(color: subtle) : null,
                    children: [
                      cell('${i + 1}', alignment: pw.Alignment.center),
                      cell(p.name),
                      cell(
                        '${p.count}x',
                        alignment: pw.Alignment.centerRight,
                      ),
                      cell(
                        formatRupiah(p.revenue),
                        style: tdBoldStyle,
                        alignment: pw.Alignment.centerRight,
                      ),
                    ],
                  );
                }),
            ],
          ),
          pw.SizedBox(height: 11 * scale),

          // 4. Daftar Transaksi (Table)
          pw.Text(
            '4. Daftar Transaksi (${data.transactions.length})',
            style: sectionTitleStyle,
          ),
          pw.SizedBox(height: 4 * scale),
          pw.Table(
            border: pw.TableBorder.all(color: border, width: 0.6),
            columnWidths: const {
              0: pw.FixedColumnWidth(22),
              1: pw.FlexColumnWidth(2.3),
              2: pw.FixedColumnWidth(36),
              3: pw.FlexColumnWidth(2.0),
              4: pw.FlexColumnWidth(1.8),
              5: pw.FlexColumnWidth(1.6),
              6: pw.FixedColumnWidth(40),
              7: pw.FlexColumnWidth(1.8),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: primary),
                children: [
                  cell(
                    'No',
                    style: thStyle.copyWith(color: PdfColors.white),
                    alignment: pw.Alignment.center,
                  ),
                  cell(
                    'No. Invoice',
                    style: thStyle.copyWith(color: PdfColors.white),
                  ),
                  cell(
                    'Waktu',
                    style: thStyle.copyWith(color: PdfColors.white),
                    alignment: pw.Alignment.center,
                  ),
                  cell(
                    'Pelanggan',
                    style: thStyle.copyWith(color: PdfColors.white),
                  ),
                  cell(
                    'Kasir',
                    style: thStyle.copyWith(color: PdfColors.white),
                  ),
                  cell(
                    'Metode',
                    style: thStyle.copyWith(color: PdfColors.white),
                  ),
                  cell(
                    'Status',
                    style: thStyle.copyWith(color: PdfColors.white),
                    alignment: pw.Alignment.center,
                  ),
                  cell(
                    'Total',
                    style: thStyle.copyWith(color: PdfColors.white),
                    alignment: pw.Alignment.centerRight,
                  ),
                ],
              ),
              if (data.transactions.isEmpty)
                pw.TableRow(
                  children: [
                    cell('-', alignment: pw.Alignment.center),
                    cell('Tidak ada transaksi pada tanggal ini'),
                    cell('-', alignment: pw.Alignment.center),
                    cell('-'),
                    cell('-'),
                    cell('-'),
                    cell('-', alignment: pw.Alignment.center),
                    cell(formatRupiah(0), alignment: pw.Alignment.centerRight),
                  ],
                )
              else ...[
                ...data.transactions.asMap().entries.map((entry) {
                  final i = entry.key;
                  final t = entry.value;
                  final status = t.isCancelled
                      ? 'Batal'
                      : (t.isUnsynced ? 'Offline' : 'Lunas');
                  return pw.TableRow(
                    decoration: i.isOdd ? pw.BoxDecoration(color: subtle) : null,
                    children: [
                      cell('${i + 1}', alignment: pw.Alignment.center),
                      cell(t.id),
                      cell(
                        formatTimeId(t.timestamp),
                        alignment: pw.Alignment.center,
                      ),
                      cell(t.customerName),
                      cell(t.cashierName),
                      cell(t.paymentMethodName),
                      cell(status, alignment: pw.Alignment.center),
                      cell(
                        formatRupiah(t.total),
                        style: tdBoldStyle,
                        alignment: pw.Alignment.centerRight,
                      ),
                    ],
                  );
                }),
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: headerBg),
                  children: [
                    cell(''),
                    cell('TOTAL', style: tdBoldStyle),
                    cell(''),
                    cell(''),
                    cell(''),
                    cell(''),
                    cell(
                      '${data.totalTransactions}',
                      style: tdBoldStyle,
                      alignment: pw.Alignment.center,
                    ),
                    cell(
                      formatRupiah(data.totalRevenue),
                      style: tdBoldStyle,
                      alignment: pw.Alignment.centerRight,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }

  /// Compact thermal receipt-style Daily Report PDF (58mm / 80mm).
  static Future<Uint8List> _buildThermalReportPdfBytes(
    DailyReportExportData data,
    ReportPrintOptions options,
  ) async {
    final fonts = await _loadMonoFonts();
    final is58 = options.paperType == ReportPaperType.thermal58;
    final pageFormat = options.toPdfPageFormat(
      transactionCount: data.transactions.length,
    );
    final baseSize = is58 ? 7.2 : 8.4;
    final titleSize = is58 ? 9.5 : 10.8;
    final sep = '-' * (is58 ? 28 : 38);

    final mono = pw.TextStyle(font: fonts.regular, fontSize: baseSize);
    final monoBold = pw.TextStyle(font: fonts.bold, fontSize: baseSize);
    final title = pw.TextStyle(font: fonts.bold, fontSize: titleSize);

    pw.Widget kv(String left, String right, {bool bold = false}) {
      final st = bold ? monoBold : mono;
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(left, style: st),
            pw.SizedBox(width: 4),
            pw.Expanded(
              child: pw.Text(right, textAlign: pw.TextAlign.right, style: st),
            ),
          ],
        ),
      );
    }

    final doc = pw.Document(
      title: 'Laporan Harian ${data.isoDate}',
      author: 'Sayur Segar POS',
      theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold),
    );

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            pw.Text(
              'LAPORAN HARIAN KASIR',
              textAlign: pw.TextAlign.center,
              style: title,
            ),
            pw.Text(
              data.kiosName,
              textAlign: pw.TextAlign.center,
              style: monoBold,
            ),
            pw.Text(
              formatFullDateId(data.date),
              textAlign: pw.TextAlign.center,
              style: mono,
            ),
            pw.Text(sep, textAlign: pw.TextAlign.center, style: mono),
            kv('Kasir', data.cashierFilterLabel),
            kv('Transaksi', '${data.totalTransactions} struk'),
            kv('Total Omzet', formatRupiah(data.totalRevenue), bold: true),
            if (data.totalDiscount > 0)
              kv('Total Diskon', '-${formatRupiah(data.totalDiscount)}'),
            kv('Tunai', formatRupiah(data.cashTotal)),
            kv('Non-Tunai', formatRupiah(data.nonCashTotal)),
            pw.Text(sep, textAlign: pw.TextAlign.center, style: mono),
            pw.Text('METODE PEMBAYARAN', style: monoBold),
            ...data.methodBreakdown.map(
              (m) => kv(m.name, '${formatRupiah(m.amount)} (${m.pct}%)'),
            ),
            if (data.topProducts.isNotEmpty) ...[
              pw.Text(sep, textAlign: pw.TextAlign.center, style: mono),
              pw.Text('PRODUK TERLARIS', style: monoBold),
              ...data.topProducts.take(5).map(
                    (p) => kv('${p.name} (${p.count}x)', formatRupiah(p.revenue)),
                  ),
            ],
            pw.Text(sep, textAlign: pw.TextAlign.center, style: mono),
            pw.Text('TRANSAKSI (${data.transactions.length})', style: monoBold),
            ...data.transactions.map(
              (t) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 2),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    kv('${formatTimeId(t.timestamp)} ${t.id}', formatRupiah(t.total)),
                    pw.Text(
                      '${t.customerName} | ${t.paymentMethodName}',
                      style: mono,
                    ),
                  ],
                ),
              ),
            ),
            pw.Text(sep, textAlign: pw.TextAlign.center, style: mono),
            pw.Text(
              'Cetak: ${formatReceiptDate(DateTime.now())}',
              textAlign: pw.TextAlign.center,
              style: mono,
            ),
          ],
        ),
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
    ReportPrintOptions options = const ReportPrintOptions(),
    Directory? customDir,
  }) async {
    final bytes = await buildPdfBytes(data, options: options);
    final dir = await _resolveExportDir(customDir: customDir);
    if (!await dir.exists()) await dir.create(recursive: true);
    final path = '${dir.path}${Platform.pathSeparator}${data.baseFileName}.pdf';
    await File(path).writeAsBytes(bytes, flush: true);
    return path;
  }

  static Future<void> printReport(
    DailyReportExportData data, {
    ReportPrintOptions options = const ReportPrintOptions(),
  }) async {
    final pdfBytes = await buildPdfBytes(data, options: options);
    final fmt = options.toPdfPageFormat(
      transactionCount: data.transactions.length,
    );
    await Printing.layoutPdf(
      name: data.baseFileName,
      format: fmt,
      dynamicLayout: false,
      onLayout: (_) async => pdfBytes,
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
