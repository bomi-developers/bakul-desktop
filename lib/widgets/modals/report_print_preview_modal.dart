import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import '../../services/daily_report_exporter.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import 'modal_shell.dart';

class ReportPrintPreviewModal extends StatefulWidget {
  final PosController controller;
  final DailyReportExportData reportData;

  const ReportPrintPreviewModal({
    super.key,
    required this.controller,
    required this.reportData,
  });

  @override
  State<ReportPrintPreviewModal> createState() =>
      _ReportPrintPreviewModalState();
}

class _ReportPrintPreviewModalState extends State<ReportPrintPreviewModal> {
  ReportPrintOptions _options = const ReportPrintOptions();
  late final TextEditingController _topCtrl;
  late final TextEditingController _bottomCtrl;
  late final TextEditingController _leftCtrl;
  late final TextEditingController _rightCtrl;

  bool _printing = false;
  bool _savingPdf = false;

  @override
  void initState() {
    super.initState();
    _topCtrl = TextEditingController(text: _fmtMm(_options.marginTopMm));
    _bottomCtrl = TextEditingController(text: _fmtMm(_options.marginBottomMm));
    _leftCtrl = TextEditingController(text: _fmtMm(_options.marginLeftMm));
    _rightCtrl = TextEditingController(text: _fmtMm(_options.marginRightMm));
  }

  @override
  void dispose() {
    _topCtrl.dispose();
    _bottomCtrl.dispose();
    _leftCtrl.dispose();
    _rightCtrl.dispose();
    super.dispose();
  }

