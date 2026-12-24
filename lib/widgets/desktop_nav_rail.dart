import 'package:material_ui/material_ui.dart';
import '../models/pos_models.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';

class DesktopNavRail extends StatelessWidget {
  final AppPage currentPage;
  final int lowStockCount;
  final int activeRequestCount;
  final String cashierName;
  final UserRole currentRole;
  final String shortcutsKeyLabel;
  final ValueChanged<AppPage> onSelectPage;
  final VoidCallback onOpenScanner;
  final VoidCallback? onOpenPrinterSettings;
  final VoidCallback onOpenShortcuts;
  final VoidCallback onOpenAccount;

  const DesktopNavRail({
    super.key,
    required this.currentPage,
    required this.lowStockCount,
    required this.activeRequestCount,
    required this.cashierName,
    required this.currentRole,
    required this.shortcutsKeyLabel,
    required this.onSelectPage,
    required this.onOpenScanner,
    this.onOpenPrinterSettings,
    required this.onOpenShortcuts,
    required this.onOpenAccount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 60,
      color: PosColors.chrome,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          // Group 1: Operasional Kasir & Kios
          _IconNavButton(
            key: const ValueKey('nav_pos'),
            icon: Icons.point_of_sale_outlined,
            activeIcon: Icons.point_of_sale_rounded,
            tooltip: 'Kasir Kios (Ctrl+1)',
            active: currentPage == AppPage.pos,
            onTap: () => onSelectPage(AppPage.pos),
          ),
          const SizedBox(height: 5),
          _IconNavButton(
            key: const ValueKey('nav_products'),
            icon: Icons.inventory_2_outlined,
            activeIcon: Icons.inventory_2_rounded,
            tooltip: 'Cek Harga & Produk Kios (Ctrl+2)',
            active: currentPage == AppPage.products,
            onTap: () => onSelectPage(AppPage.products),
          ),
          const SizedBox(height: 5),
          _IconNavButton(
            key: const ValueKey('nav_stock'),
            icon: Icons.storefront_outlined,
            activeIcon: Icons.storefront_rounded,
            tooltip: currentRole.isAdmin
                ? 'Kelola & Input Stok Kios (Ctrl+3)'
                : 'Cek Stok Kios (Ctrl+3)',
            badgeCount: lowStockCount,
            badgeColor: PosColors.amber,
            active: currentPage == AppPage.stock,
            onTap: () => onSelectPage(AppPage.stock),
          ),

          const SizedBox(height: 10),
          Container(
            width: 24,
            height: 1,
            color: PosColors.borderStrong.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 10),

          // Group 2: Permintaan Gudang, Pantau Stok Gudang & Laporan Harian
          _IconNavButton(
            key: const ValueKey('nav_warehouse_requests'),
            icon: Icons.local_shipping_outlined,
            activeIcon: Icons.local_shipping_rounded,
            tooltip: 'Permintaan Barang ke Gudang (Ctrl+4)',
            badgeCount: activeRequestCount,
            badgeColor: PosColors.primary,
            active: currentPage == AppPage.warehouseRequests,
            onTap: () => onSelectPage(AppPage.warehouseRequests),
          ),
          const SizedBox(height: 5),
          _IconNavButton(
            key: const ValueKey('nav_warehouse_stock'),
            icon: Icons.warehouse_outlined,
            activeIcon: Icons.warehouse_rounded,
            tooltip: 'Pantau Stok Gudang Pusat (Ctrl+5)',
            active: currentPage == AppPage.warehouseStock,
            onTap: () => onSelectPage(AppPage.warehouseStock),
          ),
          const SizedBox(height: 5),
          _IconNavButton(
            key: const ValueKey('nav_daily_report'),
            icon: Icons.analytics_outlined,
            activeIcon: Icons.analytics_rounded,
            tooltip: 'Laporan Harian (Ctrl+6)',
            active: currentPage == AppPage.dailyReport,
            onTap: () => onSelectPage(AppPage.dailyReport),
          ),

          const SizedBox(height: 10),
          Container(
            width: 24,
            height: 1,
            color: PosColors.borderStrong.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 10),

          _IconNavButton(
            icon: Icons.qr_code_scanner_rounded,
            activeIcon: Icons.qr_code_scanner_rounded,
            tooltip: 'Pengaturan & Tes Scanner',
            active: false,
            resetHoverOnTap: true,
            onTap: onOpenScanner,
          ),
          if (onOpenPrinterSettings != null) ...[
            const SizedBox(height: 5),
            _IconNavButton(
              key: const ValueKey('nav_printer'),
              icon: Icons.print_outlined,
              activeIcon: Icons.print_rounded,
              tooltip: 'Pengaturan Printer (macOS & Windows)',
              active: false,
              resetHoverOnTap: true,
              onTap: onOpenPrinterSettings!,
            ),
          ],

          const Spacer(),

          // Help / Customize Keyboard Shortcuts Icon right above Profile Avatar
          _IconNavButton(
            key: const ValueKey('nav_shortcuts'),
            icon: Icons.help_outline_rounded,
            activeIcon: Icons.help_rounded,
            tooltip: 'Atur Pintasan Keyboard POS ($shortcutsKeyLabel)',
            active: false,
            preferTooltipBelow: false,
            resetHoverOnTap: true,
            onTap: onOpenShortcuts,
          ),

          const SizedBox(height: 8),

          // Bottom Profile Avatar -> Opens Menu Akun Saya
          _ProfileAvatarButton(
            cashierName: cashierName,
            role: currentRole,
            onTap: onOpenAccount,
          ),
        ],
      ),
    );
  }
}

