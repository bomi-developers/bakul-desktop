import 'package:material_ui/material_ui.dart';
import '../models/pos_models.dart';
import '../services/daily_report_exporter.dart';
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
  static const List<String> _shortWeekdays = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];
  static const List<String> _monthsFull = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  late DateTime _selectedDate;
  late DateTime _stripEndDate; // Rightmost date in the 14-day top calendar strip
  String _selectedCashierId = 'all'; // Only selectable when logged in as Admin
  String? _methodIdFilter;
  bool _exportingExcel = false;
  bool _exportingPdf = false;
  bool _printing = false;

  DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    final today = _dayOnly(DateTime.now());
    _selectedDate = today;
    _stripEndDate = today;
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

  void _selectDate(DateTime date) {
    final today = _dayOnly(DateTime.now());
    final clean = _dayOnly(date);
    if (clean.isAfter(today)) return;

    // Ensure selected date is visible in the 14-day calendar strip
    final stripStart = _stripEndDate.subtract(const Duration(days: 13));
    DateTime nextEnd = _stripEndDate;
    if (clean.isBefore(stripStart)) {
      nextEnd = clean.add(const Duration(days: 6));
      if (nextEnd.isAfter(today)) nextEnd = today;
    } else if (clean.isAfter(_stripEndDate)) {
      nextEnd = clean;
      if (nextEnd.isAfter(today)) nextEnd = today;
    }

    setState(() {
      _selectedDate = clean;
      _stripEndDate = nextEnd;
    });
    _fetchRemoteReport();
  }

  void _shiftCalendarWeek(int deltaDays) {
    final today = _dayOnly(DateTime.now());
    var nextEnd = _stripEndDate.add(Duration(days: deltaDays));
    if (nextEnd.isAfter(today)) nextEnd = today;
    setState(() => _stripEndDate = nextEnd);
  }

  Future<void> _pickDate() async {
    final today = _dayOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today,
    );
    if (picked != null && mounted) {
      _selectDate(picked);
    }
  }

  Future<void> _exportExcel(DailyReportExportData data) async {
    if (_exportingExcel) return;
    setState(() => _exportingExcel = true);
    try {
      final path = await DailyReportExporter.exportExcelToFile(data);
      if (!mounted) return;
      widget.controller.showToast(
        'Excel berhasil diekspor: ${data.baseFileName}.xlsx',
        duration: const Duration(milliseconds: 4500),
        actionLabel: 'Buka File',
        onAction: () => DailyReportExporter.openFileInOs(path),
      );
    } catch (e) {
      if (!mounted) return;
      widget.controller.showToast(
        'Gagal ekspor Excel: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _exportingExcel = false);
    }
  }

  Future<void> _exportPdf(DailyReportExportData data) async {
    if (_exportingPdf) return;
    setState(() => _exportingPdf = true);
    try {
      final path = await DailyReportExporter.exportPdfToFile(data);
      if (!mounted) return;
      widget.controller.showToast(
        'PDF berhasil diekspor: ${data.baseFileName}.pdf',
        duration: const Duration(milliseconds: 4500),
        actionLabel: 'Buka File',
        onAction: () => DailyReportExporter.openFileInOs(path),
      );
    } catch (e) {
      if (!mounted) return;
      widget.controller.showToast(
        'Gagal ekspor PDF: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  Future<void> _printReport(DailyReportExportData data) async {
    if (_printing) return;
    setState(() => _printing = true);
    try {
      await DailyReportExporter.printReport(data);
    } catch (e) {
      if (!mounted) return;
      widget.controller.showToast(
        'Gagal membuka dialog cetak: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final all = ctrl.transactions;
    final today = _dayOnly(DateTime.now());
    final isToday = _sameDay(_selectedDate, today);
    final isAdmin = ctrl.isAdmin;

    final selectedIso =
        '${_selectedDate.year.toString().padLeft(4, '0')}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    final remoteReport = (!ctrl.isDemoMode &&
            ctrl.remoteDailyReport?.tanggal == selectedIso &&
            _methodIdFilter == null)
        ? ctrl.remoteDailyReport
        : null;

    // Collect local/synced transactions for selected date
    final filteredLocal = all.where((t) {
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

    // Merge remote report rows that aren't already in local cache (e.g. clicking an older date)
    final filtered = List<TransactionRecord>.from(filteredLocal);
    if (remoteReport != null) {
      final existingIds = filtered.map((t) => t.id).toSet();
      for (final r in remoteReport.penjualan) {
        if (!existingIds.contains(r.noInvoice)) {
          filtered.add(
            TransactionRecord(
              id: r.noInvoice,
              serverId: r.id,
              syncStatus: TransactionSyncStatus.synced,
              timestamp: r.tanggal,
              kiosName: r.lokasi,
              cashierName: r.kasir,
              customerName: r.customer ?? 'Pelanggan Umum',
              items: const [],
              subtotal: r.total,
              discountAmount: 0,
              total: r.total,
              isCancelled: r.status == 'batal',
              paymentMethodName: 'Lunas',
              paidAmount: r.total,
              changeAmount: 0,
            ),
          );
        }
      }
      filtered.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    }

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

    // Compute peak hour insight
    final hourCounts = <int, int>{};
    for (final trx in filtered) {
      hourCounts[trx.timestamp.hour] =
          (hourCounts[trx.timestamp.hour] ?? 0) + 1;
    }
    String peakHourLabel = '-';
    if (hourCounts.isNotEmpty) {
      final peak = hourCounts.entries.reduce(
        (a, b) => a.value >= b.value ? a : b,
      );
      final h1 = peak.key.toString().padLeft(2, '0');
      final h2 = ((peak.key + 1) % 24).toString().padLeft(2, '0');
      peakHourLabel = '$h1:00–$h2:00 (${peak.value} trx)';
    }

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
    final cashierLabel = isAdmin
        ? (_selectedCashierId == 'all'
            ? 'Semua Kasir'
            : cashiers
                    .where((c) => c.id == _selectedCashierId)
                    .map((c) => c.name)
                    .firstOrNull ??
                'Kasir')
        : ctrl.cashierName;

    // Build export payload for Excel / PDF / Print
    final exportData = DailyReportExportData(
      date: _selectedDate,
      kiosName: ctrl.activeKios?.name ?? 'Kios Sayur Segar',
      cashierFilterLabel: cashierLabel,
      totalRevenue: totalRevenue,
      totalDiscount: totalDiscount,
      totalTransactions: totalTxCount,
      averageBasket: avgBasket,
      cashTotal: cashTotal,
      nonCashTotal: nonCashTotal,
      peakHourLabel: peakHourLabel,
      methodBreakdown: methodBreakdown
          .map(
            (e) => (
              name: e.method.name,
              amount: e.amount,
              pct: totalRevenue <= 0
                  ? 0
                  : ((e.amount / totalRevenue) * 100).round(),
            ),
          )
          .toList(),
      topProducts: topProducts,
      transactions: filtered,
    );

    // Dates that have transactions in local/synced cache (for calendar dot indicator)
    final datesWithData = <String>{};
    for (final t in all) {
      datesWithData.add(
        '${t.timestamp.year}-${t.timestamp.month}-${t.timestamp.day}',
      );
    }

    // 14-day interactive strip ending at _stripEndDate
    final stripDays = List<DateTime>.generate(
      14,
      (i) => _stripEndDate.subtract(Duration(days: 13 - i)),
    );
    final canShiftNext = _stripEndDate.isBefore(today);

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. TOP INTERACTIVE CALENDAR BAR + EXPORT (Excel, PDF, Print)
          Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            decoration: BoxDecoration(
              color: PosColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PosColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Calendar Header & Action Buttons Row
                Row(
                  children: [
                    // Left: Month label + Date Picker + Hari Ini + Cashier filter
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_month_rounded,
                              size: 17,
                              color: PosColors.primary,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              '${_monthsFull[_selectedDate.month - 1]} ${_selectedDate.year}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: PosColors.text,
                              ),
                            ),
                            const SizedBox(width: 10),
                            // Date picker trigger (preserves key for tests & lets user pick any date)
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _pickDate,
                                child: Container(
                                  key: const ValueKey('btn_report_date_picker'),
                                  height: 32,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: PosColors.surfaceSubtle,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: PosColors.border),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.event_outlined,
                                        size: 14,
                                        color: PosColors.primary,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        formatFullDateId(_selectedDate),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: PosColors.text,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 15,
                                        color: PosColors.textSecondary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (!isToday) ...[
                              const SizedBox(width: 6),
                              _MethodPill(
                                label: 'Hari Ini',
                                active: false,
                                onTap: () => _selectDate(today),
                              ),
                            ],
                            const SizedBox(width: 8),

                            // Admin-Only Cashier Filter Dropdown
                            if (isAdmin) ...[
                              Container(
                                key: const ValueKey(
                                  'dropdown_report_cashier_filter',
                                ),
                                height: 32,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: PosColors.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: PosColors.border),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _selectedCashierId,
                                    isDense: true,
                                    icon: const Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      size: 16,
                                      color: PosColors.textSecondary,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12,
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
                            ] else ...[
                              Container(
                                height: 32,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: PosColors.primarySoft,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: PosColors.primaryBorder,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.person_outline_rounded,
                                      size: 14,
                                      color: PosColors.primary,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Kasir: ${ctrl.cashierName}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: PosColors.primaryDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),

                    // Right: Export Excel, Export PDF, Print, Refresh
                    _ExportActionBtn(
                      key: const ValueKey('btn_report_export_excel'),
                      icon: Icons.table_view_rounded,
                      label: _exportingExcel ? 'Excel...' : 'Excel',
                      color: const Color(0xFF166534),
                      bg: const Color(0xFFE6F5EC),
                      border: const Color(0xFFBBE5CB),
                      onTap: _exportingExcel
                          ? null
                          : () => _exportExcel(exportData),
                    ),
                    const SizedBox(width: 6),
                    _ExportActionBtn(
                      key: const ValueKey('btn_report_export_pdf'),
                      icon: Icons.picture_as_pdf_outlined,
                      label: _exportingPdf ? 'PDF...' : 'PDF',
                      color: PosColors.danger,
                      bg: PosColors.dangerSoft,
                      border: PosColors.dangerBorder,
                      onTap:
                          _exportingPdf ? null : () => _exportPdf(exportData),
                    ),
                    const SizedBox(width: 6),
                    _ExportActionBtn(
                      key: const ValueKey('btn_report_print'),
                      icon: Icons.print_outlined,
                      label: _printing ? 'Cetak...' : 'Print',
                      color: const Color(0xFF1D4ED8),
                      bg: const Color(0xFFEBF0FF),
                      border: const Color(0xFFBFDBFE),
                      onTap: _printing ? null : () => _printReport(exportData),
                    ),
                    const SizedBox(width: 6),
                    _ExportActionBtn(
                      icon: Icons.refresh_rounded,
                      label: 'Refresh',
                      color: PosColors.textSecondary,
                      bg: PosColors.surfaceSubtle,
                      border: PosColors.border,
                      onTap: () {
                        _fetchRemoteReport();
                        ctrl.simulateRefresh(
                          label: 'Laporan harian diperbarui',
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Interactive 14-Day Calendar Strip (Auto-selected Today; click any date to view its data)
                Row(
                  children: [
                    _CalendarArrowBtn(
                      icon: Icons.chevron_left_rounded,
                      tooltip: 'Minggu sebelumnya',
                      onTap: () => _shiftCalendarWeek(-7),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: SizedBox(
                        height: 54,
                        child: Row(
                          children: stripDays.map((day) {
                            final selected = _sameDay(day, _selectedDate);
                            final isDayToday = _sameDay(day, today);
                            final hasData = datesWithData.contains(
                              '${day.year}-${day.month}-${day.day}',
                            );
                            final dayKey =
                                'cal_day_${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

                            return Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 2.5),
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    key: ValueKey(dayKey),
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _selectDate(day),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 140),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? PosColors.primary
                                            : (isDayToday
                                                ? PosColors.primarySoft
                                                : PosColors.surfaceSubtle),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: selected
                                              ? PosColors.primary
                                              : (isDayToday
                                                  ? PosColors.primaryBorder
                                                  : PosColors.border),
                                          width: selected ? 1.5 : 1,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            _shortWeekdays[day.weekday - 1],
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: selected
                                                  ? Colors.white
                                                      .withValues(alpha: 0.88)
                                                  : PosColors.textMuted,
                                            ),
                                          ),
                                          const SizedBox(height: 1),
                                          Text(
                                            '${day.day}',
                                            style: PosTheme.numStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                              color: selected
                                                  ? Colors.white
                                                  : (isDayToday
                                                      ? PosColors.primaryDark
                                                      : PosColors.text),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Container(
                                            width: 5,
                                            height: 5,
                                            decoration: BoxDecoration(
                                              color: hasData
                                                  ? (selected
                                                      ? Colors.white
                                                      : PosColors.emeraldLive)
                                                  : Colors.transparent,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _CalendarArrowBtn(
                      icon: Icons.chevron_right_rounded,
                      tooltip: 'Minggu berikutnya',
                      enabled: canShiftNext,
                      onTap: () => _shiftCalendarWeek(7),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. INSIGHT KPI CARDS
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
              const SizedBox(width: 10),
              Expanded(
                child: _ReportKpiCard(
                  icon: Icons.receipt_long_outlined,
                  iconBg: const Color(0xFFEBF0FF),
                  iconColor: const Color(0xFF1D4ED8),
                  label: 'Jumlah Transaksi',
                  value: '$totalTxCount struk',
                  sub: pendingForDay.isNotEmpty
                      ? '${pendingForDay.length} menunggu sinkronisasi'
                      : 'Jam ramai: $peakHourLabel',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ReportKpiCard(
                  icon: Icons.shopping_cart_checkout_rounded,
                  iconBg: PosColors.amberSoft,
                  iconColor: PosColors.amber,
                  label: 'Rata-rata Belanja',
                  value: formatRupiah(avgBasket),
                  sub: '$totalItemsSold baris item terjual',
                ),
              ),
              const SizedBox(width: 10),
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
          const SizedBox(height: 12),

          // 3. INSIGHT ANALYTICS ROW (Payment Breakdown + Top Products)
          SizedBox(
            height: 158,
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: PosColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PosColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Insight Metode Pembayaran',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: PosColors.text,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView.separated(
                            itemCount: methodBreakdown.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 7),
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
                const SizedBox(width: 10),

                Expanded(
                  flex: 5,
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: PosColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PosColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Insight Produk Terlaris',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: PosColors.text,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (topProducts.isEmpty)
                          const Expanded(
                            child: Center(
                              child: Text(
                                'Belum ada penjualan pada tanggal ini',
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
                                      width: 19,
                                      height: 19,
                                      decoration: BoxDecoration(
                                        color: rank == 1
                                            ? PosColors.primarySoft
                                            : PosColors.surfaceSubtle,
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        '$rank',
                                        style: PosTheme.numStyle(
                                          fontSize: 10.5,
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
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: PosColors.text,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${item.count}x',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: PosColors.textMuted,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      formatRupiah(item.revenue),
                                      style: PosTheme.numStyle(
                                        fontSize: 12,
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
          const SizedBox(height: 12),

          // 4. TRANSACTIONS TABLE FOR SELECTED DATE
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: PosColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: PosColors.border),
              ),
              clipBehavior: Clip.hardEdge,
              child: Column(
                children: [
                  // Table Toolbar: Title + Method Filter Pills
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: PosColors.border),
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          isToday
                              ? 'Transaksi Hari Ini (${filtered.length})'
                              : 'Transaksi ${formatFullDateId(_selectedDate)} (${filtered.length})',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: PosColors.text,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _MethodPill(
                                  label: 'Semua Metode',
                                  active: _methodIdFilter == null,
                                  onTap: () =>
                                      setState(() => _methodIdFilter = null),
                                ),
                                ...ctrl.paymentMethods.map(
                                  (m) => Padding(
                                    padding: const EdgeInsets.only(left: 5),
                                    child: _MethodPill(
                                      label: m.name,
                                      active: _methodIdFilter == m.id,
                                      onTap: () =>
                                          setState(() => _methodIdFilter = m.id),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 9,
                    ),
                    color: PosColors.surfaceSubtle,
                    child: const Row(
                      children: [
                        SizedBox(width: 134, child: _RptColHeader('NO. INVOICE')),
                        SizedBox(width: 76, child: _RptColHeader('WAKTU')),
                        Expanded(
                          flex: 3,
                          child: _RptColHeader('PELANGGAN & KASIR'),
                        ),
                        SizedBox(width: 74, child: _RptColHeader('ITEM')),
                        SizedBox(width: 134, child: _RptColHeader('METODE')),
                        SizedBox(
                          width: 120,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _RptColHeader('TOTAL'),
                          ),
                        ),
                        SizedBox(width: 16),
                        SizedBox(
                          width: 96,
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
                        ? Center(
                            child: Text(
                              'Belum ada transaksi pada ${formatFullDateId(_selectedDate)}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: PosColors.textSecondary,
                              ),
                            ),
                          )
                        : SmoothWheelScroll(
                            builder: (context, scrollCtrl) => ListView.builder(
                              controller: scrollCtrl,
                              itemExtent: 56,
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

class _ExportActionBtn extends StatefulWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color bg;
  final Color border;
  final VoidCallback? onTap;

  const _ExportActionBtn({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.bg,
    required this.border,
    this.onTap,
  });

  @override
  State<_ExportActionBtn> createState() => _ExportActionBtnState();
}

class _ExportActionBtnState extends State<_ExportActionBtn> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Opacity(
          opacity: enabled ? 1.0 : 0.6,
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: _hovered ? widget.border.withValues(alpha: 0.4) : widget.bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: widget.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 15, color: widget.color),
                const SizedBox(width: 5),
                Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: widget.color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarArrowBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  const _CalendarArrowBtn({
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
          child: Container(
            width: 30,
            height: 54,
            decoration: BoxDecoration(
              color: enabled ? PosColors.surfaceSubtle : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: enabled
                    ? PosColors.border
                    : PosColors.border.withValues(alpha: 0.4),
              ),
            ),
            alignment: Alignment.center,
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
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: PosColors.textSecondary,
              ),
            ),
            Text(
              '${formatRupiah(amount)} ($pct%)',
              style: PosTheme.numStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3.5),
        Container(
          height: 5.5,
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
            width: 134,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.id,
                  overflow: TextOverflow.ellipsis,
                  style: PosTheme.monoStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (t.isCancelled || t.isUnsynced)
                  Text(
                    t.isCancelled ? 'Dibatalkan' : t.syncStatus.label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: t.isCancelled ? PosColors.danger : PosColors.amber,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 76,
            child: Text(
              formatTimeId(t.timestamp),
              style: PosTheme.numStyle(
                fontSize: 12,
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
                    fontSize: 12.5,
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
            width: 74,
            child: Text(
              t.items.isNotEmpty ? '${t.items.length} item' : '-',
              style: PosTheme.numStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: PosColors.textSecondary,
              ),
            ),
          ),
          SizedBox(
            width: 134,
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
            width: 120,
            child: Text(
              formatRupiah(t.total),
              textAlign: TextAlign.right,
              style: PosTheme.numStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: t.isCancelled ? PosColors.textMuted : PosColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: 96,
            child: Align(
              alignment: Alignment.centerRight,
              child: PosGhostBtn(
                label: 'Struk',
                onTap: widget.onViewReceipt,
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
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: PosColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: PosColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 19, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: PosColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 1.5),
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: PosTheme.numStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: valueColor ?? PosColors.text,
                  ),
                ),
                Text(
                  sub,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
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
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: active ? PosColors.primary : PosColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? PosColors.primary : PosColors.border,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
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
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.4,
        color: PosColors.textMuted,
      ),
    );
  }
}
