import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import 'desktop_date_time_picker.dart';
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
  static const int _pageSize = 5;

  final TextEditingController _searchCtrl = TextEditingController();
  DateTime? _selectedDate; // null = Semua Tanggal
  String _searchQuery = '';
  int _page = 1;
  String? _loadingDetailId;
  Timer? _detailTimer;

  @override
  void initState() {
    super.initState();
    widget.controller.refreshSalesHistory();
  }

  @override
  void dispose() {
    _detailTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDesktopDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
      title: 'Filter Tanggal Transaksi',
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = picked;
        _page = 1;
      });
      widget.controller.refreshSalesHistory(
        date: picked,
        query: _searchQuery,
      );
    }
  }

  Future<void> _openDetailReceipt(TransactionRecord trx) async {
    if (_loadingDetailId != null) return;
    setState(() => _loadingDetailId = trx.id);
    final detailed = await widget.controller.loadTransactionDetail(trx);
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.onViewReceipt(detailed);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) => _buildModal(context),
    );
  }

  Widget _buildModal(BuildContext context) {
    final ctrl = widget.controller;
    final allTrx = ctrl.transactions;
    final now = DateTime.now();
    final q = _searchQuery.trim().toLowerCase();

    final filtered = allTrx.where((t) {
      if (_selectedDate != null && !_sameDay(t.timestamp, _selectedDate!)) {
        return false;
      }
      if (q.isNotEmpty) {
        return t.id.toLowerCase().contains(q) ||
            t.customerName.toLowerCase().contains(q) ||
            t.cashierName.toLowerCase().contains(q) ||
            t.paymentMethodName.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final totalPages = (filtered.length / _pageSize).ceil().clamp(1, 999);
    final safePage = _page.clamp(1, totalPages);
    final start = (safePage - 1) * _pageSize;
    final pageItems = filtered.skip(start).take(_pageSize).toList();

    final totalRev = filtered.fold<int>(0, (sum, t) => sum + t.total);
    final cashRev = filtered
        .where((t) => t.isCashPayment)
        .fold<int>(0, (sum, t) => sum + t.total);
    final nonCashRev = totalRev - cashRev;

    final dateLabel = _selectedDate == null
        ? 'Semua Tanggal'
        : (_sameDay(_selectedDate!, now)
            ? 'Hari Ini (${formatFullDateId(_selectedDate!)})'
            : formatFullDateId(_selectedDate!));

    return PosModalShell(
      maxWidth: 740,
      titleWidget: PosModalTitle(
        title: 'Riwayat Transaksi',
        subtitle:
            '${ctrl.activeKios?.name ?? 'Kios'} • $dateLabel • ${filtered.length} transaksi',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Search & Date Filter Toolbar
          Row(
            children: [
              // Search invoice / customer
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: TextField(
                    key: const ValueKey('input_history_search'),
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() {
                      _searchQuery = v;
                      _page = 1;
                    }),
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      isDense: true,
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 17,
                        color: PosColors.textMuted,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {
                                  _searchQuery = '';
                                  _page = 1;
                                });
                              },
                              icon: const Icon(Icons.close_rounded, size: 15),
                            )
                          : null,
                      hintText: 'Cari no. invoice atau nama customer...',
                      hintStyle: const TextStyle(
                        color: PosColors.textMuted,
                        fontSize: 12.5,
                      ),
                      filled: true,
                      fillColor: PosColors.surfaceSubtle,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: const BorderSide(color: PosColors.border),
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
                ),
              ),
              const SizedBox(width: 8),

              // Quick Date Filter Chips
              _DateFilterChip(
                label: 'Semua',
                active: _selectedDate == null,
                onTap: () => setState(() {
                  _selectedDate = null;
                  _page = 1;
                }),
              ),
              const SizedBox(width: 5),
              _DateFilterChip(
                label: 'Hari Ini',
                active: _selectedDate != null && _sameDay(_selectedDate!, now),
                onTap: () => setState(() {
                  _selectedDate = now;
                  _page = 1;
                }),
              ),
              const SizedBox(width: 5),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _pickDate,
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: PosColors.surface,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: PosColors.borderStrong),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_month_outlined,
                          size: 15,
                          color: PosColors.primary,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Pilih Tgl',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: PosColors.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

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
                  label: 'Transaksi',
                  value: '${filtered.length}',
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
                  label: 'Non-Tunai',
                  value: formatRupiah(nonCashRev),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Transaction List or Empty State
          if (pageItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Column(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: PosColors.primarySoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.receipt_long_outlined,
                      size: 25,
                      color: PosColors.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Tidak ada transaksi yang cocok',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: PosColors.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Coba ubah tanggal atau kata kunci pencarian invoice / customer.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: PosColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else
            Column(
              children: pageItems.map((t) {
                final isLoadingThis = _loadingDetailId == t.id;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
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
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: t.isCashPayment
                                        ? PosColors.primarySoft
                                        : const Color(0xFFE6F6FB),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    t.paymentMethodName,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: t.isCashPayment
                                          ? PosColors.primary
                                          : const Color(0xFF0369A1),
                                    ),
                                  ),
                                ),
                                if (t.isCancelled) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: PosColors.dangerSoft,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: PosColors.dangerBorder,
                                      ),
                                    ),
                                    child: const Text(
                                      'Dibatalkan',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: PosColors.danger,
                                      ),
                                    ),
                                  ),
                                ] else if (t.totalReturned > 0) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: PosColors.amberSoft,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: PosColors.amberBorder,
                                      ),
                                    ),
                                    child: const Text(
                                      'Ada Retur',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: PosColors.amber,
                                      ),
                                    ),
                                  ),
                                ],
                                if (t.isUnsynced) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: t.syncStatus ==
                                              TransactionSyncStatus.failed
                                          ? PosColors.dangerSoft
                                          : PosColors.amberSoft,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: t.syncStatus ==
                                                TransactionSyncStatus.failed
                                            ? PosColors.dangerBorder
                                            : PosColors.amberBorder,
                                      ),
                                    ),
                                    child: Text(
                                      t.syncStatus.label,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: t.syncStatus ==
                                                TransactionSyncStatus.failed
                                            ? PosColors.danger
                                            : PosColors.amber,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${formatReceiptDate(t.timestamp)} • Kasir: ${t.cashierName} • ${t.customerName} • ${t.items.length} item',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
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
                          color: PosColors.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      PosGhostBtn(
                        label: isLoadingThis ? 'Memuat...' : 'Struk',
                        onTap: isLoadingThis ? null : () => _openDetailReceipt(t),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),

          // Pagination Bar
          if (filtered.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Menampilkan ${start + 1}–${(start + pageItems.length).clamp(0, filtered.length)} dari ${filtered.length} transaksi',
                  style: const TextStyle(
                    fontSize: 12,
                    color: PosColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PageNavBtn(
                      icon: Icons.chevron_left_rounded,
                      enabled: safePage > 1,
                      onTap: () => setState(() => _page = safePage - 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        'Hal $safePage / $totalPages',
                        style: PosTheme.numStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: PosColors.text,
                        ),
                      ),
                    ),
                    _PageNavBtn(
                      icon: Icons.chevron_right_rounded,
                      enabled: safePage < totalPages,
                      onTap: () => setState(() => _page = safePage + 1),
                    ),
                  ],
                ),
              ],
            ),
          ],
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

class _DateFilterChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _DateFilterChip({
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
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: active ? PosColors.primary : PosColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: active ? PosColors.primary : PosColors.border,
            ),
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

class _PageNavBtn extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _PageNavBtn({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: enabled ? PosColors.surface : PosColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: PosColors.border),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 18,
            color: enabled
                ? PosColors.text
                : PosColors.textMuted.withValues(alpha: 0.4),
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
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: PosColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: PosColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: PosColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: PosTheme.numStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: accent ?? PosColors.text,
            ),
          ),
        ],
      ),
    );
  }
}
