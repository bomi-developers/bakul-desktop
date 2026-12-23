import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import 'modal_shell.dart';

class ReturnCancelModal extends StatefulWidget {
  final PosController controller;
  final TransactionRecord transaction;

  const ReturnCancelModal({
    super.key,
    required this.controller,
    required this.transaction,
  });

  @override
  State<ReturnCancelModal> createState() => _ReturnCancelModalState();
}

class _ReturnCancelModalState extends State<ReturnCancelModal> {
  final TextEditingController _reasonCtrl = TextEditingController();
  final Map<int, TextEditingController> _qtyCtrls = {};
  final Map<int, bool> _restockFlags = {};

  late int _mode; // 0 = Retur Barang, 1 = Batalkan Transaksi
  String? _refundMethodId;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _mode = widget.controller.canReturnSale ? 0 : 1;
    final methods = widget.controller.paymentMethods;
    if (methods.isNotEmpty) {
      _refundMethodId = methods.first.id;
    }
    for (final item in widget.transaction.items) {
      if (item.detailId != null && item.remainingReturnableApiQty > 0) {
        _qtyCtrls[item.detailId!] = TextEditingController(text: '0');
        _restockFlags[item.detailId!] = true;
      }
    }
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    for (final c in _qtyCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final reason = _reasonCtrl.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Alasan wajib diisi.');
      return;
    }

    final refundId =
        _refundMethodId != null ? int.tryParse(_refundMethodId!) : null;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      TransactionRecord updated;
      if (_mode == 1) {
        updated = await widget.controller.cancelSaleAsync(
          widget.transaction,
          reason: reason,
          refundMethodId: refundId,
        );
      } else {
        final itemsPayload = <Map<String, dynamic>>[];
        for (final item in widget.transaction.items) {
          final detId = item.detailId;
          if (detId == null) continue;
          final rawQty = int.tryParse(_qtyCtrls[detId]?.text.trim() ?? '') ?? 0;
          if (rawQty > 0) {
            if (rawQty > item.remainingReturnableApiQty) {
              setState(() {
                _submitting = false;
                _error =
                    'Jumlah retur "${item.name}" melebihi sisa (${item.remainingReturnableApiQty}).';
              });
              return;
            }
            itemsPayload.add({
              'id_penjualan_detail': detId,
              'jumlah': rawQty,
              'kembali_ke_stok': _restockFlags[detId] ?? true,
            });
          }
        }
        if (itemsPayload.isEmpty) {
          setState(() {
            _submitting = false;
            _error = 'Masukkan minimal 1 item untuk diretur.';
          });
          return;
        }
        updated = await widget.controller.returnSaleAsync(
          widget.transaction,
          reason: reason,
          refundMethodId: refundId,
          items: itemsPayload,
        );
      }
      if (mounted) Navigator.of(context).pop(updated);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error =
            e.toString().replaceFirst(RegExp(r'^ApiException\(\d*\):\s*'), '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final trx = widget.transaction;
    final canReturn = ctrl.canReturnSale;
    final canCancel = ctrl.canCancelSale;

    return PosModalShell(
      maxWidth: 560,
      titleWidget: PosModalTitle(
        title: 'Retur / Batalkan Transaksi',
        subtitle: '${trx.id} • Total ${formatRupiah(trx.total)} • ${trx.customerName}',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canReturn && canCancel) ...[
            Container(
              padding: const EdgeInsets.all(4),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: PosColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: PosColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _ModeTab(
                      label: 'Retur Barang',
                      active: _mode == 0,
                      onTap: () => setState(() => _mode = 0),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _ModeTab(
                      label: 'Batalkan Penjualan',
                      active: _mode == 1,
                      isDanger: true,
                      onTap: () => setState(() => _mode = 1),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (_error != null)
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: PosColors.dangerSoft,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: PosColors.dangerBorder),
              ),
              child: Text(
                _error!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: PosColors.danger,
                ),
              ),
            ),

          if (_mode == 0) ...[
            const Text(
              'Pilih Jumlah Barang Diretur (dalam satuan kecil / gram)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: PosColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            ...trx.items.where((i) => i.detailId != null).map((item) {
              final detId = item.detailId!;
              final maxQty = item.remainingReturnableApiQty;
              final unitLabel = item.isWeighted ? 'gram' : item.unit;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: PosColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: PosColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Bisa diretur: $maxQty $unitLabel',
                            style: const TextStyle(
                              fontSize: 11,
                              color: PosColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (maxQty > 0) ...[
                      SizedBox(
                        width: 78,
                        height: 34,
                        child: TextField(
                          controller: _qtyCtrls[detId],
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          style: PosTheme.numStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 7,
                            ),
                            filled: true,
                            fillColor: PosColors.surface,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: PosColors.borderStrong,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: 'Kembalikan barang ke stok kios?',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Checkbox(
                              value: _restockFlags[detId] ?? true,
                              onChanged: (v) => setState(
                                () => _restockFlags[detId] = v ?? true,
                              ),
                            ),
                            const Text(
                              'Restok',
                              style: TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ] else
                      const Text(
                        'Sudah diretur',
                        style: TextStyle(
                          fontSize: 11,
                          color: PosColors.textMuted,
                        ),
                      ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 8),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: PosColors.dangerSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: PosColors.dangerBorder),
              ),
              child: const Text(
                'Pembatalan akan membatalkan seluruh transaksi ini, mengembalikan stok ke kios, dan mencatat pengembalian dana.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: PosColors.danger,
                ),
              ),
            ),
          ],

          const Text(
            'Metode Pengembalian Dana',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: PosColors.textSecondary,
            ),
          ),
          const SizedBox(height: 5),
          DropdownButtonFormField<String>(
            initialValue: _refundMethodId,
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: PosColors.surfaceSubtle,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: PosColors.borderStrong),
              ),
            ),
            items: ctrl.paymentMethods
                .map(
                  (m) => DropdownMenuItem(value: m.id, child: Text(m.name)),
                )
                .toList(),
            onChanged: (v) => setState(() => _refundMethodId = v),
          ),
          const SizedBox(height: 11),

          const Text(
            'Alasan *',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: PosColors.textSecondary,
            ),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: _reasonCtrl,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              isDense: true,
              hintText: _mode == 1
                  ? 'Contoh: Salah input barang / dibatalkan pelanggan'
                  : 'Contoh: Barang rusak / kemasan bocor',
              filled: true,
              fillColor: PosColors.surfaceSubtle,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 11,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: PosColors.borderStrong),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: PosColors.primary, width: 1.5),
              ),
            ),
          ),
        ],
      ),
      footerActions: [
        PosGhostBtn(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(),
        ),
        ElevatedButton(
          onPressed: _submitting ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: _mode == 1 ? PosColors.danger : PosColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text(
            _submitting
                ? 'Memproses...'
                : (_mode == 1 ? 'Konfirmasi Pembatalan' : 'Proses Retur'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final bool active;
  final bool isDanger;
  final VoidCallback onTap;

  const _ModeTab({
    required this.label,
    required this.active,
    this.isDanger = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeBg = isDanger ? PosColors.danger : PosColors.primary;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 34,
          decoration: BoxDecoration(
            color: active ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : PosColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
