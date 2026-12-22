import 'package:material_ui/material_ui.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';
import 'modals/modal_shell.dart';
import 'smooth_scroll_view.dart';

class DailyReportPage extends StatefulWidget {
  final PosController controller;
  final ValueChanged<TransactionRecord> onViewReceipt;

  const DailyReportPage({
    super.key,
    required this.controller,
    required this.onViewReceipt,
  });

  @override
  State<DailyReportPage> createState() => _DailyReportPageState();
}

class _DailyReportPageState extends State<DailyReportPage> {
  DateTime _selectedDate = DateTime.now();
  String _selectedCashierId = 'all'; // Only selectable when logged in as Admin
  String? _methodIdFilter;

  @override
  void initState() {
    super.initState();
    _fetchRemoteReport();
  }

  void _fetchRemoteReport() {
    widget.controller.loadDailyReport(
      date: _selectedDate,
      cashierId: _selectedCashierId,
    );
    widget.controller.refreshSalesHistory(date: _selectedDate);
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
      _fetchRemoteReport();
    }
  }

  void _stepDate(int days) {
    final next = _selectedDate.add(Duration(days: days));
    final today = DateTime.now();
    final todayEnd = DateTime(today.year, today.month, today.day);
    final nextDay = DateTime(next.year, next.month, next.day);
    if (nextDay.isAfter(todayEnd)) return;
    setState(() => _selectedDate = next);
    _fetchRemoteReport();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final all = ctrl.transactions;
    final now = DateTime.now();
    final isToday = _sameDay(_selectedDate, now);
    final isAdmin = ctrl.isAdmin;

    final filtered = all.where((t) {
      if (!_sameDay(t.timestamp, _selectedDate)) return false;
      if (isAdmin) {
        if (_selectedCashierId != 'all' && t.cashierId != _selectedCashierId) {
          return false;
        }
      } else {
        if (t.cashierId != ctrl.cashierId) return false;
      }
      if (_methodIdFilter != null && t.paymentMethodId != _methodIdFilter) {
        return false;
      }
      return true;
    }).toList();

    final selectedIso =
        '${_selectedDate.year.toString().padLeft(4, '0')}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    final remoteReport = (!ctrl.isDemoMode &&
            ctrl.remoteDailyReport?.tanggal == selectedIso &&
            _methodIdFilter == null)
        ? ctrl.remoteDailyReport
        : null;

    final pendingForDay = filtered.where((t) => t.isUnsynced).toList();
    final pendingRev = pendingForDay.fold<int>(0, (s, t) => s + t.total);
    final pendingDisc =
        pendingForDay.fold<int>(0, (s, t) => s + t.discountAmount);
    final pendingCash = pendingForDay
        .where((t) => t.isCashPayment)
        .fold<int>(0, (s, t) => s + t.total);

    final totalTxCount = remoteReport != null
        ? remoteReport.jumlahTransaksi + pendingForDay.length
        : filtered.length;
    final totalRevenue = remoteReport != null
        ? remoteReport.totalPenjualan + pendingRev
        : filtered.fold<int>(0, (s, t) => s + t.total);
    final totalDiscount = remoteReport != null
        ? remoteReport.totalDiskon + pendingDisc
        : filtered.fold<int>(0, (s, t) => s + t.discountAmount);
    final totalItemsSold = filtered.fold<int>(0, (s, t) => s + t.items.length);
    final avgBasket =
        totalTxCount == 0 ? 0 : (totalRevenue / totalTxCount).round();

    final cashTotal = remoteReport != null
        ? remoteReport.perMetode
                .where((m) => m.jenis == 'tunai')
                .fold<int>(0, (s, m) => s + m.total) +
            pendingCash
        : filtered
            .where((t) => t.isCashPayment)
            .fold<int>(0, (s, t) => s + t.total);
    final nonCashTotal = (totalRevenue - cashTotal).clamp(0, 999999999);

    // Dynamic payment breakdown across all payment methods
    final methodPalette = <Color>[
      PosColors.primary,
      const Color(0xFF0369A1),
      PosColors.amber,
      const Color(0xFF7C3AED),
      const Color(0xFF0F766E),
    ];
    final methodBreakdown = ctrl.paymentMethods.asMap().entries.map((entry) {
      final m = entry.value;
      int sum;
      if (remoteReport != null) {
        final remoteAmt = remoteReport.perMetode
            .where((rm) => rm.nama.toLowerCase() == m.name.toLowerCase())
            .fold<int>(0, (s, rm) => s + rm.total);
        final localAmt = pendingForDay
            .where((t) => t.paymentMethodId == m.id)
            .fold<int>(0, (s, t) => s + t.total);
        sum = remoteAmt + localAmt;
      } else {
        sum = filtered
            .where((t) => t.paymentMethodId == m.id)
            .fold<int>(0, (s, t) => s + t.total);
      }
      return (
        method: m,
        amount: sum,
        color: methodPalette[entry.key % methodPalette.length],
      );
    }).toList();

    // Aggregate top selling products
    final Map<String, ({String name, int revenue, int count})> topMap = {};
    for (final trx in filtered) {
      for (final item in trx.items) {
        final existing = topMap[item.productId];
        if (existing == null) {
          topMap[item.productId] = (
            name: item.name,
            revenue: item.subtotal,
            count: 1,
          );
        } else {
          topMap[item.productId] = (
            name: existing.name,
            revenue: existing.revenue + item.subtotal,
            count: existing.count + 1,
          );
        }
      }
    }
    final topProducts = topMap.values.toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));

    final cashiers = ctrl.knownCashiers;

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Filter Bar: Date Picker + Admin Cashier Filter + Method Filter
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      // Interactive Date Stepper + Date Picker
                      Container(
                        height: 36,
                        decoration: BoxDecoration(
                          color: PosColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: PosColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _DateStepIcon(
                              icon: Icons.chevron_left_rounded,
                              tooltip: 'Hari sebelumnya',
                              onTap: () => _stepDate(-1),
                            ),
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _pickDate,
                                child: Container(
                                  key: const ValueKey('btn_report_date_picker'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.calendar_today_rounded,
                                        size: 14,
                                        color: PosColors.primary,
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        formatFullDateId(_selectedDate),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: PosColors.text,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            _DateStepIcon(
                              icon: Icons.chevron_right_rounded,
                              tooltip: 'Hari berikutnya',
                              enabled: !isToday,
                              onTap: () => _stepDate(1),
                            ),
                          ],
                        ),
                      ),
                      if (!isToday) ...[
                        const SizedBox(width: 6),
                        _MethodPill(
                          label: 'Hari Ini',
                          active: false,
                          onTap: () => setState(() => _selectedDate = now),
                        ),
                      ],
                      const SizedBox(width: 10),

                      // Admin-Only Cashier Filter Dropdown
                      if (isAdmin) ...[
                        Container(
                          key: const ValueKey('dropdown_report_cashier_filter'),
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: PosColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: PosColors.border),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedCashierId,
                              isDense: true,
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 17,
                                color: PosColors.textSecondary,
                              ),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: PosColors.text,
                              ),
                              items: [
                                const DropdownMenuItem(
                                  value: 'all',
                                  child: Text('Semua Kasir'),
                                ),
                                ...cashiers.map(
                                  (c) => DropdownMenuItem(
                                    value: c.id,
                                    child: Text(c.name),
                                  ),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _selectedCashierId = v);
                                  _fetchRemoteReport();
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ] else ...[
                        Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          decoration: BoxDecoration(
                            color: PosColors.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: PosColors.primaryBorder),
                          ),
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 15,
                                color: PosColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Kasir: ${ctrl.cashierName}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: PosColors.primaryDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],

                      // Dynamic Method Filter Pills
                      _MethodPill(
                        label: 'Semua Metode',
                        active: _methodIdFilter == null,
                        onTap: () => setState(() => _methodIdFilter = null),
                      ),
                      ...ctrl.paymentMethods.map(
                        (m) => Padding(
                          padding: const EdgeInsets.only(left: 5),
                          child: _MethodPill(
                            label: m.name,
                            active: _methodIdFilter == m.id,
                            onTap: () => setState(() => _methodIdFilter = m.id),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),

              PosSecondaryBtn(
                label: 'Refresh',
                icon: Icons.refresh_rounded,
                onTap: () {
                  _fetchRemoteReport();
                  ctrl.simulateRefresh(
                    label: 'Laporan kasir harian diperbarui',
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 4 Hero KPI Cards
          Row(
            children: [
              Expanded(
                child: _ReportKpiCard(
                  icon: Icons.payments_outlined,
                  iconBg: PosColors.primarySoft,
                  iconColor: PosColors.primary,
                  label: isToday ? 'Total Omzet Hari Ini' : 'Total Omzet',
                  value: formatRupiah(totalRevenue),
                  sub: totalDiscount > 0
                      ? 'Termasuk diskon ${formatRupiah(totalDiscount)}'
                      : 'Pendapatan bersih periode dipilih',
                  valueColor: PosColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ReportKpiCard(
                  icon: Icons.receipt_long_outlined,
                  iconBg: const Color(0xFFEBF0FF),
                  iconColor: const Color(0xFF1D4ED8),
                  label: 'Jumlah Transaksi',
                  value: '$totalTxCount struk',
                  sub: pendingForDay.isNotEmpty
                      ? '${pendingForDay.length} menunggu sinkronisasi'
                      : '$totalItemsSold baris item terjual',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ReportKpiCard(
                  icon: Icons.shopping_cart_checkout_rounded,
                  iconBg: PosColors.amberSoft,
                  iconColor: PosColors.amber,
                  label: 'Rata-rata Belanja',
                  value: formatRupiah(avgBasket),
                  sub: 'Nilai rata-rata per struk',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ReportKpiCard(
                  icon: Icons.qr_code_2_rounded,
                  iconBg: const Color(0xFFE6F6FB),
                  iconColor: const Color(0xFF0369A1),
                  label: 'Non-Tunai',
                  value: formatRupiah(nonCashTotal),
                  sub: 'Tunai: ${formatRupiah(cashTotal)}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Analytics Row (Dynamic Payment Breakdown + Top Products)
          SizedBox(
            height: 186,
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: PosColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PosColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Komposisi Metode Pembayaran',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: PosColors.text,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: ListView.separated(
                            itemCount: methodBreakdown.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final item = methodBreakdown[idx];
                              return _PaymentBarRow(
                                label: item.method.name,
                                amount: item.amount,
                                total: totalRevenue,
                                color: item.color,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                Expanded(
                  flex: 5,
                  child: Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: PosColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PosColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Produk Terlaris',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: PosColors.text,
                          ),
                        ),
                        const SizedBox(height: 9),
                        if (topProducts.isEmpty)
                          const Expanded(
                            child: Center(
                              child: Text(
                                'Belum ada penjualan pada filter ini',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: PosColors.textMuted,
                                ),
                              ),
                            ),
                          )
                        else
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: topProducts
                                  .take(4)
                                  .toList()
                                  .asMap()
                                  .entries
                                  .map((entry) {
                                final rank = entry.key + 1;
                                final item = entry.value;
                                return Row(
                                  children: [
                                    Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: rank == 1
                                            ? PosColors.primarySoft
                                            : PosColors.surfaceSubtle,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        '$rank',
                                        style: PosTheme.numStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: rank == 1
                                              ? PosColors.primary
                                              : PosColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        item.name,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: PosColors.text,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${item.count}x trx',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: PosColors.textMuted,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      formatRupiah(item.revenue),
                                      style: PosTheme.numStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: PosColors.primary,
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Transactions Table
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: PosColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: PosColors.border),
              ),
              clipBehavior: Clip.hardEdge,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    color: PosColors.surfaceSubtle,
                    child: const Row(
                      children: [
                        SizedBox(width: 130, child: _RptColHeader('NO. INVOICE')),
                        SizedBox(width: 84, child: _RptColHeader('WAKTU')),
                        Expanded(
                          flex: 3,
                          child: _RptColHeader('PELANGGAN & KASIR'),
                        ),
                        SizedBox(width: 78, child: _RptColHeader('ITEM')),
                        SizedBox(width: 136, child: _RptColHeader('METODE')),
                        SizedBox(
                          width: 124,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _RptColHeader('TOTAL'),
                          ),
                        ),
                        SizedBox(width: 24),
                        SizedBox(
                          width: 108,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _RptColHeader('STRUK'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: PosColors.border),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'Belum ada transaksi pada tanggal & filter ini',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: PosColors.textSecondary,
                              ),
                            ),
                          )
                        : SmoothWheelScroll(
                            builder: (context, scrollCtrl) => ListView.builder(
                              controller: scrollCtrl,
                              itemExtent: 58,
                              scrollCacheExtent:
                                  const ScrollCacheExtent.pixels(500),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) {
                                final trx = filtered[index];
                                return _ReportTrxRow(
                                  trx: trx,
                                  onViewReceipt: () =>
                                      widget.onViewReceipt(trx),
                                );
                              },
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateStepIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  const _DateStepIcon({
    required this.icon,
    required this.tooltip,
    this.enabled = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onTap : null,
          child: SizedBox(
            width: 30,
            height: 36,
            child: Icon(
              icon,
              size: 18,
              color: enabled
                  ? PosColors.textSecondary
                  : PosColors.textMuted.withValues(alpha: 0.35),
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentBarRow extends StatelessWidget {
  final String label;
  final int amount;
  final int total;
  final Color color;

  const _PaymentBarRow({
    required this.label,
    required this.amount,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = total <= 0 ? 0.0 : (amount / total).clamp(0.0, 1.0);
    final pct = (ratio * 100).round();

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: PosColors.textSecondary,
              ),
            ),
            Text(
              '${formatRupiah(amount)} ($pct%)',
              style: PosTheme.numStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          height: 6,
          decoration: BoxDecoration(
            color: PosColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(999),
          ),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: ratio,
            child: Container(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReportTrxRow extends StatefulWidget {
  final TransactionRecord trx;
  final VoidCallback onViewReceipt;

  const _ReportTrxRow({required this.trx, required this.onViewReceipt});

  @override
  State<_ReportTrxRow> createState() => _ReportTrxRowState();
}

class _ReportTrxRowState extends State<_ReportTrxRow> {
  final ValueNotifier<bool> _hovered = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _hovered.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.trx;
    final methodBg =
        t.isCashPayment ? PosColors.primarySoft : const Color(0xFFE6F6FB);
    final methodFg =
        t.isCashPayment ? PosColors.primary : const Color(0xFF0369A1);

    final rowContent = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          SizedBox(
            width: 130,
            child: Text(
              t.id,
              overflow: TextOverflow.ellipsis,
              style: PosTheme.monoStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(
            width: 84,
            child: Text(
              formatTimeId(t.timestamp),
              style: PosTheme.numStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: PosColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.customerName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: PosColors.text,
                  ),
                ),
                Text(
                  'Kasir: ${t.cashierName}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: PosColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 78,
            child: Text(
              '${t.items.length} item',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: PosColors.textSecondary,
              ),
            ),
          ),
          SizedBox(
            width: 136,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: methodBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  t.paymentMethodName,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: methodFg,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 124,
            child: Text(
              formatRupiah(t.total),
              textAlign: TextAlign.right,
              style: PosTheme.numStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: PosColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 24),
          SizedBox(
            width: 108,
            child: Align(
              alignment: Alignment.centerRight,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: widget.onViewReceipt,
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: PosColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: PosColors.border),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'Lihat Struk',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: PosColors.text,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return MouseRegion(
      onEnter: (_) => _hovered.value = true,
      onExit: (_) => _hovered.value = false,
      child: ValueListenableBuilder<bool>(
        valueListenable: _hovered,
        child: rowContent,
        builder: (_, isHovered, child) {
          return DecoratedBox(
            decoration: BoxDecoration(
              color: isHovered
                  ? PosColors.surfaceHover.withValues(alpha: 0.65)
                  : PosColors.surface,
              border: const Border(
                bottom: BorderSide(color: PosColors.border, width: 1),
              ),
            ),
            child: child,
          );
        },
      ),
    );
  }
}

class _ReportKpiCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final String sub;
  final Color? valueColor;

  const _ReportKpiCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.sub,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PosColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PosColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 21, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: PosColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: PosTheme.numStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    color: valueColor ?? PosColors.text,
                  ),
                ),
                Text(
                  sub,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: PosColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MethodPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _MethodPill({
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
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: active ? PosColors.primary : PosColors.surface,
            borderRadius: BorderRadius.circular(999),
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

class _RptColHeader extends StatelessWidget {
  final String text;
  const _RptColHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
        color: PosColors.textMuted,
      ),
    );
  }
}
