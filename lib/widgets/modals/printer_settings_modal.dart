import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../models/pos_models.dart';
import '../../services/printer_service.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import 'modal_shell.dart';

class PrinterSettingsModal extends StatefulWidget {
  final PosController controller;

  const PrinterSettingsModal({
    super.key,
    required this.controller,
  });

  @override
  State<PrinterSettingsModal> createState() => _PrinterSettingsModalState();
}

class _PrinterSettingsModalState extends State<PrinterSettingsModal> {
  late PrinterConnectionMode _connectionMode;
  String? _receiptPrinterUrl;
  String? _receiptPrinterName;
  String? _reportPrinterUrl;
  String? _reportPrinterName;
  late final TextEditingController _hostCtrl;
  late final TextEditingController _portCtrl;
  late final TextEditingController _subtitleCtrl;
  late final TextEditingController _footer1Ctrl;
  late final TextEditingController _footer2Ctrl;
  late ReceiptPaperSize _paperSize;
  late bool _directPrint;
  late bool _autoPrintOnCheckout;
  late bool _openCashDrawer;
  late bool _autoCutPaper;
  late int _copies;

  List<SystemPrinterInfo> _systemPrinters = [];
  bool _loadingPrinters = true;
  bool _testingNetwork = false;
  bool _testingPrint = false;
  bool _saving = false;
  PrintExecutionResult? _statusFeedback;

  @override
  void initState() {
    super.initState();
    final current = widget.controller.printerSettings;
    _connectionMode = current.connectionMode;
    _receiptPrinterUrl = current.receiptPrinterUrl;
    _receiptPrinterName = current.receiptPrinterName;
    _reportPrinterUrl = current.reportPrinterUrl;
    _reportPrinterName = current.reportPrinterName;
    _hostCtrl = TextEditingController(text: current.networkHost);
    _portCtrl = TextEditingController(text: current.networkPort.toString());
    _subtitleCtrl = TextEditingController(text: current.headerSubtitle);
    _footer1Ctrl = TextEditingController(text: current.footerLine1);
    _footer2Ctrl = TextEditingController(text: current.footerLine2);
    _paperSize = current.paperSize;
    _directPrint = current.directPrint;
    _autoPrintOnCheckout = current.autoPrintOnCheckout;
    _openCashDrawer = current.openCashDrawer;
    _autoCutPaper = current.autoCutPaper;
    _copies = current.copies;
    _detectSystemPrinters();
  }

  @override
  void dispose() {
    _hostCtrl.dispose();
    _portCtrl.dispose();
    _subtitleCtrl.dispose();
    _footer1Ctrl.dispose();
    _footer2Ctrl.dispose();
    super.dispose();
  }

  Future<void> _detectSystemPrinters() async {
    setState(() => _loadingPrinters = true);
    final list = await widget.controller.discoverSystemPrinters();
    if (!mounted) return;
    setState(() {
      _systemPrinters = list;
      _loadingPrinters = false;
    });
  }

  PrinterSettings _buildDraftSettings() {
    final parsedPort = int.tryParse(_portCtrl.text.trim()) ?? 9100;
    return PrinterSettings(
      connectionMode: _connectionMode,
      receiptPrinterUrl: _receiptPrinterUrl,
      receiptPrinterName: _receiptPrinterName,
      reportPrinterUrl: _reportPrinterUrl,
      reportPrinterName: _reportPrinterName,
      networkHost: _hostCtrl.text.trim(),
      networkPort: parsedPort.clamp(1, 65535),
      paperSize: _paperSize,
      directPrint: _directPrint,
      autoPrintOnCheckout: _autoPrintOnCheckout,
      openCashDrawer: _openCashDrawer,
      autoCutPaper: _autoCutPaper,
      copies: _copies,
      headerSubtitle: _subtitleCtrl.text.trim(),
      footerLine1: _footer1Ctrl.text.trim(),
      footerLine2: _footer2Ctrl.text.trim(),
    );
  }

  Future<void> _testLanConnection() async {
    if (_testingNetwork) return;
    final port = int.tryParse(_portCtrl.text.trim()) ?? 9100;
    setState(() {
      _testingNetwork = true;
      _statusFeedback = null;
    });
    final res = await widget.controller.testNetworkPrinter(
      _hostCtrl.text.trim(),
      port,
    );
    if (!mounted) return;
    setState(() {
      _testingNetwork = false;
      _statusFeedback = res;
    });
  }

