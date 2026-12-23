import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import '../smooth_scroll_view.dart';
import 'modal_shell.dart';

class OpnameModal extends StatefulWidget {
  final PosController controller;

  const OpnameModal({super.key, required this.controller});

  @override
  State<OpnameModal> createState() => _OpnameModalState();
}

class _OpnameModalState extends State<OpnameModal> {
  final TextEditingController _noteCtrl = TextEditingController();
  final Map<String, TextEditingController> _qtyCtrls = {};
  final Map<String, OpnameReason> _reasons = {};

  int _tab = 0; // 0 = Input Opname, 1 = Riwayat Opname
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  List<OpnameBatchItem> _batches = [];

  @override
  void initState() {
    super.initState();
    _loadBatches();
    widget.controller.refreshOpnameHistory();
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    for (final c in _qtyCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _batchKey(OpnameBatchItem b) => '${b.barangId}|${b.expiryDate ?? ''}';

  Future<void> _loadBatches() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.controller.loadOpnameBatches();
      if (!mounted) return;
      for (final c in _qtyCtrls.values) {
        c.dispose();
      }
      _qtyCtrls.clear();
      _reasons.clear();
      for (final b in list) {
        final key = _batchKey(b);
        _qtyCtrls[key] = TextEditingController(text: b.systemStock.toString());
        _reasons[key] = b.isExpired ? OpnameReason.kadaluarsa : OpnameReason.hitung;
      }
      setState(() {
        _batches = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst(RegExp(r'^ApiException\(\d*\):\s*'), '');
      });
    }
  }

