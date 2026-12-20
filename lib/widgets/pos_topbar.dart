import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';

class PosTopBar extends StatefulWidget {
  final PosController controller;
  final VoidCallback onOpenScanner;
  final VoidCallback onOpenHeldOrders;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenAddProduct;

  const PosTopBar({
    super.key,
    required this.controller,
    required this.onOpenScanner,
    required this.onOpenHeldOrders,
    required this.onOpenHistory,
    required this.onOpenAddProduct,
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
    final shift = ctrl.activeShift;
    final heldCount = ctrl.heldOrders.length;

    return Container(
      height: 54,
      color: PosColors.chrome,
      padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final page = ctrl.currentPage;
          final isPos = page == AppPage.pos;
          final showClock = w >= 1060;
          final compact = w < 960;

          final pageTitle = switch (page) {
            AppPage.pos => '',
            AppPage.products => 'Data Produk',
            AppPage.stock => 'Data Stok Toko',
            AppPage.warehouseRequests => 'Permintaan Barang Gudang',
            AppPage.warehouseStock => 'Stok Gudang Pusat',
            AppPage.dailyReport => 'Laporan Transaksi Harian',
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
              const SizedBox(width: 14),
              Container(
                width: 1,
                height: 22,
                color: PosColors.borderStrong,
              ),
              const SizedBox(width: 14),

              // Contextual Page Title (only on non-POS management pages)
              if (pageTitle.isNotEmpty) ...[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 230),
                  child: Text(
                    pageTitle,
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

              // Compact Cashier & Shift Pill
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Tooltip(
                    message: 'Klik untuk simulasi ganti Shift 1 / Shift 2',
                    child: InkWell(
                      onTap: ctrl.toggleShift,
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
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
                            const SizedBox(width: 7),
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: shift.isShift1
                                      ? const Color(0xFFE6F5EC)
                                      : PosColors.amberSoft,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  shift.shortLabel,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: shift.isShift1
                                        ? const Color(0xFF166534)
                                        : PosColors.amber,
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

              const SizedBox(width: 10),

              // Right Action Pills
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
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
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: PosColors.greenDot,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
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
                      tooltip: 'Riwayat & ringkasan penjualan hari ini',
                      onTap: widget.onOpenHistory,
                    ),
                    const SizedBox(width: 7),
                    _TopbarActionButton(
                      icon: Icons.add_rounded,
                      label: compact ? null : 'Produk Baru',
                      tooltip: 'Tambah produk baru',
                      isSecondaryPrimary: true,
                      onTap: widget.onOpenAddProduct,
                    ),
                  ] else ...[
                    _TopbarActionButton(
                      icon: Icons.history_rounded,
                      label: compact ? null : 'Riwayat',
                      tooltip: 'Riwayat & ringkasan penjualan hari ini',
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
                  const SizedBox(width: 5),
                  Container(
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4.5),
                    decoration: BoxDecoration(
                      color: PosColors.amber,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${widget.badgeCount}',
                      style: PosTheme.numStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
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
