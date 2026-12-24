import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';
import 'connection_status_pill.dart';

class PosTopBar extends StatefulWidget {
  final PosController controller;
  final VoidCallback onOpenKiosPicker;
  final VoidCallback onOpenAccount;
  final VoidCallback onOpenConnectionStatus;
  final VoidCallback onOpenScanner;
  final VoidCallback onOpenHeldOrders;
  final VoidCallback onOpenHistory;
  final VoidCallback? onOpenShift;
  final VoidCallback? onOpenCashExpense;
  final VoidCallback? onOpenAddProduct;

  const PosTopBar({
    super.key,
    required this.controller,
    required this.onOpenKiosPicker,
    required this.onOpenAccount,
    required this.onOpenConnectionStatus,
    required this.onOpenScanner,
    required this.onOpenHeldOrders,
    required this.onOpenHistory,
    this.onOpenShift,
    this.onOpenCashExpense,
    this.onOpenAddProduct,
  });

  @override
  State<PosTopBar> createState() => _PosTopBarState();
}

class _PosTopBarState extends State<PosTopBar>
    with SingleTickerProviderStateMixin {
  late DateTime _now;
  Timer? _clockTimer;
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _clockTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _syncPulse();
    widget.controller.addListener(_syncPulse);
  }

  void _syncPulse() {
    final shouldRun = widget.controller.currentPage == AppPage.pos;
    if (shouldRun && !_pulseCtrl.isAnimating) {
      _pulseCtrl.repeat();
    } else if (!shouldRun && _pulseCtrl.isAnimating) {
      _pulseCtrl.stop();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncPulse);
    _clockTimer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final heldCount = ctrl.heldOrders.length;
    final kios = ctrl.activeKios;
    final isAdmin = ctrl.isAdmin;

    return Container(
      height: 54,
      color: PosColors.chrome,
      padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final page = ctrl.currentPage;
          final isPos = page == AppPage.pos;
          final showClock = w >= (!isPos || isAdmin ? 1480 : 1280);
          final compact = w < 1020;

          final pageTitle = switch (page) {
            AppPage.pos => '',
            AppPage.products => 'Data Produk Kios',
            AppPage.stock => 'Stok Kios',
            AppPage.warehouseRequests => 'Permintaan Barang Gudang',
            AppPage.warehouseStock => 'Stok Gudang Pusat',
            AppPage.dailyReport => 'Laporan Harian',
          };

          return Row(
            children: [
              // Full horizontal Kios Sayur Segar Logo
              Padding(
                padding: const EdgeInsets.only(left: 2),
                child: Image.asset(
                  'assets/images/logo-sayur-segar.png',
                  height: 36,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 1,
                height: 22,
                color: PosColors.borderStrong,
              ),
              const SizedBox(width: 12),

              // Flexible Middle Zone: Page Title + Active Kios Pill + Account Pill
              Expanded(
                child: Row(
                  children: [
                    if (pageTitle.isNotEmpty) ...[
                      if (w >= 960)
                        Text(
                          pageTitle,
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: PosColors.text,
                          ),
                        )
                      else
                        Flexible(
                          child: Text(
                            pageTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: PosColors.text,
                            ),
                          ),
                        ),
                      const SizedBox(width: 12),
                      Container(
                        width: 1,
                        height: 20,
                        color: PosColors.borderStrong,
                      ),
                      const SizedBox(width: 12),
                    ],

                    // Kios/Location Picker Pill (locked if user is bound to 1 kios/gudang)
                    Flexible(
                      child: Tooltip(
                        message: ctrl.isUnassignedLocation
                            ? ctrl.unassignedLocationMessage
                            : (ctrl.canSwitchKios
                                ? 'Klik untuk mengganti Kios Aktif'
                                : '${ctrl.isBoundToGudang ? 'Gudang' : 'Kios'} terkunci sesuai penempatan akun'),
                        child: MouseRegion(
                          cursor: ctrl.canSwitchKios
                              ? SystemMouseCursors.click
                              : SystemMouseCursors.basic,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: ctrl.canSwitchKios
                                ? widget.onOpenKiosPicker
                                : null,
                            child: Container(
                              key: const ValueKey('btn_topbar_kios'),
                              height: 34,
                              padding: const EdgeInsets.fromLTRB(9, 0, 8, 0),
                              decoration: BoxDecoration(
                                color: ctrl.isUnassignedLocation
                                    ? PosColors.amberSoft
                                    : PosColors.primarySoft,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: ctrl.isUnassignedLocation
                                      ? PosColors.amberBorder
                                      : PosColors.primaryBorder,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    ctrl.isUnassignedLocation
                                        ? Icons.location_off_outlined
                                        : (ctrl.isBoundToGudang
                                            ? Icons.warehouse_outlined
                                            : Icons.storefront_rounded),
                                    size: 15,
                                    color: ctrl.isUnassignedLocation
                                        ? PosColors.amber
                                        : PosColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      ctrl.isUnassignedLocation
                                          ? 'Belum Ditempatkan'
                                          : (kios?.name ?? 'Pilih Kios'),
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: ctrl.isUnassignedLocation
                                            ? PosColors.amber
                                            : PosColors.primaryDark,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  Icon(
                                    ctrl.canSwitchKios
                                        ? Icons.keyboard_arrow_down_rounded
                                        : Icons.lock_outline_rounded,
                                    size: ctrl.canSwitchKios ? 16 : 13,
                                    color: ctrl.isUnassignedLocation
                                        ? PosColors.amber
                                        : PosColors.primary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Account Pill (replaces old Shift 1/2 toggle)
                    Flexible(
                      child: Tooltip(
                        message: 'Menu Akun Saya (Info Pegawai, Ganti Password, Logout)',
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: widget.onOpenAccount,
                            child: Container(
                              key: const ValueKey('btn_topbar_account'),
                              height: 34,
                              padding: const EdgeInsets.fromLTRB(5, 0, 10, 0),
                              decoration: BoxDecoration(
                                color: PosColors.surface,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: PosColors.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: const BoxDecoration(
                                      color: PosColors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      getInitials(ctrl.cashierName),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Text(
                                      ctrl.cashierName,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: PosColors.text,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isAdmin
                                            ? const Color(0xFFEBF0FF)
                                            : const Color(0xFFE6F5EC),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        ctrl.currentRole.label,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: isAdmin
                                              ? const Color(0xFF1D4ED8)
                                              : const Color(0xFF166534),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 10),

              // Right Action Pills
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConnectionStatusPill(
                    status: ctrl.connectionStatus,
                    compact: compact,
                    pendingCount: ctrl.pendingTransactionCount,
                    failedCount: ctrl.failedTransactionCount,
                    onTap: widget.onOpenConnectionStatus,
                  ),
                  const SizedBox(width: 7),

                  if (widget.onOpenShift != null) ...[
                    _TopbarActionButton(
                      icon: ctrl.activeShift != null
                          ? Icons.lock_open_rounded
                          : Icons.schedule_outlined,
                      label: compact
                          ? null
                          : (ctrl.activeShift != null
                              ? 'Shift Buka'
                              : 'Shift'),
                      tooltip: ctrl.activeShift != null
                          ? 'Shift kasir sedang terbuka — klik untuk tutup/rekap'
                          : 'Buka / kelola shift kasir',
                      onTap: widget.onOpenShift!,
                    ),
                    const SizedBox(width: 7),
                  ],

                  if (widget.onOpenCashExpense != null &&
                      ctrl.canRecordExpense) ...[
                    _TopbarActionButton(
                      icon: Icons.payments_outlined,
                      label: compact ? null : 'Biaya',
                      tooltip: 'Catat pengeluaran laci kasir',
                      onTap: widget.onOpenCashExpense!,
                    ),
                    const SizedBox(width: 7),
                  ],

                  if (isPos) ...[
                    _ScannerChip(
                      flashState: ctrl.scannerFlash,
                      pulseAnimation: _pulseCtrl,
                      compact: compact,
                      onTap: widget.onOpenScanner,
                    ),
                    const SizedBox(width: 7),
                  ],

                  if (showClock) ...[
                    Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: PosColors.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: PosColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: PosColors.textMuted,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            formatClockChip(_now),
                            style: PosTheme.numStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: PosColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 7),
                  ],

                  if (isPos) ...[
                    _TopbarActionButton(
                      icon: Icons.pause_rounded,
                      label: compact ? null : 'Ditahan',
                      tooltip: 'Lihat pesanan ditahan (Draft)',
                      badgeCount: heldCount,
                      onTap: widget.onOpenHeldOrders,
                    ),
                    const SizedBox(width: 7),
                    _TopbarActionButton(
                      icon: Icons.history_rounded,
                      label: compact ? null : 'Riwayat',
                      tooltip: 'Riwayat & pencarian transaksi',
                      onTap: widget.onOpenHistory,
                    ),
                    if (isAdmin && widget.onOpenAddProduct != null) ...[
                      const SizedBox(width: 7),
                      _TopbarActionButton(
                        icon: Icons.add_rounded,
                        label: compact ? null : 'Produk Baru',
                        tooltip: 'Tambah master produk baru (Admin)',
                        isSecondaryPrimary: true,
                        onTap: widget.onOpenAddProduct!,
                      ),
                    ],
                  ] else ...[
                    _TopbarActionButton(
                      icon: Icons.history_rounded,
                      label: compact ? null : 'Riwayat',
                      tooltip: 'Riwayat & pencarian transaksi',
                      onTap: widget.onOpenHistory,
                    ),
                    const SizedBox(width: 7),
                    _TopbarActionButton(
                      icon: Icons.point_of_sale_rounded,
                      label: compact ? null : 'Buka Kasir',
                      tooltip: 'Kembali ke layar Kasir (Ctrl+1)',
                      isSecondaryPrimary: true,
                      onTap: () => ctrl.setPage(AppPage.pos),
                    ),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ScannerChip extends StatefulWidget {
  final ScannerFlashState flashState;
  final Animation<double> pulseAnimation;
  final bool compact;
  final VoidCallback onTap;

  const _ScannerChip({
    required this.flashState,
    required this.pulseAnimation,
    required this.compact,
    required this.onTap,
  });

  @override
  State<_ScannerChip> createState() => _ScannerChipState();
}

class _ScannerChipState extends State<_ScannerChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color border;
    Color fg;
    Color dotColor;

    switch (widget.flashState) {
      case ScannerFlashState.success:
        bg = PosColors.primary;
        border = PosColors.primary;
        fg = Colors.white;
        dotColor = Colors.white;
        break;
      case ScannerFlashState.error:
        bg = PosColors.dangerSoft;
        border = PosColors.dangerBorder;
        fg = PosColors.danger;
        dotColor = PosColors.danger;
        break;
      case ScannerFlashState.idle:
        bg = _hovered ? PosColors.primarySoftHover : PosColors.surface;
        border = PosColors.primaryBorder;
        fg = PosColors.primary;
        dotColor = PosColors.emeraldLive;
        break;
    }

    return Tooltip(
      message:
          'Barcode scanner aktif otomatis. Klik untuk pengaturan atau simulasi scan.',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                RepaintBoundary(
                  child: SizedBox(
                    width: 14,
                    height: 14,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (widget.flashState == ScannerFlashState.idle)
                          AnimatedBuilder(
                            animation: widget.pulseAnimation,
                            builder: (_, _) {
                              final v = widget.pulseAnimation.value;
                              return Opacity(
                                opacity: (1.0 - v) * 0.45,
                                child: Transform.scale(
                                  scale: 0.5 + (v * 0.5),
                                  child: Container(
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: dotColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (!widget.compact) ...[
                  const SizedBox(width: 5),
                  Text(
                    'Scanner Siap',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopbarActionButton extends StatefulWidget {
  final IconData icon;
  final String? label;
  final String tooltip;
  final int badgeCount;
  final bool isSecondaryPrimary;
  final VoidCallback onTap;

  const _TopbarActionButton({
    required this.icon,
    this.label,
    required this.tooltip,
    this.badgeCount = 0,
    this.isSecondaryPrimary = false,
    required this.onTap,
  });

  @override
  State<_TopbarActionButton> createState() => _TopbarActionButtonState();
}

class _TopbarActionButtonState extends State<_TopbarActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.isSecondaryPrimary
        ? (_hovered ? PosColors.primaryHover : PosColors.primary)
        : (_hovered ? PosColors.surfaceSubtle : PosColors.surface);
    final border = widget.isSecondaryPrimary
        ? PosColors.primary
        : (_hovered ? PosColors.borderStrong : PosColors.border);
    final fg = widget.isSecondaryPrimary ? Colors.white : PosColors.text;

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: 34,
            padding: EdgeInsets.symmetric(
              horizontal: widget.label != null ? 11 : 9,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 16, color: fg),
                if (widget.label != null) ...[
                  const SizedBox(width: 5),
                  Text(
                    widget.label!,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ],
                if (widget.badgeCount > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    height: 19,
                    constraints: const BoxConstraints(minWidth: 19),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: PosColors.amber,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${widget.badgeCount}',
                      style: PosTheme.numStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