  Future<void> _submit() async {
    if (_submitting || _batches.isEmpty) return;
    final changedItems = <Map<String, dynamic>>[];

    for (final b in _batches) {
      final key = _batchKey(b);
      final physical =
          int.tryParse(_qtyCtrls[key]?.text.trim() ?? '') ?? b.systemStock;
      if (physical != b.systemStock) {
        final reason = _reasons[key] ?? OpnameReason.hitung;
        changedItems.add({
          'id_barang': b.barangId,
          if (b.expiryDate != null) 'tanggal_kadaluarsa': b.expiryDate,
          'stok_fisik': physical.clamp(0, 10000000),
          'alasan': reason.apiValue,
        });
      }
    }

    if (changedItems.isEmpty) {
      setState(() => _error = 'Belum ada perubahan stok fisik dari stok sistem.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.controller.submitOpnameAsync(
        note: _noteCtrl.text.trim(),
        items: changedItems,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst(RegExp(r'^ApiException\(\d*\):\s*'), '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    return PosModalShell(
      maxWidth: 700,
      titleWidget: PosModalTitle(
        title: 'Stok Opname Kios',
        subtitle:
            '${ctrl.activeKios?.name ?? 'Kios Aktif'} • Cocokkan stok fisik per batch (satuan kecil / gram)',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Tab Switcher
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
                  child: _OpnameTabBtn(
                    label: 'Hitung Stok Fisik (${_batches.length} batch)',
                    active: _tab == 0,
                    onTap: () => setState(() => _tab = 0),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _OpnameTabBtn(
                    label: 'Riwayat Opname (${ctrl.opnameHistory.length})',
                    active: _tab == 1,
                    onTap: () {
                      setState(() => _tab = 1);
                      ctrl.refreshOpnameHistory();
                    },
                  ),
                ),
              ],
            ),
          ),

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

          if (_tab == 0)
            _buildInputTab(ctrl)
          else
            _buildHistoryTab(ctrl.opnameHistory),
        ],
      ),
      footerActions: [
        PosGhostBtn(
          label: 'Tutup',
          onTap: () => Navigator.of(context).pop(),
        ),
        if (_tab == 0 && ctrl.canCreateOpname)
          PosPrimaryBtn(
            label: _submitting ? 'Menyimpan...' : 'Simpan Hasil Opname',
            icon: Icons.fact_check_outlined,
            onTap: (_loading || _submitting || _batches.isEmpty) ? null : _submit,
          ),
      ],
    );
  }

  Widget _buildInputTab(PosController ctrl) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_batches.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Column(
          children: [
            const Text(
              'Tidak ada batch stok aktif di kios ini.',
              style: TextStyle(fontSize: 13.5, color: PosColors.textSecondary),
            ),
            const SizedBox(height: 10),
            PosSecondaryBtn(
              label: 'Muat Ulang',
              icon: Icons.refresh_rounded,
              onTap: _loadBatches,
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 290,
          decoration: BoxDecoration(
            color: PosColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: PosColors.border),
          ),
          clipBehavior: Clip.hardEdge,
          child: SmoothWheelScroll(
            builder: (context, scrollCtrl) => ListView.builder(
              controller: scrollCtrl,
              itemExtent: 64,
              itemCount: _batches.length,
              itemBuilder: (_, idx) {
                final b = _batches[idx];
                final key = _batchKey(b);
                final qCtrl = _qtyCtrls[key]!;
                final physical = int.tryParse(qCtrl.text.trim()) ?? b.systemStock;
                final diff = physical - b.systemStock;

                return DecoratedBox(
                  decoration: BoxDecoration(
                    color: diff != 0
                        ? PosColors.amberSoft.withValues(alpha: 0.45)
                        : PosColors.surface,
                    border: const Border(
                      bottom: BorderSide(color: PosColors.border),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                b.barangName,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Sistem: ${b.systemStock} ${b.satuanKecil}${b.expiryDate != null ? ' • Exp ${b.expiryDate}' : ''}${b.isExpired ? ' (KADALUARSA)' : ''}',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: b.isExpired
                                      ? PosColors.danger
                                      : PosColors.textSecondary,
                                  fontWeight: b.isExpired
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 92,
                          height: 34,
                          child: TextField(
                            controller: qCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (_) => setState(() {}),
                            style: PosTheme.numStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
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
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: PosColors.primary,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 126,
                          height: 34,
                          child: DropdownButtonHideUnderline(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: PosColors.surface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: PosColors.border),
                              ),
                              child: DropdownButton<OpnameReason>(
                                value: _reasons[key] ?? OpnameReason.hitung,
                                isExpanded: true,
                                isDense: true,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: PosColors.text,
                                ),
                                items: OpnameReason.values
                                    .map(
                                      (r) => DropdownMenuItem(
                                        value: r,
                                        child: Text(
                                          r.label,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _reasons[key] = v);
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _noteCtrl,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Catatan opname (opsional, misal: Cek stok sore)',
            filled: true,
            fillColor: PosColors.surfaceSubtle,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: PosColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: PosColors.primary, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryTab(List<OpnameRecord> list) {
    if (list.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 34),
        child: Center(
          child: Text(
            'Belum ada riwayat stok opname',
            style: TextStyle(fontSize: 13, color: PosColors.textSecondary),
          ),
        ),
      );
    }
    return SizedBox(
      height: 310,
      child: SmoothWheelScroll(
        builder: (context, scrollCtrl) => ListView.separated(
          controller: scrollCtrl,
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, idx) {
            final op = list[idx];
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: PosColors.surface,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: PosColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${op.noOpname} • ${op.lokasiName}',
                          style: PosTheme.monoStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatReceiptDate(op.date)} • Oleh ${op.userName} • ${op.details.length} batch',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: PosColors.textSecondary,
                          ),
                        ),
                        if (op.note.isNotEmpty)
                          Text(
                            op.note,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: PosColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    formatRupiah(op.valueDiff),
                    style: PosTheme.numStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: op.valueDiff < 0
                          ? PosColors.danger
                          : PosColors.primary,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OpnameTabBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _OpnameTabBtn({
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
          height: 34,
          decoration: BoxDecoration(
            color: active ? PosColors.primary : Colors.transparent,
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
