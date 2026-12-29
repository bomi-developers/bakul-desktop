import 'package:material_ui/material_ui.dart';
import '../data/default_products.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';
import 'modals/modal_shell.dart';
import 'product_avatar.dart';
import 'smooth_scroll_view.dart';

class StockPage extends StatefulWidget {
  final PosController controller;
  final void Function(Product product, StockMutationType initialType)
      onOpenAdjustStock;
  final VoidCallback? onOpenOpname;
  final ValueChanged<Product> onRequestFromWarehouse;
  final VoidCallback onOpenCriticalRequest;

  const StockPage({
    super.key,
    required this.controller,
    required this.onOpenAdjustStock,
    this.onOpenOpname,
    required this.onRequestFromWarehouse,
    required this.onOpenCriticalRequest,
  });

  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  int _tabIndex = 0; // 0 = Stok Kios, 1 = Riwayat Mutasi (Admin)
  String _searchQuery = '';
  String _statusFilter = 'all'; // 'all' | 'safe' | 'low' | 'empty'

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Product> _filteredProducts(List<Product> all) {
    final q = _searchQuery.trim().toLowerCase();
    final list = all.where((p) {
      if (_statusFilter == 'safe' && p.stockStatus != StockStatus.safe) {
        return false;
      }
      if (_statusFilter == 'low' && p.stockStatus != StockStatus.low) {
        return false;
      }
      if (_statusFilter == 'empty' && p.stockStatus != StockStatus.empty) {
        return false;
      }
      if (q.isNotEmpty) {
        return p.name.toLowerCase().contains(q) ||
            p.sku.toLowerCase().contains(q) ||
            p.barcode.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    list.sort((a, b) {
      int rank(StockStatus s) =>
          s == StockStatus.empty ? 0 : (s == StockStatus.low ? 1 : 2);
      final cmp = rank(a.stockStatus).compareTo(rank(b.stockStatus));
      if (cmp != 0) return cmp;
      return a.name.compareTo(b.name);
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final isAdmin = ctrl.isAdmin;
    final all = ctrl.products;
    final safeCount =
        all.where((p) => p.stockStatus == StockStatus.safe).length;
    final lowCount = all.where((p) => p.stockStatus == StockStatus.low).length;
    final emptyCount =
        all.where((p) => p.stockStatus == StockStatus.empty).length;
    final totalInventoryValue = all.fold<int>(
      0,
      (sum, p) => sum + (p.stock * p.price).round(),
    );

    final effectiveTab = isAdmin ? _tabIndex : 0;
    final filtered = _filteredProducts(all);
    final logs = ctrl.stockLogs;

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 4 Stock KPI Cards
          Row(
            children: [
              Expanded(
                child: _StockKpiCard(
                  icon: Icons.verified_outlined,
                  iconBg: PosColors.primarySoft,
                  iconColor: PosColors.primary,
                  label: 'Stok Aman',
                  value: '$safeCount produk',
                  sub: 'Di atas batas minimum',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StockKpiCard(
                  icon: Icons.warning_amber_rounded,
                  iconBg: PosColors.amberSoft,
                  iconColor: PosColors.amber,
                  label: 'Stok Menipis',
                  value: '$lowCount produk',
                  sub: 'Perlu pengisian dari gudang',
                  highlightColor: lowCount > 0 ? PosColors.amber : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StockKpiCard(
                  icon: Icons.error_outline_rounded,
                  iconBg: PosColors.dangerSoft,
                  iconColor: PosColors.danger,
                  label: 'Stok Habis',
                  value: '$emptyCount produk',
                  sub: 'Tidak tersedia di display',
                  highlightColor: emptyCount > 0 ? PosColors.danger : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StockKpiCard(
                  icon: Icons.account_balance_wallet_outlined,
                  iconBg: const Color(0xFFEBF0FF),
                  iconColor: const Color(0xFF1D4ED8),
                  label: 'Nilai Persediaan',
                  value: formatRupiah(totalInventoryValue),
                  sub: ctrl.activeKios?.name ?? 'Estimasi nilai kios',
                  highlightColor: PosColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Main Stock Panel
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
                  // Filter & Role Tab Bar (2-tier layout prevents horizontal overflow)
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: PosColors.border)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final isCompact = constraints.maxWidth < 920;
                            final roleTabSwitcher = isAdmin
                                ? Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: PosColors.surfaceSubtle,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: PosColors.border,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _ViewTabBtn(
                                          label: 'Stok Kios (${all.length})',
                                          active: effectiveTab == 0,
                                          onTap: () =>
                                              setState(() => _tabIndex = 0),
                                        ),
                                        _ViewTabBtn(
                                          label:
                                              'Riwayat Mutasi (${logs.length})',
                                          active: effectiveTab == 1,
                                          onTap: () =>
                                              setState(() => _tabIndex = 1),
                                        ),
                                      ],
                                    ),
                                  )
                                : null;
                            final searchField = SizedBox(
                              height: 38,
                              child: TextField(
                                controller: _searchCtrl,
                                onChanged: (v) =>
                                    setState(() => _searchQuery = v),
                                style: const TextStyle(fontSize: 13),
                                decoration: InputDecoration(
                                  isDense: true,
                                  prefixIcon: const Icon(
                                    Icons.search_rounded,
                                    size: 17,
                                    color: PosColors.textMuted,
                                  ),
                                  hintText: 'Cari produk, SKU, atau barcode...',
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
                                    borderSide: const BorderSide(
                                      color: PosColors.border,
                                    ),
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
                            );
                            final actionButtons = <Widget>[
                              PosSecondaryBtn(
                                label: 'Segarkan',
                                icon: Icons.refresh_rounded,
                                onTap: () => ctrl.simulateRefresh(
                                  label: 'Data stok kios berhasil disinkronkan',
                                ),
                              ),
                              if (widget.onOpenOpname != null)
                                PosPrimaryBtn(
                                  label: 'Stok Opname',
                                  icon: Icons.fact_check_outlined,
                                  onTap: widget.onOpenOpname,
                                ),
                              if (effectiveTab == 0 &&
                                  !isAdmin &&
                                  lowCount + emptyCount > 0)
                                PosPrimaryBtn(
                                  label: 'Minta Kritis',
                                  icon: Icons.local_shipping_outlined,
                                  onTap: widget.onOpenCriticalRequest,
                                ),
                              if (effectiveTab != 0 && logs.isNotEmpty)
                                PosGhostBtn(
                                  label: 'Bersihkan Riwayat',
                                  onTap: ctrl.clearStockLogs,
                                ),
                            ];

                            if (isCompact) {
                              return Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  ?roleTabSwitcher,
                                  if (effectiveTab == 0)
                                    SizedBox(
                                      width: constraints.maxWidth < 540
                                          ? constraints.maxWidth
                                          : 240,
                                      child: searchField,
                                    ),
                                  ...actionButtons,
                                ],
                              );
                            }

                            return Row(
                              children: [
                                if (roleTabSwitcher != null) ...[
                                  roleTabSwitcher,
                                  const SizedBox(width: 12),
                                ],
                                if (effectiveTab == 0)
                                  Expanded(child: searchField)
                                else
                                  const Spacer(),
                                for (final btn in actionButtons) ...[
                                  const SizedBox(width: 8),
                                  btn,
                                ],
                              ],
                            );
                          },
                        ),
                        if (effectiveTab == 0) ...[
                          const SizedBox(height: 10),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _StatusPill(
                                  label: 'Semua (${all.length})',
                                  active: _statusFilter == 'all',
                                  onTap: () =>
                                      setState(() => _statusFilter = 'all'),
                                ),
                                const SizedBox(width: 6),
                                _StatusPill(
                                  label: 'Aman ($safeCount)',
                                  active: _statusFilter == 'safe',
                                  onTap: () =>
                                      setState(() => _statusFilter = 'safe'),
                                ),
                                const SizedBox(width: 6),
                                _StatusPill(
                                  label: 'Menipis ($lowCount)',
                                  active: _statusFilter == 'low',
                                  accentColor: PosColors.amber,
                                  onTap: () =>
                                      setState(() => _statusFilter = 'low'),
                                ),
                                const SizedBox(width: 6),
                                _StatusPill(
                                  label: 'Habis ($emptyCount)',
                                  active: _statusFilter == 'empty',
                                  accentColor: PosColors.danger,
                                  onTap: () =>
                                      setState(() => _statusFilter = 'empty'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  if (effectiveTab == 0) ...[
                    // Table Header
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      color: PosColors.surfaceSubtle,
                      child: Row(
                        children: [
                          const Expanded(flex: 4, child: _ColHeader('PRODUK')),
                          const Expanded(
                            flex: 2,
                            child: _ColHeader('KATEGORI'),
                          ),
                          const Expanded(
                            flex: 3,
                            child: _ColHeader('TINGKAT STOK & MINIMUM'),
                          ),
                          const SizedBox(
                            width: 94,
                            child: _ColHeader('STATUS'),
                          ),
                          SizedBox(
                            width: isAdmin ? 214 : 180,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: _ColHeader(
                                isAdmin ? 'INPUT STOK (ADMIN)' : 'PERMINTAAN',
                              ),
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
                                'Tidak ada data stok yang sesuai filter',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: PosColors.textSecondary,
                                ),
                              ),
                            )
                          : SmoothWheelScroll(
                              builder: (context, scrollCtrl) =>
                                  ListView.builder(
                                controller: scrollCtrl,
                                itemExtent: 64,
                                scrollCacheExtent:
                                    const ScrollCacheExtent.pixels(600),
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final p = filtered[index];
                                  return _StockRow(
                                    product: p,
                                    canInputStock: isAdmin,
                                    onQuickRestock: () =>
                                        widget.onOpenAdjustStock(
                                      p,
                                      StockMutationType.restock,
                                    ),
                                    onAdjust: () => widget.onOpenAdjustStock(
                                      p,
                                      StockMutationType.opname,
                                    ),
                                    onRequestWarehouse: () =>
                                        widget.onRequestFromWarehouse(p),
                                  );
                                },
                              ),
                            ),
                    ),
                  ] else ...[
                    // Admin Mutation Logs
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      color: PosColors.surfaceSubtle,
                      child: const Row(
                        children: [
                          SizedBox(width: 120, child: _ColHeader('WAKTU')),
                          Expanded(flex: 3, child: _ColHeader('PRODUK')),
                          SizedBox(width: 140, child: _ColHeader('JENIS')),
                          SizedBox(width: 110, child: _ColHeader('PERUBAHAN')),
                          SizedBox(width: 100, child: _ColHeader('STOK AKHIR')),
                          Expanded(flex: 3, child: _ColHeader('CATATAN')),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: PosColors.border),
                    Expanded(
                      child: logs.isEmpty
                          ? const Center(
                              child: Text(
                                'Belum ada catatan mutasi stok kios.',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: PosColors.textSecondary,
                                ),
                              ),
                            )
                          : SmoothWheelScroll(
                              builder: (context, scrollCtrl) =>
                                  ListView.builder(
                                controller: scrollCtrl,
                                itemExtent: 48,
                                scrollCacheExtent:
                                    const ScrollCacheExtent.pixels(500),
                                itemCount: logs.length,
                                itemBuilder: (context, index) {
                                  return _MutationLogRow(log: logs[index]);
                                },
                              ),
                            ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StockRow extends StatefulWidget {
  final Product product;
  final bool canInputStock;
  final VoidCallback onQuickRestock;
  final VoidCallback onAdjust;
  final VoidCallback onRequestWarehouse;

  const _StockRow({
    required this.product,
    required this.canInputStock,
    required this.onQuickRestock,
    required this.onAdjust,
    required this.onRequestWarehouse,
  });

  @override
  State<_StockRow> createState() => _StockRowState();
}

class _StockRowState extends State<_StockRow> {
  final ValueNotifier<bool> _hovered = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _hovered.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final catStyle = PosTheme.categoryStyle(p.category);
    final ratio =
        p.minStock <= 0 ? 1.0 : (p.stock / (p.minStock * 2.5)).clamp(0.0, 1.0);

    Color statusBg;
    Color statusFg;
    String statusText;

    switch (p.stockStatus) {
      case StockStatus.empty:
        statusBg = PosColors.dangerSoft;
        statusFg = PosColors.danger;
        statusText = 'Habis';
        break;
      case StockStatus.low:
        statusBg = PosColors.amberSoft;
        statusFg = PosColors.amber;
        statusText = 'Menipis';
        break;
      case StockStatus.safe:
        statusBg = PosColors.primarySoft;
        statusFg = PosColors.primary;
        statusText = 'Aman';
        break;
    }

    final rowBody = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Row(
              children: [
                ProductAvatar(
                  name: p.name,
                  category: p.category,
                  imageUrl: p.image,
                  size: 38,
                  borderRadius: 10,
                  fontSize: 12.5,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: PosColors.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${p.sku} • Gudang: ${formatCleanDecimal(p.warehouseStock)} ${p.unit}',
                        overflow: TextOverflow.ellipsis,
                        style: PosTheme.monoStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: PosColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: catStyle.bg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  categoryLabelById(p.category),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: catStyle.fg,
                  ),
                ),
              ),
            ),
          ),

          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.only(right: 18),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          '${formatCleanDecimal(p.stock)} ${p.unit}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PosTheme.numStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: statusFg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Min ${formatCleanDecimal(p.minStock)} ${p.unit}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: PosColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: PosColors.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: ratio,
                      child: Container(
                        decoration: BoxDecoration(
                          color: statusFg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          SizedBox(
            width: 94,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: statusFg,
                  ),
                ),
              ),
            ),
          ),

          // Role-based Actions: Admin can input stock (+ Restok / Atur); Kasir requests from Warehouse
          SizedBox(
            width: widget.canInputStock ? 214 : 180,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: widget.canInputStock
                  ? [
                      _QuickRowPillBtn(
                        label: '+ Restok',
                        isPrimary: true,
                        onTap: widget.onQuickRestock,
                      ),
                      const SizedBox(width: 6),
                      _QuickRowPillBtn(
                        label: 'Atur',
                        isPrimary: false,
                        onTap: widget.onAdjust,
                      ),
                    ]
                  : [
                      _QuickRowPillBtn(
                        label: 'Minta Gudang',
                        isPrimary: true,
                        onTap: widget.onRequestWarehouse,
                      ),
                    ],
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
        child: rowBody,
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

class _QuickRowPillBtn extends StatelessWidget {
  final String label;
  final bool isPrimary;
  final VoidCallback onTap;

  const _QuickRowPillBtn({
    required this.label,
    required this.isPrimary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: isPrimary ? PosColors.primarySoft : PosColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isPrimary ? PosColors.primaryBorder : PosColors.border,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isPrimary ? FontWeight.w700 : FontWeight.w600,
              color: isPrimary ? PosColors.primary : PosColors.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _MutationLogRow extends StatelessWidget {
  final StockMutationLog log;
  const _MutationLogRow({required this.log});

  @override
  Widget build(BuildContext context) {
    final isPositive = log.delta > 0;
    final isNegative = log.delta < 0;

    Color badgeBg;
    Color badgeFg;
    switch (log.type) {
      case StockMutationType.restock:
        badgeBg = PosColors.primarySoft;
        badgeFg = PosColors.primary;
        break;
      case StockMutationType.shrink:
        badgeBg = PosColors.dangerSoft;
        badgeFg = PosColors.danger;
        break;
      case StockMutationType.opname:
        badgeBg = const Color(0xFFEBF0FF);
        badgeFg = const Color(0xFF1D4ED8);
        break;
      case StockMutationType.sale:
        badgeBg = PosColors.amberSoft;
        badgeFg = PosColors.amber;
        break;
    }

    final deltaPrefix = isPositive ? '+' : '';

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: PosColors.surface,
        border: Border(
          bottom: BorderSide(color: PosColors.border, width: 1),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          children: [
            SizedBox(
              width: 120,
              child: Text(
                formatReceiptDate(log.timestamp),
                style: PosTheme.monoStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: PosColors.textSecondary,
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(
                log.productName,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: PosColors.text,
                ),
              ),
            ),
            SizedBox(
              width: 140,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    log.type.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: badgeFg,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 110,
              child: Text(
                '$deltaPrefix${formatCleanDecimal(log.delta)} ${log.unit}',
                style: PosTheme.numStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: isPositive
                      ? PosColors.primary
                      : (isNegative ? PosColors.danger : PosColors.text),
                ),
              ),
            ),
            SizedBox(
              width: 100,
              child: Text(
                '${formatCleanDecimal(log.afterStock)} ${log.unit}',
                style: PosTheme.numStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(
                log.note,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: PosColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StockKpiCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final String sub;
  final Color? highlightColor;

  const _StockKpiCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.sub,
    this.highlightColor,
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
                    color: highlightColor ?? PosColors.text,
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

class _ViewTabBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ViewTabBtn({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: active ? PosColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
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

class _StatusPill extends StatelessWidget {
  final String label;
  final bool active;
  final Color? accentColor;
  final VoidCallback onTap;

  const _StatusPill({
    required this.label,
    required this.active,
    this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeBg = accentColor ?? PosColors.primary;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: active ? activeBg : PosColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: active ? activeBg : PosColors.border),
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

class _ColHeader extends StatelessWidget {
  final String text;
  const _ColHeader(this.text);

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
