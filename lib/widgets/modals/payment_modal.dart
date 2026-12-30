import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import 'modal_shell.dart';

class PaymentResult {
  final PaymentMethodOption method;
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
  final Future<TransactionRecord?> Function(PaymentResult result)? onSubmit;

  const PaymentModal({
    super.key,
    required this.controller,
    this.onSubmit,
  });

  @override
  State<PaymentModal> createState() => _PaymentModalState();
}

class _PaymentModalState extends State<PaymentModal> {
  late PaymentMethodOption _method;
  late final TextEditingController _cashCtrl;
  late final TextEditingController _refCtrl;
  final FocusNode _cashFocus = FocusNode();
  bool _copiedAccount = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _method = widget.controller.selectedPaymentMethod;
    final total = widget.controller.totals.total;
    _cashCtrl = TextEditingController(text: total.toString());
    _refCtrl = TextEditingController();

    if (_method.isCash) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusCashInput();
      });
    }
  }

  void _focusCashInput() {
    if (!mounted) return;
    _cashFocus.requestFocus();
    _cashCtrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _cashCtrl.text.length,
    );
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

  void _selectMethod(PaymentMethodOption m) {
    setState(() {
      _method = m;
      _copiedAccount = false;
    });
    widget.controller.setPaymentMethodOption(m);
    if (m.isCash) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focusCashInput());
    }
  }

  void _copyAccountNumber() {
    if (!_method.hasAccountNumber) return;
    Clipboard.setData(ClipboardData(text: _method.accountNumber));
    setState(() => _copiedAccount = true);
    widget.controller.showToast(
      'Nomor rekening ${_method.name} disalin: ${_method.accountNumber}',
    );
  }

  Future<void> _complete() async {
    if (_submitting) return;
    final total = widget.controller.totals.total;
    final cash = int.tryParse(_cashCtrl.text) ?? 0;
    if (_method.isCash && cash < total) return;

    setState(() => _submitting = true);
    widget.controller.setPaymentMethodOption(_method);
    final paymentResult = PaymentResult(
      method: _method,
      paidAmount: _method.isCash ? cash : total,
      transferRef: _refCtrl.text.trim(),
    );

    if (widget.onSubmit != null) {
      try {
        final completed = await widget.onSubmit!(paymentResult);
        if (!mounted) return;
        Navigator.of(context).pop(completed);
      } catch (_) {
        if (mounted) setState(() => _submitting = false);
      }
      return;
    }

    Navigator.of(context).pop(paymentResult);
  }

  IconData _iconForMethod(PaymentMethodOption m) {
    if (m.isCash) return Icons.payments_outlined;
    if (m.isQris) return Icons.qr_code_2_rounded;
    if (m.code.toUpperCase().contains('EDC')) return Icons.credit_card_rounded;
    return Icons.account_balance_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final methods = ctrl.paymentMethods;
    final total = ctrl.totals.total;
    final cust = ctrl.customerDisplayName;
    final cashReceived = int.tryParse(_cashCtrl.text) ?? 0;
    final diff = cashReceived - total;
    final canComplete = !_method.isCash || cashReceived >= total;
    final suggestions = _buildQuickCashSuggestions(total);

    final bindings = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.f1): () {
        if (_method.isCash) {
          setState(() => _cashCtrl.text = total.toString());
        }
      },
      const SingleActivator(LogicalKeyboardKey.keyP, alt: true): () {
        if (_method.isCash) {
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
    };

    final digitKeys = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
    ];
    for (var i = 0; i < methods.length && i < digitKeys.length; i++) {
      final targetMethod = methods[i];
      bindings[SingleActivator(digitKeys[i], alt: true)] =
          () => _selectMethod(targetMethod);
    }

    return CallbackShortcuts(
      bindings: bindings,
      child: Focus(
        autofocus: true,
        child: PosModalShell(
          maxWidth: 550,
          titleWidget: PosModalTitle(
            title: 'Pembayaran',
            subtitle:
                '${ctrl.currentOrderCode} • $cust • ${ctrl.cashierName}${ctrl.activeKios != null ? ' • ${ctrl.activeKios!.name}' : ''}',
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Gradient Total Banner
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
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

              // Dynamic Payment Method List (from server / GET /metode-pembayaran)
              const Text(
                'Metode Pembayaran',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: PosColors.textSecondary,
                ),
              ),
              const SizedBox(height: 7),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: methods.map((m) {
                  final active = _method.id == m.id;
                  return MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _selectMethod(m),
                      child: Container(
                        key: ValueKey('pay_method_${m.id}'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color:
                              active ? PosColors.primary : PosColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color:
                                active ? PosColors.primary : PosColors.border,
                            width: 1.4,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _iconForMethod(m),
                              size: 15,
                              color: active
                                  ? Colors.white
                                  : PosColors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              m.name,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : PosColors.text,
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

              // Dynamic Body based on Selected Payment Method
              if (_method.isCash) ...[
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
                  key: const ValueKey('input_payment_cash'),
                  controller: _cashCtrl,
                  focusNode: _cashFocus,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[-0-9]')),
                  ],
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    if (canComplete) _complete();
                  },
                  style: PosTheme.numStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: diff < 0 ? PosColors.danger : PosColors.text,
                  ),
                  decoration: InputDecoration(
                    prefixText: 'Rp ',
                    prefixStyle: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: diff < 0 ? PosColors.danger : PosColors.textMuted,
                    ),
                    errorText: cashReceived < 0
                        ? 'Nominal uang diterima tidak boleh negatif.'
                        : (diff < 0
                            ? 'Nominal kurang ${formatRupiah(diff.abs())} dari total tagihan.'
                            : null),
                    errorMaxLines: 2,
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
                    errorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: PosColors.danger,
                        width: 2,
                      ),
                    ),
                    focusedErrorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: PosColors.danger,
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
                      onTap: () =>
                          setState(() => _cashCtrl.text = val.toString()),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                // Change / Insufficient Box
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  decoration: BoxDecoration(
                    color:
                        diff < 0 ? PosColors.dangerSoft : PosColors.primarySoft,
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
                          color:
                              diff < 0 ? PosColors.danger : PosColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // Non-cash Method Details (QRIS or Transfer/EDC with server no_rekening)
                if (_method.isQris)
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 12),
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
                          child: Text(
                            '${_method.name.toUpperCase()} • ${_method.accountHolder}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: PosColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: PosColors.border),
                          ),
                          child: const CustomPaint(
                            size: Size(134, 134),
                            painter: _QrisVectorPainter(),
                          ),
                        ),
                        if (_method.hasAccountNumber) ...[
                          const SizedBox(height: 8),
                          Text(
                            _method.accountNumber,
                            style: PosTheme.monoStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: PosColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(14),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: PosColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: PosColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: PosColors.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            _iconForMethod(_method),
                            size: 20,
                            color: PosColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _method.name,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: PosColors.text,
                                ),
                              ),
                              if (_method.hasAccountNumber) ...[
                                const SizedBox(height: 2),
                                Text(
                                  _method.accountNumber,
                                  style: PosTheme.monoStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: PosColors.primary,
                                  ),
                                ),
                              ],
                              if (_method.accountHolder.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'a.n. ${_method.accountHolder}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: PosColors.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (_method.hasAccountNumber) ...[
                          const SizedBox(width: 8),
                          PosSecondaryBtn(
                            label: _copiedAccount ? 'Disalin' : 'Salin',
                            icon: _copiedAccount
                                ? Icons.check_rounded
                                : Icons.copy_rounded,
                            onTap: _copyAccountNumber,
                          ),
                        ],
                      ],
                    ),
                  ),

                const Text(
                  'Referensi / Catatan Pembayaran (Opsional)',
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
                    hintText: 'Contoh: a.n. Ibu Sari / No. Ref 4821',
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
              label: _submitting
                  ? 'Menyimpan...'
                  : 'Selesaikan & Cetak Struk (F2)',
              onTap: (canComplete && !_submitting) ? _complete : null,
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