class _IconNavButton extends StatefulWidget {
  final IconData icon;
  final IconData activeIcon;
  final String tooltip;
  final int badgeCount;
  final Color badgeColor;
  final bool active;
  final bool preferTooltipBelow;
  final bool resetHoverOnTap;
  final VoidCallback onTap;

  const _IconNavButton({
    super.key,
    required this.icon,
    required this.activeIcon,
    required this.tooltip,
    this.badgeCount = 0,
    this.badgeColor = PosColors.primary,
    required this.active,
    this.preferTooltipBelow = true,
    this.resetHoverOnTap = false,
    required this.onTap,
  });

  @override
  State<_IconNavButton> createState() => _IconNavButtonState();
}

class _IconNavButtonState extends State<_IconNavButton> {
  final ValueNotifier<bool> _hovered = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _hovered.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.resetHoverOnTap) {
      _hovered.value = false;
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.active;

    return SizedBox(
      width: 60,
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 3,
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 3.5,
                height: active ? 20 : 0,
                decoration: BoxDecoration(
                  color: PosColors.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),

          Tooltip(
            message: widget.tooltip,
            preferBelow: widget.preferTooltipBelow,
            verticalOffset: 24,
            waitDuration: const Duration(milliseconds: 350),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              hitTestBehavior: HitTestBehavior.opaque,
              onEnter: (_) => _hovered.value = true,
              onExit: (_) => _hovered.value = false,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _handleTap,
                child: ValueListenableBuilder<bool>(
                  valueListenable: _hovered,
                  builder: (_, isHovered, _) {
                    final bgColor = active
                        ? PosColors.surface
                        : (isHovered
                            ? PosColors.chromeHover
                            : Colors.transparent);
                    final borderColor = active
                        ? PosColors.primaryBorder.withValues(alpha: 0.9)
                        : Colors.transparent;
                    final iconColor = active
                        ? PosColors.primary
                        : (isHovered ? PosColors.text : PosColors.textSecondary);

                    return Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor, width: 1),
                        boxShadow: active ? PosTheme.shadowSm : null,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        active ? widget.activeIcon : widget.icon,
                        size: 21,
                        color: iconColor,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),

          if (widget.badgeCount > 0)
            Positioned(
              top: 2,
              right: 7,
              child: IgnorePointer(
                child: Container(
                  height: 18,
                  constraints: const BoxConstraints(minWidth: 18),
                  padding: const EdgeInsets.symmetric(horizontal: 4.5),
                  decoration: BoxDecoration(
                    color: widget.badgeColor,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: PosColors.chrome,
                      width: 2,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    widget.badgeCount > 99 ? '99+' : '${widget.badgeCount}',
                    style: PosTheme.numStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProfileAvatarButton extends StatefulWidget {
  final String cashierName;
  final UserRole role;
  final VoidCallback onTap;

  const _ProfileAvatarButton({
    required this.cashierName,
    required this.role,
    required this.onTap,
  });

  @override
  State<_ProfileAvatarButton> createState() => _ProfileAvatarButtonState();
}

class _ProfileAvatarButtonState extends State<_ProfileAvatarButton> {
  final ValueNotifier<bool> _hovered = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _hovered.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message:
          '${widget.cashierName} (${widget.role.label})\nKlik untuk buka Menu Akun Saya',
      preferBelow: false,
      verticalOffset: 24,
      waitDuration: const Duration(milliseconds: 350),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        hitTestBehavior: HitTestBehavior.opaque,
        onEnter: (_) => _hovered.value = true,
        onExit: (_) => _hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            _hovered.value = false;
            widget.onTap();
          },
          child: ValueListenableBuilder<bool>(
            valueListenable: _hovered,
            builder: (_, isHovered, _) {
              return Container(
                key: const ValueKey('nav_account_avatar'),
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isHovered ? PosColors.primaryHover : PosColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.role == UserRole.admin
                        ? const Color(0xFF3B82F6)
                        : PosColors.emeraldLive,
                    width: 2,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  getInitials(widget.cashierName),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
