import 'package:material_ui/material_ui.dart';
import '../data/default_products.dart';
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
  String _shiftFilter = 'all'; // 'all' | 'shift-1' | 'shift-2'
  PaymentMethod? _methodFilter;

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final all = ctrl.transactions;
    final now = DateTime.now();

    final filtered = all.where((t) {
      if (_shiftFilter != 'all' && t.shiftId != _shiftFilter) return false;
      if (_methodFilter != null && t.paymentMethod != _methodFilter) {
        return false;
      }
      return true;
    }).toList();

    final totalRevenue = filtered.fold<int>(0, (s, t) => s + t.total);
    final totalDiscount = filtered.fold<int>(0, (s, t) => s + t.discountAmount);
    final totalItemsSold = filtered.fold<int>(0, (s, t) => s + t.items.length);
    final avgBasket =
        filtered.isEmpty ? 0 : (totalRevenue / filtered.length).round();

    final cashTotal = filtered
        .where((t) => t.paymentMethod == PaymentMethod.tunai)
        .fold<int>(0, (s, t) => s + t.total);
    final qrisTotal = filtered
        .where((t) => t.paymentMethod == PaymentMethod.qris)
        .fold<int>(0, (s, t) => s + t.total);
    final transferTotal = filtered
        .where((t) => t.paymentMethod == PaymentMethod.transfer)
        .fold<int>(0, (s, t) => s + t.total);
    final nonCashTotal = qrisTotal + transferTotal;

    // Aggregate top selling products from filtered transactions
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Filter & Export Bar
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      // Date Pill
                      Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: PosColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: PosColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.calendar_today_rounded,
                              size: 14,
                              color: PosColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              formatFullDateId(now),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: PosColors.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Shift Segmented Filter
                      Container(
                        height: 36,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: PosColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: PosColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ReportSegBtn(
                              label: 'Semua Shift',
                              active: _shiftFilter == 'all',
                              onTap: () =>
                                  setState(() => _shiftFilter = 'all'),
                            ),
                            _ReportSegBtn(
                              label: 'Shift 1',
                              active: _shiftFilter == 'shift-1',
                              onTap: () =>
                                  setState(() => _shiftFilter = 'shift-1'),
                            ),
                            _ReportSegBtn(
                              label: 'Shift 2',
                              active: _shiftFilter == 'shift-2',
                              onTap: () =>
                                  setState(() => _shiftFilter = 'shift-2'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Method Filter Pills
                      _MethodPill(
                        label: 'Semua Metode',
                        active: _methodFilter == null,
                        onTap: () => setState(() => _methodFilter = null),
                      ),
                      const SizedBox(width: 5),
                      _MethodPill(
                        label: 'Tunai',
                        active: _methodFilter == PaymentMethod.tunai,
                        onTap: () => setState(
                          () => _methodFilter = PaymentMethod.tunai,
                        ),
                      ),
                      const SizedBox(width: 5),
                      _MethodPill(
                        label: 'QRIS',
                        active: _methodFilter == PaymentMethod.qris,
                        onTap: () => setState(
                          () => _methodFilter = PaymentMethod.qris,
                        ),
                      ),
                      const SizedBox(width: 5),
                      _MethodPill(
                        label: 'Transfer',
                        active: _methodFilter == PaymentMethod.transfer,
                        onTap: () => setState(
                          () => _methodFilter = PaymentMethod.transfer,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),

              PosSecondaryBtn(
                label: 'Export Laporan',
                icon: Icons.download_rounded,
                onTap: () => ctrl.showToast(
                  'Simulasi export laporan harian (${filtered.length} transaksi) siap diunduh',
                ),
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
                  label: 'Total Omzet Hari Ini',
                  value: formatRupiah(totalRevenue),
                  sub: totalDiscount > 0
                      ? 'Termasuk diskon ${formatRupiah(totalDiscount)}'
                      : 'Pendapatan bersih hari ini',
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
                  value: '${filtered.length} struk',
                  sub: '$totalItemsSold baris item terjual',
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
                  label: 'Non-Tunai (QRIS & TF)',
                  value: formatRupiah(nonCashTotal),
                  sub: 'Tunai: ${formatRupiah(cashTotal)}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Analytics Row (Payment Breakdown + Top Products)
          SizedBox(
            height: 178,
            child: Row(
              children: [
                // Payment Breakdown Card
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
                        const SizedBox(height: 12),
                        _PaymentBarRow(
                          label: 'Tunai',
                          amount: cashTotal,
                          total: totalRevenue,
                          color: PosColors.primary,
                        ),
                        const SizedBox(height: 10),
                        _PaymentBarRow(
                          label: 'QRIS',
                          amount: qrisTotal,
                          total: totalRevenue,
                          color: const Color(0xFF0369A1),
                        ),
                        const SizedBox(height: 10),
                        _PaymentBarRow(
                          label: 'Transfer / Debit',
                          amount: transferTotal,
                          total: totalRevenue,
                          color: PosColors.amber,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Top Products Card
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
                          'Produk Terlaris Hari Ini',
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
                        SizedBox(width: 104, child: _RptColHeader('NO. STRUK')),
                        SizedBox(
                          width: 174,
                          child: _RptColHeader('WAKTU & SHIFT'),
                        ),
                        Expanded(
                          flex: 3,
                          child: _RptColHeader('KASIR & PELANGGAN'),
                        ),
                        SizedBox(width: 84, child: _RptColHeader('ITEM')),
                        SizedBox(width: 96, child: _RptColHeader('METODE')),
                        SizedBox(
                          width: 120,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _RptColHeader('TOTAL'),
                          ),
                        ),
                        SizedBox(
                          width: 118,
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
                              'Belum ada transaksi pada filter ini',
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
        const SizedBox(height: 5),
        Container(
          height: 7,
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
    final isShift1 = t.shiftId == 'shift-1';
    final shiftShort = kShifts[t.shiftId]?.name ?? 'Shift 1';

    Color methodBg;
    Color methodFg;
    switch (t.paymentMethod) {
      case PaymentMethod.tunai:
        methodBg = PosColors.primarySoft;
        methodFg = PosColors.primary;
        break;
      case PaymentMethod.qris:
        methodBg = const Color(0xFFE6F6FB);
        methodFg = const Color(0xFF0369A1);
        break;
      case PaymentMethod.transfer:
        methodBg = PosColors.amberSoft;
        methodFg = PosColors.amber;
        break;
    }

    final rowContent = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          SizedBox(
            width: 104,
            child: Text(
              t.id,
              style: PosTheme.monoStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(
            width: 174,
            child: Row(
              children: [
                Text(
                  formatTimeId(t.timestamp),
                  style: PosTheme.numStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: PosColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 7),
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
            width: 84,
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
            width: 96,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: methodBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  t.paymentMethod.label,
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
            width: 120,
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
          SizedBox(
            width: 118,
            child: Align(
              alignment: Alignment.centerRight,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: widget.onViewReceipt,
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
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

class _ReportSegBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ReportSegBtn({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? PosColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : PosColors.textSecondary,
          ),
        ),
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: active ? PosColors.primarySoft : PosColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? PosColors.primary : PosColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? PosColors.primary : PosColors.textSecondary,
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