  Future<void> _testPrint() async {
    if (_testingPrint) return;
    setState(() {
      _testingPrint = true;
      _statusFeedback = null;
    });
    final res = await widget.controller.printTestReceiptAsync(
      overrideSettings: _buildDraftSettings(),
    );
    if (!mounted) return;
    setState(() {
      _testingPrint = false;
      _statusFeedback = res;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final draft = _buildDraftSettings();
    if (draft.connectionMode == PrinterConnectionMode.networkEscPos &&
        draft.networkHost.isEmpty) {
      setState(() {
        _statusFeedback = const PrintExecutionResult(
          ok: false,
          message: 'Alamat IP printer LAN wajib diisi untuk mode Thermal LAN.',
        );
      });
      return;
    }
    setState(() => _saving = true);
    await widget.controller.savePrinterSettings(draft);
    if (mounted) Navigator.of(context).pop(draft);
  }

  @override
  Widget build(BuildContext context) {
    final platform = PrinterService.currentPlatformName;

    return PosModalShell(
      maxWidth: 660,
      titleWidget: PosModalTitle(
        title: 'Pengaturan Printer ($platform)',
        subtitle:
            'Konfigurasi printer struk thermal (58mm/80mm) & laporan A4 untuk macOS dan Windows',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // OS Compatibility Info Banner
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: PosColors.primarySoft,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: PosColors.primaryBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.print_rounded,
                  size: 18,
                  color: PosColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sistem Terdeteksi: $platform (Kompatibel macOS & Windows)',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: PosColors.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        PrinterService.platformSetupHint,
                        style: const TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: PosColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Connection Mode Switcher
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: PosColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: PosColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _ModeTabBtn(
                    key: const ValueKey('tab_printer_system'),
                    icon: Icons.usb_rounded,
                    label: 'Printer Sistem (USB / Driver OS)',
                    active:
                        _connectionMode == PrinterConnectionMode.systemDriver,
                    onTap: () => setState(() {
                      _connectionMode = PrinterConnectionMode.systemDriver;
                      _statusFeedback = null;
                    }),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _ModeTabBtn(
                    key: const ValueKey('tab_printer_lan'),
                    icon: Icons.lan_outlined,
                    label: 'Thermal LAN / IP (ESC/POS)',
                    active:
                        _connectionMode == PrinterConnectionMode.networkEscPos,
                    onTap: () => setState(() {
                      _connectionMode = PrinterConnectionMode.networkEscPos;
                      _statusFeedback = null;
                    }),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (_statusFeedback != null) ...[
            Container(
              padding: const EdgeInsets.all(11),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: _statusFeedback!.ok
                    ? PosColors.primarySoft
                    : PosColors.dangerSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _statusFeedback!.ok
                      ? PosColors.primaryBorder
                      : PosColors.dangerBorder,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _statusFeedback!.ok
                        ? Icons.check_circle_outline_rounded
                        : Icons.error_outline_rounded,
                    size: 17,
                    color: _statusFeedback!.ok
                        ? PosColors.primary
                        : PosColors.danger,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _statusFeedback!.message,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _statusFeedback!.ok
                            ? PosColors.primaryDark
                            : PosColors.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Connection Specific Section
          if (_connectionMode == PrinterConnectionMode.systemDriver)
            _buildSystemPrinterSection()
          else
            _buildNetworkEscPosSection(),

          const SizedBox(height: 16),
          const Divider(height: 1, color: PosColors.border),
          const SizedBox(height: 14),

          // Paper Width & Copies Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ukuran Kertas Struk',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PosColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: ReceiptPaperSize.values.map((size) {
                        final selected = _paperSize == size;
                        return MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            key: ValueKey('paper_size_${size.name}'),
                            onTap: () => setState(() => _paperSize = size),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? PosColors.primary
                                    : PosColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: selected
                                      ? PosColors.primary
                                      : PosColors.border,
                                ),
                              ),
                              child: Text(
                                size.shortLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : PosColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _paperSize.description,
                      style: const TextStyle(
                        fontSize: 11,
                        color: PosColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Jumlah Rangkap',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PosColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [1, 2, 3].map((n) {
                        final selected = _copies == n;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              key: ValueKey('printer_copies_$n'),
                              onTap: () => setState(() => _copies = n),
                              child: Container(
                                width: 42,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: selected
                                      ? PosColors.primary
                                      : PosColors.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(9),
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
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Behavior Switches
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: PosColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: PosColors.border),
            ),
            child: Column(
              children: [
                if (_connectionMode == PrinterConnectionMode.systemDriver)
                  _ToggleRow(
                    title: 'Cetak Langsung (Direct Print)',
                    subtitle:
                        'Langsung cetak ke printer terpilih tanpa memunculkan dialog cetak OS',
                    value: _directPrint,
                    onChanged: (v) => setState(() => _directPrint = v),
                  ),
                _ToggleRow(
                  title: 'Cetak Struk Otomatis Setelah Bayar',
                  subtitle:
                      'Begitu pembayaran selesai, struk langsung dikirim ke printer',
                  value: _autoPrintOnCheckout,
                  onChanged: (v) => setState(() => _autoPrintOnCheckout = v),
                ),
                if (_connectionMode == PrinterConnectionMode.networkEscPos) ...[
                  _ToggleRow(
                    title: 'Auto-Cut Kertas Thermal',
                    subtitle:
                        'Kirim perintah potong kertas otomatis (GS V) setelah cetak struk',
                    value: _autoCutPaper,
                    onChanged: (v) => setState(() => _autoCutPaper = v),
                  ),
                  _ToggleRow(
                    title: 'Buka Laci Kasir (Cash Drawer)',
                    subtitle:
                        'Kirim sinyal RJ11 (ESC p) otomatis saat mencetak pembayaran Tunai',
                    value: _openCashDrawer,
                    onChanged: (v) => setState(() => _openCashDrawer = v),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Header & Footer Customization
          const Text(
            'Teks Header & Footer Struk',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: PosColors.textSecondary,
            ),
          ),
          const SizedBox(height: 7),
          _CompactField(
            controller: _subtitleCtrl,
            label: 'Subjudul Kios',
            hint: 'Retail Sembako & Sayur Segar',
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _CompactField(
                  controller: _footer1Ctrl,
                  label: 'Footer Baris 1',
                  hint: 'Terima kasih sudah berbelanja!',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CompactField(
                  controller: _footer2Ctrl,
                  label: 'Footer Baris 2',
                  hint: 'Sayur segar setiap hari',
                ),
              ),
            ],
          ),
        ],
      ),
      footerActions: [
        PosSecondaryBtn(
          label: _testingPrint ? 'Mencetak...' : 'Tes Cetak Struk',
          icon: Icons.receipt_long_outlined,
          onTap: _testingPrint ? null : _testPrint,
        ),
        PosGhostBtn(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(),
        ),
        PosPrimaryBtn(
          label: _saving ? 'Menyimpan...' : 'Simpan Pengaturan',
          icon: Icons.save_outlined,
          onTap: _saving ? null : _save,
        ),
      ],
    );
  }

  Widget _buildSystemPrinterSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Printer Struk (Thermal / Kasir)',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: PosColors.text,
                ),
              ),
            ),
            const SizedBox(width: 8),
            PosSecondaryBtn(
              label: _loadingPrinters ? 'Mendeteksi...' : 'Deteksi Ulang',
              icon: Icons.refresh_rounded,
              onTap: _loadingPrinters ? null : _detectSystemPrinters,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_loadingPrinters)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          )
        else ...[
          // Option: Interactive OS Dialog
          _PrinterOptionTile(
            key: const ValueKey('printer_option_os_dialog'),
            title: 'Dialog Cetak OS (Pilih Manual Saat Cetak)',
            subtitle:
                'Membuka jendela cetak bawaan ${PrinterService.currentPlatformName}',
            selected: _receiptPrinterUrl == null || _receiptPrinterUrl!.isEmpty,
            onTap: () => setState(() {
              _receiptPrinterUrl = null;
              _receiptPrinterName = null;
            }),
          ),
          const SizedBox(height: 6),
          if (_systemPrinters.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: PosColors.amberSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: PosColors.amberBorder),
              ),
              child: const Text(
                'Belum ada printer driver OS terdeteksi. Pasang printer USB/Bluetooth di pengaturan sistem atau gunakan tab Thermal LAN / IP.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: PosColors.amber,
                ),
              ),
            )
          else
            ..._systemPrinters.map((p) {
              final selected = _receiptPrinterUrl == p.url;
              final subtitleParts = <String>[
                if (p.model != null && p.model!.isNotEmpty) p.model!,
                if (p.location != null && p.location!.isNotEmpty) p.location!,
                p.isAvailable ? 'Siap' : 'Offline',
              ];
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _PrinterOptionTile(
                  key: ValueKey('printer_option_${p.url}'),
                  title: p.name,
                  subtitle: subtitleParts.join(' • '),
                  isDefault: p.isDefault,
                  selected: selected,
                  onTap: () => setState(() {
                    _receiptPrinterUrl = p.url;
                    _receiptPrinterName = p.name;
                  }),
                ),
              );
            }),

          // Optional Report A4 Printer Dropdown
          if (_systemPrinters.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'Printer Laporan Harian (A4 — Opsional)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: PosColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: PosColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: PosColors.borderStrong),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String?>(
                  value: _systemPrinters.any((p) => p.url == _reportPrinterUrl)
                      ? _reportPrinterUrl
                      : null,
                  isExpanded: true,
                  isDense: true,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: PosColors.text,
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Gunakan Dialog Cetak OS (Default)'),
                    ),
                    ..._systemPrinters.map(
                      (p) => DropdownMenuItem<String?>(
                        value: p.url,
                        child: Text(p.name, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (url) {
                    setState(() {
                      if (url == null) {
                        _reportPrinterUrl = null;
                        _reportPrinterName = null;
                      } else {
                        final match = _systemPrinters.firstWhere(
                          (p) => p.url == url,
                        );
                        _reportPrinterUrl = match.url;
                        _reportPrinterName = match.name;
                      }
                    });
                  },
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildNetworkEscPosSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Koneksi Thermal LAN / Wi-Fi (RAW ESC/POS)',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: PosColors.text,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Cocok untuk printer thermal Ethernet/Wi-Fi (Epson TM-T82, Xprinter, Blueprint, Rongta) di macOS maupun Windows tanpa perlu instal driver.',
          style: TextStyle(fontSize: 11.5, color: PosColors.textSecondary),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Alamat IP Printer',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: PosColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  TextField(
                    key: const ValueKey('input_printer_lan_host'),
                    controller: _hostCtrl,
                    style: PosTheme.monoStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: '192.168.1.100',
                      filled: true,
                      fillColor: PosColors.surfaceSubtle,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 11,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide:
                            const BorderSide(color: PosColors.borderStrong),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: PosColors.primary,
                          width: 1.6,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 92,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Port',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: PosColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  TextField(
                    key: const ValueKey('input_printer_lan_port'),
                    controller: _portCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: PosTheme.monoStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: '9100',
                      filled: true,
                      fillColor: PosColors.surfaceSubtle,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 11,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide:
                            const BorderSide(color: PosColors.borderStrong),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: PosColors.primary,
                          width: 1.6,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PosSecondaryBtn(
              label: _testingNetwork ? 'Mengecek...' : 'Tes Koneksi',
              icon: Icons.wifi_tethering_rounded,
              onTap: _testingNetwork ? null : _testLanConnection,
            ),
          ],
        ),
      ],
    );
  }
}

class _ModeTabBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ModeTabBtn({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: active ? PosColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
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
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : PosColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrinterOptionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isDefault;
  final bool selected;
  final VoidCallback onTap;

  const _PrinterOptionTile({
    super.key,
    required this.title,
    required this.subtitle,
    this.isDefault = false,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? PosColors.primarySoft : PosColors.surface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected ? PosColors.primary : PosColors.border,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.print_outlined,
                size: 18,
                color: selected ? PosColors.primary : PosColors.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: PosColors.text,
                            ),
                          ),
                        ),
                        if (isDefault) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: PosColors.surfaceSubtle,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: PosColors.border),
                            ),
                            child: const Text(
                              'Default OS',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: PosColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: PosColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 19,
                color: selected ? PosColors.primary : PosColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: PosColors.text,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: PosColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Switch(
            value: value,
            activeTrackColor: PosColors.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _CompactField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;

  const _CompactField({
    required this.controller,
    required this.label,
    required this.hint,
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
          style: const TextStyle(fontSize: 12.5),
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            filled: true,
            fillColor: PosColors.surfaceSubtle,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 9,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(color: PosColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(color: PosColors.primary, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
