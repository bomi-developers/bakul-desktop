import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../models/pos_models.dart';
import '../../services/api_exception.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import '../smooth_scroll_view.dart';
import 'modal_shell.dart';

class ShiftModal extends StatefulWidget {
  final PosController controller;
  final bool mandatoryOpen;

  const ShiftModal({
    super.key,
    required this.controller,
    this.mandatoryOpen = false,
  });

  @override
  State<ShiftModal> createState() => _ShiftModalState();
}

class _ShiftModalState extends State<ShiftModal> {
  final TextEditingController _openingCtrl = TextEditingController(text: '0');
  final TextEditingController _closingCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  int _tab = 0; // 0 = Shift Aktif / Buka, 1 = Riwayat Shift
  bool _submitting = false;
  String? _error;
  Map<String, String> _fieldErrors = {};
  ShiftRecord? _closedResult;
  ShiftRecord? _selectedHistoryDetail;

  @override
  void initState() {
    super.initState();
    widget.controller.refreshActiveShift();
    widget.controller.refreshShiftHistory();
  }

  @override
  void dispose() {
    _openingCtrl.dispose();
    _closingCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _openShift() async {
    if (_submitting) return;
    final raw = _openingCtrl.text.trim();
    final modal = int.tryParse(raw);
    if (raw.isEmpty || modal == null) {
      setState(() {
        _error = null;
        _fieldErrors = {'modal_awal': 'Modal awal wajib diisi.'};
      });
      return;
    }
    if (modal < 0) {
      setState(() {
        _error = null;
        _fieldErrors = {'modal_awal': 'Modal awal tidak boleh negatif.'};
      });
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
      _fieldErrors = {};
    });
    try {
      await widget.controller.openShiftAsync(openingCash: modal);
      if (!mounted) return;
      if (widget.mandatoryOpen) {
        Navigator.of(context).pop();
      } else {
        setState(() {
          _submitting = false;
          _closedResult = null;
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      final errs = e.flatFieldErrors;
      setState(() {
        _submitting = false;
        _fieldErrors = Map<String, String>.from(errs);
        _error = errs.containsKey('modal_awal') ? null : e.detailedMessage;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst(RegExp(r'^ApiException\(\d*\):\s*'), '');
      });
    }
  }

  Future<void> _closeShift() async {
    if (_submitting) return;
    final raw = _closingCtrl.text.trim();
    final actual = int.tryParse(raw);
    if (raw.isEmpty || actual == null) {
      setState(() {
        _error = null;
        _fieldErrors = {'uang_fisik': 'Masukkan jumlah uang fisik di laci.'};
      });
      return;
    }
    if (actual < 0) {
      setState(() {
        _error = null;
        _fieldErrors = {'uang_fisik': 'Uang fisik tidak boleh negatif.'};
      });
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
      _fieldErrors = {};
    });
    try {
      final closed = await widget.controller.closeShiftAsync(
        actualCash: actual,
        note: _noteCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _closedResult = closed;
        _closingCtrl.clear();
        _noteCtrl.clear();
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      final errs = e.flatFieldErrors;
      setState(() {
        _submitting = false;
        _fieldErrors = Map<String, String>.from(errs);
        _error = (errs.containsKey('uang_fisik') || errs.containsKey('catatan'))
            ? null
            : e.detailedMessage;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst(RegExp(r'^ApiException\(\d*\):\s*'), '');
      });
    }
  }

  Future<void> _openHistoryDetail(ShiftRecord shift) async {
    final detail = await widget.controller.loadShiftDetail(shift.id);
    if (!mounted) return;
    setState(() => _selectedHistoryDetail = detail ?? shift);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final active = ctrl.activeShift;
        final canDismiss = !widget.mandatoryOpen || active != null;

        return PopScope(
          canPop: canDismiss,
          child: PosModalShell(
            maxWidth: 580,
            showCloseButton: canDismiss,
            titleWidget: PosModalTitle(
              title: active != null ? 'Shift Kasir Aktif' : 'Buka Shift Kasir',
              subtitle: active != null
                  ? '${active.lokasiName} • Dibuka ${formatReceiptDate(active.openedAt)}'
                  : 'Masukkan modal awal laci sebelum mulai menerima transaksi',
            ),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.mandatoryOpen) ...[
                  Container(
                    padding: const EdgeInsets.all(4),
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: PosColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: PosColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _TabPill(
                            label: active != null ? 'Shift Aktif' : 'Buka Shift',
                            active: _tab == 0,
                            onTap: () => setState(() {
                              _tab = 0;
                              _selectedHistoryDetail = null;
                            }),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: _TabPill(
                            label: 'Riwayat Shift (${ctrl.shiftHistory.length})',
                            active: _tab == 1,
                            onTap: () {
                              setState(() {
                                _tab = 1;
                                _selectedHistoryDetail = null;
                              });
                              ctrl.refreshShiftHistory();
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(11),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: PosColors.dangerSoft,
                      borderRadius: BorderRadius.circular(10),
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
                ],
                if (_tab == 0)
                  (_closedResult != null
                      ? _buildRecapCard(_closedResult!, isJustClosed: true)
                      : (active != null
                          ? _buildActiveShiftView(active)
                          : _buildOpenShiftForm(ctrl)))
                else if (_selectedHistoryDetail != null)
                  _buildRecapCard(_selectedHistoryDetail!, isJustClosed: false)
                else
                  _buildHistoryList(ctrl.shiftHistory),
              ],
            ),
            footerActions: [
              if (_selectedHistoryDetail != null)
                PosGhostBtn(
                  label: 'Kembali ke Daftar',
                  onTap: () => setState(() => _selectedHistoryDetail = null),
                ),
              if (canDismiss)
                PosGhostBtn(
                  label: 'Tutup',
                  onTap: () => Navigator.of(context).pop(),
                ),
              if (_tab == 0 && _closedResult == null && active == null)
                PosPrimaryBtn(
                  label: _submitting ? 'Membuka...' : 'Buka Shift Sekarang',
                  icon: Icons.play_arrow_rounded,
                  onTap: _submitting ? null : _openShift,
                ),
              if (_tab == 0 && _closedResult == null && active != null)
                ElevatedButton.icon(
                  onPressed: _submitting ? null : _closeShift,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PosColors.danger,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.lock_outline_rounded, size: 16),
                  label: Text(
                    _submitting ? 'Menutup...' : 'Tutup Shift & Hitung Selisih',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOpenShiftForm(PosController ctrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: PosColors.primarySoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: PosColors.primaryBorder),
          ),
          child: Row(
            children: [
              const Icon(Icons.storefront_rounded, color: PosColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ctrl.activeKios?.name ?? 'Kios Aktif',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: PosColors.primaryDark,
                      ),
                    ),
                    Text(
                      'Kasir: ${ctrl.cashierName}',
                      style: const TextStyle(
                        fontSize: 12,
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
        const Text(
          'Modal Awal Laci (Rp)',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: PosColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey('input_shift_opening_cash'),
          controller: _openingCtrl,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[-0-9]')),
          ],
          onChanged: (_) {
            if (_fieldErrors.containsKey('modal_awal')) {
              setState(() => _fieldErrors.remove('modal_awal'));
            }
          },
          onSubmitted: (_) => _openShift(),
          style: PosTheme.numStyle(fontSize: 20, fontWeight: FontWeight.w800),
          decoration: InputDecoration(
            prefixText: 'Rp ',
            errorText: _fieldErrors['modal_awal'],
            errorMaxLines: 2,
            filled: true,
            fillColor: PosColors.surfaceSubtle,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: PosColors.borderStrong),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: PosColors.primary, width: 1.8),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: PosColors.danger, width: 1.5),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: PosColors.danger, width: 1.8),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [0, 100000, 200000, 500000].map((v) {
            return PosQuickChip(
              label: formatRupiah(v),
              onTap: () => setState(() => _openingCtrl.text = v.toString()),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildActiveShiftView(ShiftRecord shift) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: PosColors.primarySoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: PosColors.primaryBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'SHIFT TERBUKA',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: PosColors.primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${shift.lokasiName} • ${shift.userName}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: PosColors.text,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'Modal Awal',
                    style: TextStyle(
                      fontSize: 11,
                      color: PosColors.textSecondary,
                    ),
                  ),
                  Text(
                    formatRupiah(shift.openingCash),
                    style: PosTheme.numStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: PosColors.primaryDark,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Tutup Shift (Hitung Uang Fisik di Laci)',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: PosColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey('input_shift_closing_cash'),
          controller: _closingCtrl,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[-0-9]')),
          ],
          onChanged: (_) {
            if (_fieldErrors.containsKey('uang_fisik')) {
              setState(() => _fieldErrors.remove('uang_fisik'));
            }
          },
          style: PosTheme.numStyle(fontSize: 20, fontWeight: FontWeight.w800),
          decoration: InputDecoration(
            prefixText: 'Rp ',
            hintText: 'Masukkan total uang tunai di laci',
            errorText: _fieldErrors['uang_fisik'],
            errorMaxLines: 2,
            filled: true,
            fillColor: PosColors.surfaceSubtle,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: PosColors.borderStrong),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: PosColors.primary, width: 1.8),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: PosColors.danger, width: 1.5),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: PosColors.danger, width: 1.8),
            ),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _noteCtrl,
          onChanged: (_) {
            if (_fieldErrors.containsKey('catatan')) {
              setState(() => _fieldErrors.remove('catatan'));
            }
          },
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Catatan tutup shift (opsional)',
            errorText: _fieldErrors['catatan'],
            errorMaxLines: 2,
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
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: PosColors.danger, width: 1.5),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: PosColors.danger, width: 1.8),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecapCard(ShiftRecord shift, {required bool isJustClosed}) {
    final diff = shift.difference ?? 0;
    final diffColor = diff == 0
        ? PosColors.primary
        : (diff > 0 ? const Color(0xFF0369A1) : PosColors.danger);
    final recap = shift.recap;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: PosColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: PosColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isJustClosed
                    ? 'Rekap Shift Berhasil Ditutup'
                    : 'Rekap Shift #${shift.id} (${shift.lokasiName})',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: PosColors.text,
                ),
              ),
              const SizedBox(height: 8),
              _RecapRow('Kasir', shift.userName),
              _RecapRow('Modal Awal', formatRupiah(shift.openingCash)),
              if (recap != null) ...[
                _RecapRow('Transaksi', '${recap.transactionCount} struk'),
                _RecapRow('Tunai Masuk', formatRupiah(recap.cashIn)),
                if (recap.cashOut > 0)
                  _RecapRow('Tunai Keluar (Retur/Batal)', '-${formatRupiah(recap.cashOut)}'),
                if (recap.cashExpenses > 0)
                  _RecapRow('Biaya Laci Tunai', '-${formatRupiah(recap.cashExpenses)}'),
              ],
              const Divider(height: 16),
              _RecapRow(
                'Uang Seharusnya',
                formatRupiah(shift.expectedCash ?? recap?.expectedCash ?? 0),
                bold: true,
              ),
              if (shift.actualCash != null)
                _RecapRow('Uang Fisik', formatRupiah(shift.actualCash!), bold: true),
              if (shift.difference != null)
                _RecapRow(
                  'Selisih',
                  '${diff > 0 ? '+' : ''}${formatRupiah(diff)}',
                  bold: true,
                  valueColor: diffColor,
                ),
              if (recap != null && recap.perMethod.isNotEmpty) ...[
                const Divider(height: 16),
                const Text(
                  'Rincian Per Metode',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: PosColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                ...recap.perMethod.map(
                  (m) => _RecapRow(
                    m.methodName,
                    formatRupiah(m.cashIn - m.cashOut),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (isJustClosed) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: PosSecondaryBtn(
              label: 'Buka Shift Baru',
              icon: Icons.play_arrow_rounded,
              onTap: () => setState(() => _closedResult = null),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHistoryList(List<ShiftRecord> history) {
    if (history.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 30),
        child: Center(
          child: Text(
            'Belum ada riwayat shift',
            style: TextStyle(fontSize: 13, color: PosColors.textSecondary),
          ),
        ),
      );
    }
    return SizedBox(
      height: 290,
      child: SmoothWheelScroll(
        builder: (context, scrollCtrl) => ListView.separated(
          controller: scrollCtrl,
          itemCount: history.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, idx) {
            final s = history[idx];
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                        Row(
                          children: [
                            Text(
                              s.lokasiName,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: s.isOpen
                                    ? PosColors.primarySoft
                                    : PosColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                s.isOpen ? 'Terbuka' : 'Ditutup',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: s.isOpen
                                      ? PosColors.primary
                                      : PosColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${s.userName} • ${formatReceiptDate(s.openedAt)} • Modal ${formatRupiah(s.openingCash)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: PosColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PosGhostBtn(
                    label: 'Rekap',
                    onTap: () => _openHistoryDetail(s),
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

class _TabPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _TabPill({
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

class _RecapRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  const _RecapRow(
    this.label,
    this.value, {
    this.bold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: bold ? PosColors.text : PosColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: PosTheme.numStyle(
              fontSize: bold ? 13.5 : 12.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
              color: valueColor ?? PosColors.text,
            ),
          ),
        ],
      ),
    );
  }
}
