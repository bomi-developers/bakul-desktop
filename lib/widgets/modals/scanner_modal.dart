import 'package:material_ui/material_ui.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import 'modal_shell.dart';

class ScannerModal extends StatefulWidget {
  final PosController controller;
  final ValueChanged<String> onSimulateScan;

  const ScannerModal({
    super.key,
    required this.controller,
    required this.onSimulateScan,
  });

  @override
  State<ScannerModal> createState() => _ScannerModalState();
}

class _ScannerModalState extends State<ScannerModal> {
  final TextEditingController _testCtrl = TextEditingController();

  @override
  void dispose() {
    _testCtrl.dispose();
    super.dispose();
  }

  void _runTest(String code) {
    final clean = code.trim();
    if (clean.isEmpty) return;
    Navigator.of(context).pop();
    widget.onSimulateScan(clean);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;

    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        return PosModalShell(
          maxWidth: 460,
          titleWidget: const PosModalTitle(
            title: 'Pengaturan Alat Scanner',
            subtitle: 'Mendukung barcode scanner USB & Bluetooth (HID)',
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Status Card
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: PosColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: PosColors.primaryBorder),
                ),
                child: Column(
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Status Deteksi Otomatis',
                          style: TextStyle(fontSize: 13),
                        ),
                        Text(
                          'Aktif (Global)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: PosColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Scan Terakhir',
                          style: TextStyle(fontSize: 13),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: PosColors.surface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: PosColors.border),
                          ),
                          child: Text(
                            ctrl.lastScannedCode.isEmpty
                                ? 'Belum ada'
                                : ctrl.lastScannedCode,
                            style: PosTheme.monoStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Beep Toggle Row
              InkWell(
                onTap: () => ctrl.setScanBeepEnabled(!ctrl.scanBeepEnabled),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: PosColors.border),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bunyi "Bip" Saat Scan',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Konfirmasi saat barang masuk atau tidak ditemukan',
                              style: TextStyle(
                                fontSize: 12,
                                color: PosColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: ctrl.scanBeepEnabled,
                        activeThumbColor: PosColors.primary,
                        onChanged: ctrl.setScanBeepEnabled,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Help Box
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: PosColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: PosColors.border),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cara Pakai Alat Scanner:',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: PosColors.text,
                      ),
                    ),
                    SizedBox(height: 6),
                    _BulletTip(
                      'Colokkan scanner USB/Bluetooth lalu arahkan ke barcode — atau ketik kode di kolom pencarian lalu Enter.',
                    ),
                    _BulletTip(
                      'Produk yang cocok otomatis langsung masuk ke keranjang.',
                    ),
                    _BulletTip(
                      'Mendukung barcode timbangan digital (13 digit awalan 20/21 + 5 digit PLU + 5 digit gram).',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Test Simulation Input
              const Text(
                'Coba Simulasi Scan Barcode',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: PosColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _testCtrl,
                      onSubmitted: _runTest,
                      style: PosTheme.monoStyle(fontSize: 13),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Contoh: 899100100023 atau SYR-001',
                        hintStyle: const TextStyle(
                          color: PosColors.textMuted,
                          fontSize: 12.5,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: PosColors.borderStrong,
                            width: 1.4,
                          ),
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
                  ),
                  const SizedBox(width: 8),
                  PosSecondaryBtn(
                    label: 'Simulasikan',
                    onTap: () => _runTest(_testCtrl.text),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // 1-Click Demo Scan Chips
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PosQuickChip(
                    label: 'Minyak 1L',
                    onTap: () => _runTest('899100100023'),
                  ),
                  PosQuickChip(
                    label: 'Bayam (Ikat)',
                    onTap: () => _runTest('899100100001'),
                  ),
                  PosQuickChip(
                    label: 'Tomat 500g (Timbangan)',
                    onTap: () => _runTest('2100004005000'),
                  ),
                  PosQuickChip(
                    label: 'Barcode Baru (Tes)',
                    onTap: () => _runTest('899999900099'),
                  ),
                ],
              ),
            ],
          ),
          footerActions: [
            PosPrimaryBtn(
              label: 'Selesai',
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }
}

class _BulletTip extends StatelessWidget {
  final String text;
  const _BulletTip(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '• ',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: PosColors.primary,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                color: PosColors.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
