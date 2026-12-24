import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/pos_models.dart';
import '../utils/formatters.dart';
import 'daily_report_exporter.dart';

class PrintExecutionResult {
  final bool ok;
  final String message;

  const PrintExecutionResult({required this.ok, required this.message});
}

/// Cross-platform Printer Service for macOS & Windows:
/// 1. OS Driver Printers (USB / Bluetooth / AirPrint / CUPS on macOS, WinSpool on Windows)
///    via `printing` package (`listPrinters`, `directPrintPdf`, `layoutPdf`).
/// 2. Network / LAN Thermal Printers (RAW ESC/POS TCP/IP, default port 9100)
///    via `dart:io` Socket (works identically on macOS & Windows).
class PrinterService {
  PrinterService._();

  static pw.Font? _monoRegular;
  static pw.Font? _monoBold;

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

  /// Computes a strictly FINITE `PdfPageFormat` for thermal receipts.
  /// Avoids `PdfPageFormat.roll80`/`roll57` (`height: double.infinity`), which causes
  /// macOS `NSPrintOperation` and some Windows drivers to hang or reject the job.
  static PdfPageFormat receiptPageFormat(
    TransactionRecord trx,
    PrinterSettings settings,
  ) {
    if (settings.paperSize == ReceiptPaperSize.a4) {
      return PdfPageFormat.a4;
    }
    final is58 = settings.paperSize == ReceiptPaperSize.mm58;
    final widthMm = is58 ? 58.0 : 80.0;
    // Generous finite height calculation (mm) so receipt fits cleanly on 1 thermal page
    final extraNoteLines = trx.note.trim().isNotEmpty ? 1 : 0;
    final extraStatusLines =
        (trx.isCancelled ? 2 : 0) + (trx.totalReturned > 0 ? 1 : 0);
    final lineHeightMm = is58 ? 4.0 : 4.4;
    final itemBlockMm = is58 ? 9.5 : 10.5;
    final estimatedHeightMm = 92.0 +
        (trx.items.length * itemBlockMm) +
        ((extraNoteLines + extraStatusLines) * lineHeightMm);
    final heightMm = estimatedHeightMm.clamp(110.0, 1200.0);

    return PdfPageFormat(
      widthMm * PdfPageFormat.mm,
      heightMm * PdfPageFormat.mm,
      marginLeft: (is58 ? 3.0 : 4.0) * PdfPageFormat.mm,
      marginRight: (is58 ? 3.0 : 4.0) * PdfPageFormat.mm,
      marginTop: 4.0 * PdfPageFormat.mm,
      marginBottom: 6.0 * PdfPageFormat.mm,
    );
  }

  static String get currentPlatformName {
    if (kIsWeb) return 'Web';
    if (Platform.isMacOS) return 'macOS';
    if (Platform.isWindows) return 'Windows';
    if (Platform.isLinux) return 'Linux';
    return 'Desktop';
  }

  static String get platformSetupHint {
    if (!kIsWeb && Platform.isMacOS) {
      return 'macOS: Pastikan printer USB/thermal sudah terpasang di System Settings > Printers & Scanners (CUPS), atau gunakan mode LAN IP (port 9100).';
    }
    if (!kIsWeb && Platform.isWindows) {
      return 'Windows: Pastikan driver printer sudah terpasang di Settings > Bluetooth & devices > Printers & scanners, atau gunakan mode LAN IP (port 9100).';
    }
    return 'Pastikan driver printer OS sudah terpasang atau gunakan mode Thermal LAN / IP (port 9100).';
  }

