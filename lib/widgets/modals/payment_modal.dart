import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import 'modal_shell.dart';

class PaymentResult {
  final PaymentMethod method;
  final int paidAmount;
  final String transferRef;

  const PaymentResult({
    required this.method,
    required this.paidAmount,
    this.transferRef = '',
  });
}

class PaymentModal extends StatefulWidget {
  final PosController controller;

  const PaymentModal({super.key, required this.controller});

  @override
  State<PaymentModal> createState() => _PaymentModalState();
}

class _PaymentModalState extends State<PaymentModal> {
  late PaymentMethod _method;
  late final TextEditingController _cashCtrl;
  late final TextEditingController _refCtrl;
  final FocusNode _cashFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _method = widget.controller.paymentMethod;
    final total = widget.controller.totals.total;
    _cashCtrl = TextEditingController(text: total.toString());
    _refCtrl = TextEditingController();

    if (_method == PaymentMethod.tunai) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _cashFocus.requestFocus();
        _cashCtrl.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _cashCtrl.text.length,
        );
      });
    }
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    _refCtrl.dispose();
    _cashFocus.dispose();
    super.dispose();
  }

  List<int> _buildQuickCashSuggestions(int total) {
    final set = <int>{total};
    final r5 = ((total / 5000).ceil()) * 5000;
    final r10 = ((total / 10000).ceil()) * 10000;
    final r50 = ((total / 50000).ceil()) * 50000;
    for (final v in [r5, r10, 20000, 50000, r50, 100000]) {
      if (v >= total) set.add(v);
    }
    final sorted = set.toList()..sort();
    return sorted.take(5).toList();
  }

  void _complete() {
    final total = widget.controller.totals.total;
    final cash = int.tryParse(_cashCtrl.text) ?? 0;
    if (_method == PaymentMethod.tunai && cash < total) return;

    widget.controller.setPaymentMethod(_method);
    Navigator.of(context).pop(
      PaymentResult(
        method: _method,
        paidAmount: _method == PaymentMethod.tunai ? cash : total,
        transferRef: _refCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final total = ctrl.totals.total;
    final cust = ctrl.customerName.trim().isEmpty
        ? 'Pelanggan Umum'
        : ctrl.customerName.trim();
    final cashReceived = int.tryParse(_cashCtrl.text) ?? 0;
    final diff = cashReceived - total;
    final canComplete =
        _method != PaymentMethod.tunai || cashReceived >= total;
    final suggestions = _buildQuickCashSuggestions(total);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.digit1, alt: true): () {
          setState(() => _method = PaymentMethod.tunai);
          ctrl.setPaymentMethod(PaymentMethod.tunai);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _cashFocus.requestFocus();
          });
        },
        const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () {
          setState(() => _method = PaymentMethod.qris);
          ctrl.setPaymentMethod(PaymentMethod.qris);
        },
        const SingleActivator(LogicalKeyboardKey.digit3, alt: true): () {
          setState(() => _method = PaymentMethod.transfer);
          ctrl.setPaymentMethod(PaymentMethod.transfer);
        },
        const SingleActivator(LogicalKeyboardKey.f1): () {
          if (_method == PaymentMethod.tunai) {
            setState(() => _cashCtrl.text = total.toString());
          }
        },
        const SingleActivator(LogicalKeyboardKey.keyP, alt: true): () {
          if (_method == PaymentMethod.tunai) {
            setState(() => _cashCtrl.text = total.toString());
          }
        },
        const SingleActivator(LogicalKeyboardKey.f2): () {
          if (canComplete) _complete();
        },
        const SingleActivator(LogicalKeyboardKey.enter, control: true): () {
          if (canComplete) _complete();
        },
        const SingleActivator(LogicalKeyboardKey.enter): () {
          if (canComplete) _complete();
        },
      },
      child: Focus(
        autofocus: true,
        child: PosModalShell(
      maxWidth: 520,
      titleWidget: PosModalTitle(
        title: 'Pembayaran',
        subtitle:
            '${ctrl.currentOrderCode} • $cust • ${ctrl.cashierName} (${ctrl.activeShift.name})',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Gradient Total Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [PosColors.primary, PosColors.primaryDark],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total Tagihan',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                Text(
                  formatRupiah(total),
                  style: PosTheme.numStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Method Switcher Tabs
          Row(
            children: PaymentMethod.values.map((m) {
              final active = _method == m;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: m == PaymentMethod.values.last ? 0 : 8,
                  ),
                  child: InkWell(
                    onTap: () {
                      setState(() => _method = m);
                      ctrl.setPaymentMethod(m);
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      height: 40,
                      decoration: BoxDecoration(
                        color:
                            active ? PosColors.primarySoft : PosColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: active ? PosColors.primary : PosColors.border,
                          width: 1.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        m.modalLabel,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: active ? PosColors.primary : PosColors.text,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Dynamic Section by Method
          if (_method == PaymentMethod.tunai) ...[
            const Text(
              'Uang Diterima (Rp)',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: PosColors.textSecondary,
              ),
            ),
            const SizedBox(height: 7),
            TextField(
              controller: _cashCtrl,
              focusNode: _cashFocus,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (canComplete) _complete();
              },
              style: PosTheme.numStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
              decoration: InputDecoration(
                prefixText: 'Rp ',
                prefixStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: PosColors.textMuted,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: PosColors.borderStrong,
                    width: 2,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: PosColors.primary,
                    width: 2,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Quick Cash Chips
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: suggestions.asMap().entries.map((entry) {
                final val = entry.value;
                final label = entry.key == 0 && val == total
                    ? 'Uang Pas'
                    : formatRupiah(val);
                return PosQuickChip(
                  label: label,
                  onTap: () => setState(() => _cashCtrl.text = val.toString()),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // Change / Insufficient Box
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: diff < 0 ? PosColors.dangerSoft : PosColors.primarySoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: diff < 0
                      ? PosColors.dangerBorder
                      : PosColors.primaryBorder,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Kembalian',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: diff < 0 ? PosColors.danger : PosColors.text,
                    ),
                  ),
                  Text(
                    diff < 0
                        ? 'Kurang ${formatRupiah(diff.abs())}'
                        : formatRupiah(diff),
                    style: PosTheme.numStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: diff < 0 ? PosColors.danger : PosColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_method == PaymentMethod.qris) ...[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: PosColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: PosColors.border),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: PosColors.primarySoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'QRIS • SAYUR SEGAR',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: PosColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PosColors.border),
                      boxShadow: PosTheme.shadowSm,
                    ),
                    child: const CustomPaint(
                      size: Size(148, 148),
                      painter: _QrisVectorPainter(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: 320,
                    child: Text.rich(
                      TextSpan(
                        text: 'Minta pelanggan scan QRIS sebesar ',
                        style: const TextStyle(
                          fontSize: 13,
                          color: PosColors.textSecondary,
                          height: 1.45,
                        ),
                        children: [
                          TextSpan(
                            text: formatRupiah(total),
                            style: PosTheme.numStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: PosColors.text,
                            ),
                          ),
                          const TextSpan(
                            text:
                                ' lalu klik konfirmasi setelah pembayaran masuk.',
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: PosColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: PosColors.border),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Rekening Toko Sayur Segar',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: PosColors.text,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'BCA 8210-4451-90 • Mandiri 137-00-9812445-1',
                    style: TextStyle(
                      fontSize: 13,
                      color: PosColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Catatan / 4 Digit Terakhir Ref (Opsional)',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: PosColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _refCtrl,
              style: const TextStyle(fontSize: 13.5),
              decoration: InputDecoration(
                hintText: 'Contoh: BCA a.n. Ibu Sari / EDC 4821',
                hintStyle: const TextStyle(color: PosColors.textMuted),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: PosColors.borderStrong,
                    width: 1.5,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: PosColors.primary,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      footerActions: [
        PosGhostBtn(
          label: 'Kembali (Esc)',
          onTap: () => Navigator.of(context).pop(),
        ),
        PosPrimaryBtn(
          label: 'Selesaikan & Cetak Struk (F2)',
          onTap: canComplete ? _complete : null,
        ),
      ],
      ),
      ),
    );
  }
}

class _QrisVectorPainter extends CustomPainter {
  const _QrisVectorPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 148.0;
    canvas.scale(scale, scale);

    final dark = Paint()..color = const Color(0xFF18221D);
    final strokeDark = Paint()
      ..color = const Color(0xFF18221D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    final green = Paint()..color = const Color(0xFF1B6B4A);

    void finder(double x, double y) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, 36, 36),
          const Radius.circular(4),
        ),
        strokeDark,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x + 10, y + 10, 16, 16),
          const Radius.circular(2),
        ),
        dark,
      );
    }

    finder(14, 14);
    finder(98, 14);
    finder(14, 98);

    const blocks = [
      Rect.fromLTWH(62, 18, 10, 10),
      Rect.fromLTWH(78, 18, 10, 22),
      Rect.fromLTWH(62, 36, 10, 20),
      Rect.fromLTWH(18, 62, 22, 10),
      Rect.fromLTWH(48, 62, 10, 26),
      Rect.fromLTWH(90, 62, 14, 10),
      Rect.fromLTWH(114, 62, 20, 10),
      Rect.fromLTWH(90, 80, 10, 24),
      Rect.fromLTWH(108, 80, 26, 10),
      Rect.fromLTWH(62, 94, 18, 10),
      Rect.fromLTWH(62, 114, 10, 20),
      Rect.fromLTWH(80, 114, 24, 10),
      Rect.fromLTWH(112, 100, 22, 12),
      Rect.fromLTWH(112, 122, 22, 12),
    ];

    for (final rect in blocks) {
      canvas.drawRect(rect, dark);
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(66, 64, 16, 16),
        const Radius.circular(3),
      ),
      green,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