  String _fmtMm(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  void _syncMarginControllers(ReportPrintOptions next) {
    _topCtrl.text = _fmtMm(next.marginTopMm);
    _bottomCtrl.text = _fmtMm(next.marginBottomMm);
    _leftCtrl.text = _fmtMm(next.marginLeftMm);
    _rightCtrl.text = _fmtMm(next.marginRightMm);
  }

  void _selectPaperType(ReportPaperType type) {
    final wasThermal = _options.paperType.isThermal;
    final nowThermal = type.isThermal;
    var next = _options.copyWith(
      paperType: type,
      isLandscape: nowThermal ? false : _options.isLandscape,
    );

    if (nowThermal && !wasThermal) {
      next = next.copyWith(
        marginPreset: ReportMarginPreset.narrow,
        marginTopMm: 4,
        marginBottomMm: 5,
        marginLeftMm: 3,
        marginRightMm: 3,
      );
      _syncMarginControllers(next);
    } else if (!nowThermal && wasThermal) {
      next = next.copyWith(
        marginPreset: ReportMarginPreset.normal,
        marginTopMm: 14,
        marginBottomMm: 14,
        marginLeftMm: 14,
        marginRightMm: 14,
      );
      _syncMarginControllers(next);
    }
    setState(() => _options = next);
  }

  void _selectMarginPreset(ReportMarginPreset preset) {
    if (preset == ReportMarginPreset.custom) {
      setState(() => _options = _options.copyWith(marginPreset: preset));
      return;
    }
    final isThermal = _options.paperType.isThermal;
    final mm = isThermal
        ? switch (preset) {
            ReportMarginPreset.narrow => 2.0,
            ReportMarginPreset.normal => 4.0,
            ReportMarginPreset.wide => 7.0,
            ReportMarginPreset.custom => 4.0,
          }
        : preset.defaultMm;
    final next = _options.copyWith(
      marginPreset: preset,
      marginTopMm: mm,
      marginBottomMm: mm,
      marginLeftMm: mm,
      marginRightMm: mm,
    );
    _syncMarginControllers(next);
    setState(() => _options = next);
  }

  void _onCustomMarginChanged() {
    final maxMm = _options.paperType.isThermal ? 15.0 : 45.0;
    double parse(TextEditingController c, double fallback) {
      final raw = c.text.trim().replaceAll(',', '.');
      final val = double.tryParse(raw);
      if (val == null) return fallback;
      return val.clamp(0.0, maxMm);
    }

    setState(() {
      _options = _options.copyWith(
        marginPreset: ReportMarginPreset.custom,
        marginTopMm: parse(_topCtrl, _options.marginTopMm),
        marginBottomMm: parse(_bottomCtrl, _options.marginBottomMm),
        marginLeftMm: parse(_leftCtrl, _options.marginLeftMm),
        marginRightMm: parse(_rightCtrl, _options.marginRightMm),
      );
    });
  }

  Future<void> _savePdf() async {
    if (_savingPdf) return;
    setState(() => _savingPdf = true);
    try {
      final path = await DailyReportExporter.exportPdfToFile(
        widget.reportData,
        options: _options,
      );
      if (!mounted) return;
      widget.controller.showToast(
        'PDF (${_options.paperType.label}) disimpan: ${widget.reportData.baseFileName}.pdf',
        duration: const Duration(milliseconds: 4500),
        actionLabel: 'Buka File',
        onAction: () => DailyReportExporter.openFileInOs(path),
      );
    } catch (e) {
      if (!mounted) return;
      widget.controller.showToast('Gagal menyimpan PDF: $e', isError: true);
    } finally {
      if (mounted) setState(() => _savingPdf = false);
    }
  }

  Future<void> _printNow() async {
    if (_printing) return;
    setState(() => _printing = true);
    try {
      final res = await widget.controller.printDailyReportAsync(
        widget.reportData,
        options: _options,
      );
      if (mounted && res.ok) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxH = (MediaQuery.sizeOf(context).height * 0.86).clamp(520.0, 820.0);
    final settings = widget.controller.printerSettings;
    final targetPrinterLabel = _options.paperType.isThermal
        ? settings.activeReceiptPrinterLabel
        : (settings.reportPrinterName ?? 'Dialog Cetak OS');

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Material(
          color: Colors.transparent,
          child: Container(
            key: const ValueKey('modal_report_print_preview'),
            constraints: BoxConstraints(
              maxWidth: 1080,
              maxHeight: maxH,
            ),
            decoration: BoxDecoration(
              color: PosColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PosColors.border),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x2216211B),
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            clipBehavior: Clip.hardEdge,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 15, 16, 15),
                  decoration: const BoxDecoration(
                    color: PosColors.surface,
                    border: Border(bottom: BorderSide(color: PosColors.border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: PosModalTitle(
                          title: 'Pratinjau Cetak Laporan Harian',
                          subtitle:
                              '${formatFullDateId(widget.reportData.date)} • ${widget.reportData.kiosName} — atur jenis kertas, orientasi, dan margin sebelum cetak',
                        ),
                      ),
                      const SizedBox(width: 12),
                      InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: PosColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: PosColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Main Split Body: Left Settings | Right Live PDF Preview
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Left Controls Sidebar
                      Container(
                        width: 326,
                        decoration: const BoxDecoration(
                          color: PosColors.surface,
                          border: Border(
                            right: BorderSide(color: PosColors.border),
                          ),
                        ),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // 1. Paper Type
                              const _SectionLabel(
                                icon: Icons.description_outlined,
                                title: 'Jenis Kertas',
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                children: ReportPaperType.values.map((type) {
                                  final selected = _options.paperType == type;
                                  return MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: GestureDetector(
                                      key: ValueKey('report_paper_${type.name}'),
                                      onTap: () => _selectPaperType(type),
                                      child: Container(
                                        width: 142,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: selected
                                              ? PosColors.primarySoft
                                              : PosColors.surfaceSubtle,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: selected
                                                ? PosColors.primary
                                                : PosColors.border,
                                            width: selected ? 1.6 : 1,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              type.label,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: selected
                                                    ? PosColors.primaryDark
                                                    : PosColors.text,
                                              ),
                                            ),
                                            Text(
                                              type.sizeLabel,
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                color: PosColors.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 16),

                              // 2. Orientation
                              const _SectionLabel(
                                icon: Icons.screen_rotation_outlined,
                                title: 'Orientasi',
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: _ChoicePill(
                                      key: const ValueKey(
                                        'report_orient_portrait',
                                      ),
                                      icon: Icons.stay_current_portrait_rounded,
                                      label: 'Portrait',
                                      active: !_options.effectiveLandscape,
                                      onTap: () => setState(
                                        () => _options = _options.copyWith(
                                          isLandscape: false,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _ChoicePill(
                                      key: const ValueKey(
                                        'report_orient_landscape',
                                      ),
                                      icon:
                                          Icons.stay_current_landscape_rounded,
                                      label: 'Landscape',
                                      active: _options.effectiveLandscape,
                                      disabled: _options.paperType.isThermal,
                                      onTap: _options.paperType.isThermal
                                          ? null
                                          : () => setState(
                                                () => _options =
                                                    _options.copyWith(
                                                  isLandscape: true,
                                                ),
                                              ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // 3. Margin Preset + Custom mm Inputs
                              const _SectionLabel(
                                icon: Icons.crop_free_rounded,
                                title: 'Margin Halaman (mm)',
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children:
                                    ReportMarginPreset.values.map((preset) {
                                  final active =
                                      _options.marginPreset == preset;
                                  return MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: GestureDetector(
                                      key: ValueKey(
                                        'report_margin_${preset.name}',
                                      ),
                                      onTap: () => _selectMarginPreset(preset),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: active
                                              ? PosColors.primary
                                              : PosColors.surfaceSubtle,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: active
                                                ? PosColors.primary
                                                : PosColors.border,
                                          ),
                                        ),
                                        child: Text(
                                          preset.label,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: active
                                                ? Colors.white
                                                : PosColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MarginField(
                                      key: const ValueKey(
                                        'input_margin_top',
                                      ),
                                      label: 'Atas',
                                      controller: _topCtrl,
                                      onChanged: _onCustomMarginChanged,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _MarginField(
                                      key: const ValueKey(
                                        'input_margin_bottom',
                                      ),
                                      label: 'Bawah',
                                      controller: _bottomCtrl,
                                      onChanged: _onCustomMarginChanged,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MarginField(
                                      key: const ValueKey(
                                        'input_margin_left',
                                      ),
                                      label: 'Kiri',
                                      controller: _leftCtrl,
                                      onChanged: _onCustomMarginChanged,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _MarginField(
                                      key: const ValueKey(
                                        'input_margin_right',
                                      ),
                                      label: 'Kanan',
                                      controller: _rightCtrl,
                                      onChanged: _onCustomMarginChanged,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // 4. Copies
                              const _SectionLabel(
                                icon: Icons.copy_all_outlined,
                                title: 'Jumlah Rangkap',
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [1, 2, 3].map((n) {
                                  final selected = _options.copies == n;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: MouseRegion(
                                      cursor: SystemMouseCursors.click,
                                      child: GestureDetector(
                                        onTap: () => setState(
                                          () => _options = _options.copyWith(
                                            copies: n,
                                          ),
                                        ),
                                        child: Container(
                                          width: 44,
                                          height: 32,
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? PosColors.primary
                                                : PosColors.surfaceSubtle,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            border: Border.all(
                                              color: selected
                                                  ? PosColors.primary
                                                  : PosColors.border,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            '${n}x',
                                            style: PosTheme.numStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: selected
                                                  ? Colors.white
                                                  : PosColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 16),

                              // 5. Target Printer Info
                              Container(
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: PosColors.primarySoft,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: PosColors.primaryBorder,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.print_outlined,
                                      size: 16,
                                      color: PosColors.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Printer Tujuan',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: PosColors.textSecondary,
                                            ),
                                          ),
                                          Text(
                                            targetPrinterLabel,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: PosColors.primaryDark,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Right Live PDF Preview Pane
                      Expanded(
                        child: Container(
                          color: PosColors.receiptBackdrop,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Live Format Info Strip
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: const BoxDecoration(
                                  color: PosColors.surfaceSubtle,
                                  border: Border(
                                    bottom: BorderSide(color: PosColors.border),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.visibility_outlined,
                                      size: 14,
                                      color: PosColors.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Pratinjau: ${_options.paperType.label} '
                                        '(${_options.effectiveLandscape ? 'Landscape' : 'Portrait'}, '
                                        '${_fmtMm(_options.effectiveWidthMm)} x ${_fmtMm(_options.effectiveHeightMm)} mm) • '
                                        'Margin A:${_fmtMm(_options.marginTopMm)} B:${_fmtMm(_options.marginBottomMm)} '
                                        'Ki:${_fmtMm(_options.marginLeftMm)} Ka:${_fmtMm(_options.marginRightMm)} mm',
                                        overflow: TextOverflow.ellipsis,
                                        style: PosTheme.numStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: PosColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Real PDF Raster Preview (or deterministic preview in demo/test mode)
                              Expanded(
                                child: widget.controller.isDemoMode
                                    ? _FallbackPaperPreview(
                                        data: widget.reportData,
                                        options: _options,
                                      )
                                    : PdfPreview(
                                        key: ValueKey(_options.cacheKey),
                                        build: (_) =>
                                            DailyReportExporter.buildPdfBytes(
                                          widget.reportData,
                                          options: _options,
                                        ),
                                        initialPageFormat:
                                            _options.toPdfPageFormat(
                                          transactionCount: widget
                                              .reportData.transactions.length,
                                        ),
                                        useActions: false,
                                        allowPrinting: false,
                                        allowSharing: false,
                                        canChangePageFormat: false,
                                        canChangeOrientation: false,
                                        canDebug: false,
                                        dynamicLayout: false,
                                        maxPageWidth:
                                            _options.paperType.isThermal
                                                ? 340
                                                : 660,
                                        padding: const EdgeInsets.all(20),
                                        scrollViewDecoration:
                                            const BoxDecoration(
                                          color: PosColors.receiptBackdrop,
                                        ),
                                        loadingWidget: const Center(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              CircularProgressIndicator(
                                                strokeWidth: 2.2,
                                                color: PosColors.primary,
                                              ),
                                              SizedBox(height: 10),
                                              Text(
                                                'Menyiapkan pratinjau PDF...',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color:
                                                      PosColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        onError: (_, _) =>
                                            _FallbackPaperPreview(
                                          data: widget.reportData,
                                          options: _options,
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Footer Actions
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 13,
                  ),
                  decoration: const BoxDecoration(
                    color: PosColors.surfaceSubtle,
                    border: Border(top: BorderSide(color: PosColors.border)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      PosGhostBtn(
                        label: 'Batal',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 8),
                      PosSecondaryBtn(
                        label: _savingPdf ? 'Menyimpan...' : 'Simpan PDF',
                        icon: Icons.picture_as_pdf_outlined,
                        onTap: _savingPdf ? null : _savePdf,
                      ),
                      const SizedBox(width: 8),
                      PosPrimaryBtn(
                        key: const ValueKey('btn_confirm_print_report'),
                        label: _printing
                            ? 'Mencetak...'
                            : 'Cetak Sekarang (${_options.paperType.label})',
                        icon: Icons.print_outlined,
                        onTap: _printing ? null : _printNow,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Proportional visual paper preview used in Demo/Test mode or if native raster is unavailable.
class _FallbackPaperPreview extends StatelessWidget {
  final DailyReportExportData data;
  final ReportPrintOptions options;

  const _FallbackPaperPreview({
    required this.data,
    required this.options,
  });

  @override
  Widget build(BuildContext context) {
    final aspect = options.paperType.isThermal
        ? 0.52
        : (options.effectiveWidthMm / options.effectiveHeightMm);
    final paperWidth = options.paperType.isThermal
        ? 290.0
        : (options.effectiveLandscape ? 580.0 : 440.0);
    final padScale = paperWidth / options.effectiveWidthMm;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Center(
        child: Container(
          width: paperWidth,
          constraints: BoxConstraints(minHeight: paperWidth / aspect),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: PosColors.borderStrong),
            boxShadow: const [
              BoxShadow(
                color: Color(0x16000000),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          padding: EdgeInsets.fromLTRB(
            (options.marginLeftMm * padScale).clamp(6, 70),
            (options.marginTopMm * padScale).clamp(6, 70),
            (options.marginRightMm * padScale).clamp(6, 70),
            (options.marginBottomMm * padScale).clamp(6, 70),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'LAPORAN HARIAN KASIR',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: PosColors.primary,
                ),
              ),
              Text(
                '${data.kiosName} | ${formatFullDateId(data.date)}',
                style: const TextStyle(
                  fontSize: 10,
                  color: PosColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              const Divider(height: 1, thickness: 1.2, color: PosColors.primary),
              const SizedBox(height: 10),
              Table(
                border: TableBorder.all(color: PosColors.borderStrong, width: 0.6),
                children: [
                  TableRow(
                    decoration: const BoxDecoration(color: PosColors.primarySoft),
                    children: const [
                      Padding(
                        padding: EdgeInsets.all(5),
                        child: Text(
                          'Indikator',
                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(5),
                        child: Text(
                          'Nilai',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  TableRow(
                    children: [
                      const Padding(
                        padding: EdgeInsets.all(5),
                        child: Text('Total Omzet', style: TextStyle(fontSize: 9.5)),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(5),
                        child: Text(
                          formatRupiah(data.totalRevenue),
                          textAlign: TextAlign.right,
                          style: PosTheme.numStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  TableRow(
                    children: [
                      const Padding(
                        padding: EdgeInsets.all(5),
                        child: Text('Jumlah Transaksi', style: TextStyle(fontSize: 9.5)),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(5),
                        child: Text(
                          '${data.totalTransactions} struk',
                          textAlign: TextAlign.right,
                          style: PosTheme.numStyle(fontSize: 9.5),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Table(
                border: TableBorder.all(color: PosColors.borderStrong, width: 0.6),
                children: [
                  const TableRow(
                    decoration: BoxDecoration(color: PosColors.primary),
                    children: [
                      Padding(
                        padding: EdgeInsets.all(5),
                        child: Text(
                          'Invoice & Pelanggan',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(5),
                        child: Text(
                          'Total',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  ...data.transactions.take(8).map(
                        (t) => TableRow(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(5),
                              child: Text(
                                '${t.id} | ${t.customerName}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 9.5),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(5),
                              child: Text(
                                formatRupiah(t.total),
                                textAlign: TextAlign.right,
                                style: PosTheme.numStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionLabel({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: PosColors.primary),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: PosColors.text,
          ),
        ),
      ],
    );
  }
}

class _ChoicePill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool disabled;
  final VoidCallback? onTap;

  const _ChoicePill({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    this.disabled = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: disabled ? null : onTap,
        child: Opacity(
          opacity: disabled ? 0.45 : 1,
          child: Container(
            height: 36,
            decoration: BoxDecoration(
              color: active ? PosColors.primary : PosColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: active ? PosColors.primary : PosColors.border,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: active ? Colors.white : PosColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : PosColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MarginField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;

  const _MarginField({
    super.key,
    required this.label,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: PosColors.textMuted,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          onChanged: (_) => onChanged(),
          style: PosTheme.numStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            isDense: true,
            suffixText: 'mm',
            suffixStyle: const TextStyle(
              fontSize: 11,
              color: PosColors.textMuted,
            ),
            filled: true,
            fillColor: PosColors.surfaceSubtle,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 9,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(color: PosColors.borderStrong),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(
                color: PosColors.primary,
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