  /// Lists printers installed on macOS (CUPS) or Windows (Print Spooler).
  static Future<List<SystemPrinterInfo>> listSystemPrinters() async {
    try {
      final printers = await Printing.listPrinters();
      return printers
          .map(
            (p) => SystemPrinterInfo(
              url: p.url,
              name: p.name.trim().isEmpty ? p.url : p.name.trim(),
              model: p.model,
              location: p.location,
              isDefault: p.isDefault,
              isAvailable: p.isAvailable,
            ),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Tests TCP connectivity to a LAN ESC/POS thermal printer (e.g., 192.168.1.100:9100).
  static Future<PrintExecutionResult> testNetworkPrinter(
    String host,
    int port,
  ) async {
    final cleanHost = host.trim();
    if (cleanHost.isEmpty) {
      return const PrintExecutionResult(
        ok: false,
        message: 'Masukkan alamat IP printer LAN terlebih dahulu.',
      );
    }
    if (port < 1 || port > 65535) {
      return const PrintExecutionResult(
        ok: false,
        message: 'Port printer harus antara 1 sampai 65535 (umumnya 9100).',
      );
    }

    final sw = Stopwatch()..start();
    try {
      final socket = await Socket.connect(
        cleanHost,
        port,
        timeout: const Duration(seconds: 3),
      );
      sw.stop();
      await socket.close();
      return PrintExecutionResult(
        ok: true,
        message:
            'Printer LAN $cleanHost:$port merespons (${sw.elapsedMilliseconds} ms).',
      );
    } on SocketException catch (e) {
      return PrintExecutionResult(
        ok: false,
        message:
            'Tidak dapat terhubung ke $cleanHost:$port (${e.message}). Pastikan IP, port 9100, dan jaringan LAN sama.',
      );
    } catch (e) {
      return PrintExecutionResult(
        ok: false,
        message: 'Gagal memeriksa printer LAN: $e',
      );
    }
  }

  /// Builds print-ready PDF receipt bytes sized for 58mm, 80mm thermal roll, or A4.
  static Future<Uint8List> buildReceiptPdfBytes(
    TransactionRecord trx,
    PrinterSettings settings,
  ) async {
    final fonts = await _loadMonoFonts();
    final is58 = settings.paperSize == ReceiptPaperSize.mm58;
    final isA4 = settings.paperSize == ReceiptPaperSize.a4;
    final pageFormat = receiptPageFormat(trx, settings);

    final double baseSize = is58 ? 7.4 : (isA4 ? 10.5 : 8.6);
    final double titleSize = is58 ? 9.8 : (isA4 ? 14.0 : 11.2);
    final double totalSize = is58 ? 9.2 : (isA4 ? 13.0 : 10.6);

    final mono = pw.TextStyle(
      font: fonts.regular,
      fontSize: baseSize,
      color: PdfColors.black,
    );
    final monoBold = pw.TextStyle(
      font: fonts.bold,
      fontSize: baseSize,
      color: PdfColors.black,
    );
    final titleStyle = pw.TextStyle(
      font: fonts.bold,
      fontSize: titleSize,
      color: PdfColors.black,
    );
    final totalStyle = pw.TextStyle(
      font: fonts.bold,
      fontSize: totalSize,
      color: PdfColors.black,
    );

    final sep = '-' * (is58 ? 28 : (isA4 ? 62 : 38));

    pw.Widget kvRow(String left, String right, {pw.TextStyle? style}) {
      final st = style ?? mono;
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(left, style: st),
            pw.SizedBox(width: 6),
            pw.Expanded(
              child: pw.Text(right, textAlign: pw.TextAlign.right, style: st),
            ),
          ],
        ),
      );
    }

    final doc = pw.Document(
      title: 'Struk ${trx.id}',
      author: 'Sayur Segar POS',
      theme: pw.ThemeData.withFont(
        base: fonts.regular,
        bold: fonts.bold,
      ),
    );

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Text(
                _asciiSafe(trx.kiosName.toUpperCase()),
                textAlign: pw.TextAlign.center,
                style: titleStyle,
              ),
              if (settings.headerSubtitle.trim().isNotEmpty)
                pw.Text(
                  _asciiSafe(settings.headerSubtitle.trim()),
                  textAlign: pw.TextAlign.center,
                  style: mono,
                ),
              pw.SizedBox(height: 4),
              pw.Text(sep, textAlign: pw.TextAlign.center, style: mono),
              if (trx.isCancelled) ...[
                pw.SizedBox(height: 2),
                pw.Text(
                  '*** TRANSAKSI DIBATALKAN ***',
                  textAlign: pw.TextAlign.center,
                  style: monoBold,
                ),
                pw.SizedBox(height: 2),
              ],
              kvRow('Invoice', _asciiSafe(trx.id)),
              kvRow('Tgl', _asciiSafe(formatReceiptDate(trx.timestamp))),
              kvRow('Kasir', _asciiSafe(trx.cashierName)),
              kvRow('Pelanggan', _asciiSafe(trx.customerName)),
              if (trx.note.trim().isNotEmpty)
                kvRow('Catatan', _asciiSafe(trx.note.trim())),
              pw.Text(sep, textAlign: pw.TextAlign.center, style: mono),
              ...trx.items.map((item) {
                final qtyDesc = item.isWeighted
                    ? '${formatCleanDecimal(item.qty)} kg x ${formatRupiah(item.price)}'
                    : '${item.qty.round()} ${item.unit} x ${formatRupiah(item.price)}';
                return pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 3),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      pw.Text(_asciiSafe(item.name), style: monoBold),
                      kvRow(
                        _asciiSafe(qtyDesc),
                        _asciiSafe(formatRupiah(item.subtotal)),
                      ),
                    ],
                  ),
                );
              }),
              pw.Text(sep, textAlign: pw.TextAlign.center, style: mono),
              kvRow('Subtotal', formatRupiah(trx.subtotal)),
              if (trx.discountAmount > 0)
                kvRow('Diskon', '-${formatRupiah(trx.discountAmount)}'),
              if (trx.totalReturned > 0)
                kvRow('Retur', '-${formatRupiah(trx.totalReturned)}'),
              pw.SizedBox(height: 2),
              kvRow('TOTAL', formatRupiah(trx.total), style: totalStyle),
              pw.Text(sep, textAlign: pw.TextAlign.center, style: mono),
              if (trx.isCashPayment) ...[
                kvRow(
                  _asciiSafe(trx.paymentMethodName),
                  formatRupiah(trx.paidAmount),
                ),
                kvRow('Kembalian', formatRupiah(trx.changeAmount)),
              ] else ...[
                kvRow('Metode', _asciiSafe(trx.paymentMethodName)),
                if (trx.paymentAccountNumber.trim().isNotEmpty)
                  kvRow('No. Rek', _asciiSafe(trx.paymentAccountNumber.trim())),
                if (trx.reference.trim().isNotEmpty)
                  kvRow('Ref', _asciiSafe(trx.reference.trim())),
              ],
              pw.Text(sep, textAlign: pw.TextAlign.center, style: mono),
              pw.SizedBox(height: 3),
              if (settings.footerLine1.trim().isNotEmpty)
                pw.Text(
                  _asciiSafe(settings.footerLine1.trim()),
                  textAlign: pw.TextAlign.center,
                  style: mono,
                ),
              if (settings.footerLine2.trim().isNotEmpty)
                pw.Text(
                  _asciiSafe(settings.footerLine2.trim()),
                  textAlign: pw.TextAlign.center,
                  style: mono,
                ),
              pw.SizedBox(height: 8),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  /// Builds standard raw ESC/POS bytes for 58mm (32 cols) or 80mm (48 cols) thermal printers.
  static Uint8List buildEscPosReceiptBytes(
    TransactionRecord trx,
    PrinterSettings settings,
  ) {
    final width = settings.paperSize == ReceiptPaperSize.mm58 ? 32 : 48;
    final sep = '-' * width;
    final buf = <int>[];

    void cmd(List<int> bytes) => buf.addAll(bytes);
    void line(String text) {
      buf.addAll(latin1.encode(_asciiSafe(text)));
      buf.add(0x0A); // LF
    }

    String pair(String left, String right) {
      final l = _asciiSafe(left);
      final r = _asciiSafe(right);
      final maxLeft = (width - r.length - 1).clamp(1, width);
      final cleanLeft = l.length > maxLeft ? l.substring(0, maxLeft) : l;
      final spaces = (width - cleanLeft.length - r.length).clamp(1, width);
      return '$cleanLeft${' ' * spaces}$r';
    }

    // ESC @ -> Initialize printer
    cmd([0x1B, 0x40]);

    // Optional cash drawer kick on cash sales (ESC p 0 25 250)
    if (settings.openCashDrawer && trx.isCashPayment) {
      cmd([0x1B, 0x70, 0x00, 0x19, 0xFA]);
    }

    // Center + Bold + Double Height for Store Name
    cmd([0x1B, 0x61, 0x01]); // Center
    cmd([0x1B, 0x45, 0x01]); // Bold ON
    cmd([0x1D, 0x21, 0x01]); // Double height
    line(trx.kiosName.toUpperCase());
    cmd([0x1D, 0x21, 0x00]); // Normal size
    cmd([0x1B, 0x45, 0x00]); // Bold OFF
    if (settings.headerSubtitle.trim().isNotEmpty) {
      line(settings.headerSubtitle.trim());
    }

    // Left align body
    cmd([0x1B, 0x61, 0x00]);
    line(sep);
    if (trx.isCancelled) {
      cmd([0x1B, 0x61, 0x01]);
      cmd([0x1B, 0x45, 0x01]);
      line('*** TRANSAKSI DIBATALKAN ***');
      cmd([0x1B, 0x45, 0x00]);
      cmd([0x1B, 0x61, 0x00]);
    }
    line(pair('Invoice', trx.id));
    line(pair('Tgl', formatReceiptDate(trx.timestamp)));
    line(pair('Kasir', trx.cashierName));
    line(pair('Pelanggan', trx.customerName));
    if (trx.note.trim().isNotEmpty) {
      line('Catatan: ${trx.note.trim()}');
    }
    line(sep);

    for (final item in trx.items) {
      cmd([0x1B, 0x45, 0x01]);
      line(item.name);
      cmd([0x1B, 0x45, 0x00]);
      final qtyDesc = item.isWeighted
          ? '${formatCleanDecimal(item.qty)} kg x ${formatRupiah(item.price)}'
          : '${item.qty.round()} ${item.unit} x ${formatRupiah(item.price)}';
      line(pair(qtyDesc, formatRupiah(item.subtotal)));
    }

    line(sep);
    line(pair('Subtotal', formatRupiah(trx.subtotal)));
    if (trx.discountAmount > 0) {
      line(pair('Diskon', '-${formatRupiah(trx.discountAmount)}'));
    }
    if (trx.totalReturned > 0) {
      line(pair('Retur', '-${formatRupiah(trx.totalReturned)}'));
    }
    cmd([0x1B, 0x45, 0x01]);
    line(pair('TOTAL', formatRupiah(trx.total)));
    cmd([0x1B, 0x45, 0x00]);
    line(sep);

    if (trx.isCashPayment) {
      line(pair(trx.paymentMethodName, formatRupiah(trx.paidAmount)));
      line(pair('Kembalian', formatRupiah(trx.changeAmount)));
    } else {
      line(pair('Metode', trx.paymentMethodName));
      if (trx.paymentAccountNumber.trim().isNotEmpty) {
        line(pair('No. Rek', trx.paymentAccountNumber.trim()));
      }
      if (trx.reference.trim().isNotEmpty) {
        line(pair('Ref', trx.reference.trim()));
      }
    }

    line(sep);
    cmd([0x1B, 0x61, 0x01]); // Center footer
    if (settings.footerLine1.trim().isNotEmpty) {
      line(settings.footerLine1.trim());
    }
    if (settings.footerLine2.trim().isNotEmpty) {
      line(settings.footerLine2.trim());
    }
    line('');
    line('');
    line('');

    // Auto-cut (GS V 66 0 -> partial cut with feed)
    if (settings.autoCutPaper) {
      cmd([0x1D, 0x56, 0x42, 0x00]);
    }

    return Uint8List.fromList(buf);
  }

  /// Prints a receipt using the configured macOS/Windows OS driver or LAN ESC/POS printer.
  static Future<PrintExecutionResult> printReceipt(
    TransactionRecord trx,
    PrinterSettings settings, {
    bool isDemoMode = false,
  }) async {
    final copies = settings.copies.clamp(1, 3);

    if (settings.connectionMode == PrinterConnectionMode.networkEscPos) {
      final host = settings.networkHost.trim();
      final port = settings.networkPort;
      if (host.isEmpty) {
        return const PrintExecutionResult(
          ok: false,
          message:
              'Alamat IP printer LAN belum diatur. Buka Pengaturan Printer terlebih dahulu.',
        );
      }
      if (isDemoMode) {
        buildEscPosReceiptBytes(trx, settings);
        return PrintExecutionResult(
          ok: true,
          message:
              'Simulasi cetak ESC/POS ${trx.id} ke LAN $host:$port ($copies rangkap).',
        );
      }
      try {
        final bytes = buildEscPosReceiptBytes(trx, settings);
        final socket = await Socket.connect(
          host,
          port,
          timeout: const Duration(seconds: 4),
        );
        for (var i = 0; i < copies; i++) {
          socket.add(bytes);
        }
        await socket.flush();
        await socket.close();
        return PrintExecutionResult(
          ok: true,
          message:
              'Struk ${trx.id} dikirim ke printer LAN $host:$port ($copies rangkap).',
        );
      } on SocketException catch (e) {
        return PrintExecutionResult(
          ok: false,
          message: 'Gagal mencetak ke LAN $host:$port: ${e.message}',
        );
      } catch (e) {
        return PrintExecutionResult(
          ok: false,
          message: 'Gagal mencetak struk LAN: $e',
        );
      }
    }

    // Mode: System Driver Printer (macOS CUPS / Windows Print Spooler)
    if (isDemoMode) {
      await buildReceiptPdfBytes(trx, settings);
      return PrintExecutionResult(
        ok: true,
        message:
            'Simulasi cetak struk ${trx.id} (${settings.paperSize.shortLabel}) ke ${settings.activeReceiptPrinterLabel}.',
      );
    }

    try {
      final pdfBytes = await buildReceiptPdfBytes(trx, settings);
      final format = receiptPageFormat(trx, settings);

      if (settings.directPrint &&
          settings.receiptPrinterUrl != null &&
          settings.receiptPrinterUrl!.trim().isNotEmpty) {
        final printers = await Printing.listPrinters();
        Printer? matched;
        for (final p in printers) {
          if (p.url == settings.receiptPrinterUrl ||
              p.name == settings.receiptPrinterName) {
            matched = p;
            break;
          }
        }
        if (matched != null) {
          for (var i = 0; i < copies; i++) {
            final ok = await Printing.directPrintPdf(
              printer: matched,
              name: 'Struk_${trx.id}',
              format: format,
              dynamicLayout: false,
              onLayout: (_) async => pdfBytes,
            );
            if (!ok) {
              return PrintExecutionResult(
                ok: false,
                message: 'Printer "${matched.name}" menolak perintah cetak.',
              );
            }
          }
          return PrintExecutionResult(
            ok: true,
            message:
                'Struk ${trx.id} berhasil dicetak ke "${matched.name}" ($copies rangkap).',
          );
        }
      }

      // Fallback or interactive mode: native macOS/Windows Print Dialog.
      // CRITICAL: `dynamicLayout: false` prevents macOS `PrintJob.swift` main-thread
      // semaphore deadlock while still allowing full native preview & printer selection.
      final printed = await Printing.layoutPdf(
        name: 'Struk_${trx.id}',
        format: format,
        dynamicLayout: false,
        onLayout: (_) async => pdfBytes,
      );
      return PrintExecutionResult(
        ok: true,
        message: printed
            ? 'Struk ${trx.id} selesai dikirim ke printer $currentPlatformName.'
            : 'Dialog cetak struk ${trx.id} dibatalkan.',
      );
    } catch (e) {
      return PrintExecutionResult(
        ok: false,
        message: 'Gagal mencetak struk: $e',
      );
    }
  }

  /// Prints a diagnostic test receipt to verify paper size & printer connection.
  static Future<PrintExecutionResult> printTestReceipt(
    PrinterSettings settings, {
    String kiosName = 'Kios Sayur Segar',
    String cashierName = 'Kasir',
    bool isDemoMode = false,
  }) {
    final sample = TransactionRecord(
      id: 'TEST-PRINT-001',
      timestamp: DateTime.now(),
      kiosName: kiosName,
      cashierName: cashierName,
      customerName: 'Tes Printer ($currentPlatformName)',
      note:
          '${settings.paperSize.shortLabel} | ${settings.activeReceiptPrinterLabel}',
      items: const [
        CartItem(
          productId: 'test-1',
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
          productId: 'test-2',
          name: 'Tomat Merah Timbang',
          category: 'sayur',
          image: '',
          saleType: SaleType.weight,
          unit: 'kg',
          price: 14000,
          qty: 0.5,
          subtotal: 7000,
        ),
      ],
      subtotal: 14000,
      discountAmount: 0,
      total: 14000,
      paymentMethodName: 'Tunai',
      isCashPayment: true,
      paidAmount: 20000,
      changeAmount: 6000,
    );
    return printReceipt(sample, settings, isDemoMode: isDemoMode);
  }

  /// Prints a Daily Report PDF using chosen paper size, orientation, margins & copies.
  static Future<PrintExecutionResult> printDailyReport(
    DailyReportExportData data,
    PrinterSettings settings, {
    ReportPrintOptions options = const ReportPrintOptions(),
    bool isDemoMode = false,
  }) async {
    final copies = options.copies.clamp(1, 5);
    final pageFormat = options.toPdfPageFormat(
      transactionCount: data.transactions.length,
    );

    if (isDemoMode) {
      await DailyReportExporter.buildPdfBytes(data, options: options);
      return PrintExecutionResult(
        ok: true,
        message:
            'Simulasi cetak Laporan Harian ${data.isoDate} (${options.paperType.label}${options.effectiveLandscape ? ' Landscape' : ''}, $copies rangkap).',
      );
    }
    try {
      final pdfBytes = await DailyReportExporter.buildPdfBytes(
        data,
        options: options,
      );

      // Prefer thermal receipt printer if user picked Thermal 58mm/80mm, else Report Printer
      final targetUrl = options.paperType.isThermal
          ? settings.receiptPrinterUrl
          : settings.reportPrinterUrl;
      final targetName = options.paperType.isThermal
          ? settings.receiptPrinterName
          : settings.reportPrinterName;

      if (settings.directPrint &&
          targetUrl != null &&
          targetUrl.trim().isNotEmpty) {
        final printers = await Printing.listPrinters();
        Printer? matched;
        for (final p in printers) {
          if (p.url == targetUrl || p.name == targetName) {
            matched = p;
            break;
          }
        }
        if (matched != null) {
          for (var i = 0; i < copies; i++) {
            final ok = await Printing.directPrintPdf(
              printer: matched,
              name: data.baseFileName,
              format: pageFormat,
              dynamicLayout: false,
              onLayout: (_) async => pdfBytes,
            );
            if (!ok) {
              return PrintExecutionResult(
                ok: false,
                message: 'Printer "${matched.name}" menolak perintah cetak.',
              );
            }
          }
          return PrintExecutionResult(
            ok: true,
            message:
                'Laporan dicetak ke "${matched.name}" (${options.paperType.label}, $copies rangkap).',
          );
        }
      }
      final printed = await Printing.layoutPdf(
        name: data.baseFileName,
        format: pageFormat,
        dynamicLayout: false,
        onLayout: (_) async => pdfBytes,
      );
      return PrintExecutionResult(
        ok: true,
        message: printed
            ? 'Laporan harian (${options.paperType.label}) selesai dikirim ke printer $currentPlatformName.'
            : 'Dialog cetak laporan harian dibatalkan.',
      );
    } catch (e) {
      return PrintExecutionResult(
        ok: false,
        message: 'Gagal mencetak laporan: $e',
      );
    }
  }

  static String _asciiSafe(String input) {
    return input
        .replaceAll('•', '|')
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('Rp ', 'Rp ')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), '');
  }
}
