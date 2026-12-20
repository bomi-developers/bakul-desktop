import 'package:material_ui/material_ui.dart';
import '../../data/default_products.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import 'modal_shell.dart';

class HistoryModal extends StatefulWidget {
  final PosController controller;
  final ValueChanged<TransactionRecord> onViewReceipt;

  const HistoryModal({
    super.key,
    required this.controller,
    required this.onViewReceipt,
  });

  @override
  State<HistoryModal> createState() => _HistoryModalState();
}

class _HistoryModalState extends State<HistoryModal> {
  String _shiftFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final allTrx = widget.controller.transactions;
    final now = DateTime.now();

    bool matchesShift(TransactionRecord t) =>
        _shiftFilter == 'all' || t.shiftId == _shiftFilter;

    final filtered = allTrx.where(matchesShift).toList();
    final todayFiltered = filtered.where((t) {
      return t.timestamp.year == now.year &&
          t.timestamp.month == now.month &&
          t.timestamp.day == now.day;
    }).toList();

    final totalRev = todayFiltered.fold<int>(0, (sum, t) => sum + t.total);
    final cashRev = todayFiltered
        .where((t) => t.paymentMethod == PaymentMethod.tunai)
        .fold<int>(0, (sum, t) => sum + t.total);
    final nonCashRev = totalRev - cashRev;

    final filterLabel = _shiftFilter == 'all'
        ? 'Semua Shift'
        : (kShifts[_shiftFilter]?.fullLabel ?? 'Shift 1 (Pagi)');

    return PosModalShell(
      maxWidth: 680,
      titleWidget: PosModalTitle(
        title: 'Riwayat Transaksi & Rekap Hari Ini',
        subtitle: '${formatFullDateId(now)} • $filterLabel',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Shift Filter Tabs
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: PosColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: PosColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ShiftTab(
                    label: 'Semua Shift',
                    active: _shiftFilter == 'all',
                    onTap: () => setState(() => _shiftFilter = 'all'),
                  ),
                  const SizedBox(width: 4),
                  _ShiftTab(
                    label: 'Shift 1 (Pagi)',
                    active: _shiftFilter == 'shift-1',
                    onTap: () => setState(() => _shiftFilter = 'shift-1'),
                  ),
                  const SizedBox(width: 4),
                  _ShiftTab(
                    label: 'Shift 2 (Sore)',
                    active: _shiftFilter == 'shift-2',
                    onTap: () => setState(() => _shiftFilter = 'shift-2'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 4 KPI Stat Cards
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  label: 'Total Omzet',
                  value: formatRupiah(totalRev),
                  accent: PosColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatCard(
                  label: 'Jumlah Transaksi',
                  value: '${todayFiltered.length}',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatCard(
                  label: 'Tunai',
                  value: formatRupiah(cashRev),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatCard(
                  label: 'QRIS & Transfer',
                  value: formatRupiah(nonCashRev),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Transaction List or Empty State
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Column(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: PosColors.primarySoft,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.receipt_long_outlined,
                      size: 26,
                      color: PosColors.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Belum ada transaksi pada $filterLabel',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: PosColors.text,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Transaksi yang sudah selesai akan muncul otomatis di sini dan struknya bisa dilihat ulang.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: PosColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else
            Column(
              children: filtered.take(30).map((t) {
                final isShift1 = t.shiftId == 'shift-1';
                final shiftShort =
                    kShifts[t.shiftId]?.shortLabel ?? 'Shift 1 • Pagi';
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: PosColors.surface,
                    borderRadius: BorderRadius.circular(12),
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
                                  t.id,
                                  style: PosTheme.monoStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isShift1
                                        ? const Color(0xFFE6F5EC)
                                        : PosColors.amberSoft,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    shiftShort,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: isShift1
                                          ? const Color(0xFF166534)
                                          : PosColors.amber,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${formatTimeId(t.timestamp)} • Kasir: ${t.cashierName} • ${t.customerName} • ${t.items.length} item (${t.paymentMethod.label})',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: PosColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        formatRupiah(t.total),
                        style: PosTheme.numStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 10),
                      PosGhostBtn(
                        label: 'Struk',
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onViewReceipt(t);
                        },
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
      footerActions: [
        PosPrimaryBtn(
          label: 'Tutup',
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _ShiftTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ShiftTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? PosColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : PosColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color? accent;

  const _StatCard({
    required this.label,
    required this.value,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PosColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PosColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: PosColors.textSecondary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: PosTheme.numStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: accent ?? PosColors.text,
            ),
          ),
        ],
      ),
    );
  }
}
