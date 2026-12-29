import 'package:material_ui/material_ui.dart';
import '../data/default_products.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';
import 'modals/modal_shell.dart';
import 'product_avatar.dart';
import 'smooth_scroll_view.dart';

class ProductsPage extends StatefulWidget {
  final PosController controller;
  final VoidCallback onAddProduct;
  final ValueChanged<Product> onEditProduct;
  final ValueChanged<Product> onAdjustStock;

  const ProductsPage({
    super.key,
    required this.controller,
    required this.onAddProduct,
    required this.onEditProduct,
    required this.onAdjustStock,
  });

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _categoryFilter = 'all';
  String _saleTypeFilter = 'all'; // 'all' | 'unit' | 'weight'

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Product> _filtered(List<Product> all) {
    final q = _searchQuery.trim().toLowerCase();
    return all.where((p) {
      if (_categoryFilter != 'all' && p.category != _categoryFilter) {
        return false;
      }
      if (_saleTypeFilter == 'unit' && p.isWeighted) return false;
      if (_saleTypeFilter == 'weight' && !p.isWeighted) return false;
      if (q.isNotEmpty) {
        return p.name.toLowerCase().contains(q) ||
            p.sku.toLowerCase().contains(q) ||
            p.barcode.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  Future<void> _confirmDelete(Product product) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Hapus Produk?',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        content: Text(
          'Produk "${product.name}" akan dihapus dari daftar master produk (in-memory UI).',
          style: const TextStyle(fontSize: 13.5, color: PosColors.textSecondary),
        ),
        actions: [
          PosGhostBtn(
            label: 'Batal',
            onTap: () => Navigator.of(ctx).pop(false),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: PosColors.danger,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Hapus',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (ok == true) {
      widget.controller.deleteProduct(product.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final isAdmin = ctrl.isAdmin;
    final all = ctrl.products;
    final list = _filtered(all);
    final activeCount = all.where((p) => p.isActive).length;
    final weightedCount = all.where((p) => p.isWeighted).length;
    final unitCount = all.length - weightedCount;

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // KPI Summary Row
          Row(
            children: [
              Expanded(
                child: _ProductKpiCard(
                  icon: Icons.inventory_2_rounded,
                  iconBg: PosColors.primarySoft,
                  iconColor: PosColors.primary,
                  label: 'Total Produk',
                  value: '${all.length}',
                  sub: ctrl.activeKios?.name ?? 'Katalog kios aktif',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ProductKpiCard(
                  icon: Icons.check_circle_outline_rounded,
                  iconBg: const Color(0xFFE6F5EC),
                  iconColor: const Color(0xFF166534),
                  label: 'Tersedia di Kasir',
                  value: '$activeCount',
                  sub: isAdmin
                      ? '${all.length - activeCount} nonaktif'
                      : 'Harga & stok read-only',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ProductKpiCard(
                  icon: Icons.scale_rounded,
                  iconBg: PosColors.amberSoft,
                  iconColor: PosColors.amber,
                  label: 'Produk Timbangan',
                  value: '$weightedCount',
                  sub: 'Dijual per kg / ons',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ProductKpiCard(
                  icon: Icons.shopping_bag_outlined,
                  iconBg: const Color(0xFFEBF0FF),
                  iconColor: const Color(0xFF1D4ED8),
                  label: 'Produk Satuan',
                  value: '$unitCount',
                  sub: 'Pcs / ikat / botol',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Main Table Card Container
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
                  // Toolbar Filter Bar (+ Tambah Produk for Admin only)
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: PosColors.border)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: SizedBox(
                                height: 40,
                                child: TextField(
                                  controller: _searchCtrl,
                                  onChanged: (v) =>
                                      setState(() => _searchQuery = v),
                                  style: const TextStyle(fontSize: 13.5),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    prefixIcon: const Icon(
                                      Icons.search_rounded,
                                      size: 18,
                                      color: PosColors.textMuted,
                                    ),
                                    suffixIcon: _searchQuery.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 16,
                                            ),
                                            onPressed: () {
                                              _searchCtrl.clear();
                                              setState(() => _searchQuery = '');
                                            },
                                          )
                                        : null,
                                    hintText: isAdmin
                                        ? 'Cari nama produk, kode SKU, atau barcode...'
                                        : 'Cari nama produk, kode SKU, atau barcode untuk cek harga...',
                                    hintStyle: const TextStyle(
                                      color: PosColors.textMuted,
                                      fontSize: 13,
                                    ),
                                    filled: true,
                                    fillColor: PosColors.surfaceSubtle,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: const BorderSide(
                                        color: PosColors.border,
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: const BorderSide(
                                        color: PosColors.primary,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),

                            Container(
                              height: 40,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: PosColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: PosColors.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _MiniSegmentBtn(
                                    label: 'Semua',
                                    active: _saleTypeFilter == 'all',
                                    onTap: () =>
                                        setState(() => _saleTypeFilter = 'all'),
                                  ),
                                  _MiniSegmentBtn(
                                    label: 'Satuan',
                                    active: _saleTypeFilter == 'unit',
                                    onTap: () => setState(
                                      () => _saleTypeFilter = 'unit',
                                    ),
                                  ),
                                  _MiniSegmentBtn(
                                    label: 'Timbangan',
                                    active: _saleTypeFilter == 'weight',
                                    onTap: () => setState(
                                      () => _saleTypeFilter = 'weight',
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(width: 10),
                            PosSecondaryBtn(
                              label: 'Segarkan',
                              icon: Icons.refresh_rounded,
                              onTap: () => ctrl.simulateRefresh(
                                label: 'Daftar harga & produk kios diperbarui',
                              ),
                            ),

                            if (isAdmin) ...[
                              const SizedBox(width: 8),
                              PosPrimaryBtn(
                                label: 'Tambah Produk',
                                icon: Icons.add_rounded,
                                onTap: widget.onAddProduct,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),

                        Row(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: kCategories.map((cat) {
                                    final active = _categoryFilter == cat.id;
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: MouseRegion(
                                        cursor: SystemMouseCursors.click,
                                        child: GestureDetector(
                                          onTap: () => setState(
                                            () => _categoryFilter = cat.id,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: active
                                                  ? PosColors.primary
                                                  : PosColors.surfaceSubtle,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: active
                                                    ? PosColors.primary
                                                    : PosColors.border,
                                              ),
                                            ),
                                            child: Text(
                                              cat.label,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: active
                                                    ? Colors.white
                                                    : PosColors.textSecondary,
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
                            const SizedBox(width: 12),
                            Text(
                              'Menampilkan ${list.length} dari ${all.length} produk',
                              style: PosTheme.numStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: PosColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Table Header (AKSI column visible for Admin)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    color: PosColors.surfaceSubtle,
                    child: Row(
                      children: [
                        const Expanded(
                          flex: 4,
                          child: _ColHeader('PRODUK & BARCODE'),
                        ),
                        const Expanded(flex: 2, child: _ColHeader('KATEGORI')),
                        const Expanded(
                          flex: 2,
                          child: _ColHeader('HARGA JUAL'),
                        ),
                        const Expanded(flex: 2, child: _ColHeader('STOK KIOS')),
                        const SizedBox(width: 112, child: _ColHeader('STATUS')),
                        if (isAdmin)
                          const SizedBox(
                            width: 122,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: _ColHeader('AKSI'),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: PosColors.border),

                  // Table Rows
                  Expanded(
                    child: list.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.search_off_rounded,
                                  size: 36,
                                  color: PosColors.textMuted,
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Tidak ada produk yang cocok',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                PosSecondaryBtn(
                                  label: 'Reset Filter',
                                  onTap: () {
                                    _searchCtrl.clear();
                                    setState(() {
                                      _searchQuery = '';
                                      _categoryFilter = 'all';
                                      _saleTypeFilter = 'all';
                                    });
                                  },
                                ),
                              ],
                            ),
                          )
                        : SmoothWheelScroll(
                            builder: (context, scrollCtrl) => ListView.builder(
                              controller: scrollCtrl,
                              itemExtent: 64,
                              scrollCacheExtent:
                                  const ScrollCacheExtent.pixels(600),
                              itemCount: list.length,
                              itemBuilder: (context, index) {
                                final p = list[index];
                                return _ProductRow(
                                  product: p,
                                  canManage: isAdmin,
                                  onToggleActive: () =>
                                      ctrl.toggleProductActive(p.id),
                                  onEdit: () => widget.onEditProduct(p),
                                  onAdjustStock: () => widget.onAdjustStock(p),
                                  onDelete: () => _confirmDelete(p),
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

class _ProductRow extends StatefulWidget {
  final Product product;
  final bool canManage;
  final VoidCallback onToggleActive;
  final VoidCallback onEdit;
  final VoidCallback onAdjustStock;
  final VoidCallback onDelete;

  const _ProductRow({
    required this.product,
    required this.canManage,
    required this.onToggleActive,
    required this.onEdit,
    required this.onAdjustStock,
    required this.onDelete,
  });

  @override
  State<_ProductRow> createState() => _ProductRowState();
}

class _ProductRowState extends State<_ProductRow> {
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

    Color stockBg;
    Color stockFg;
    switch (p.stockStatus) {
      case StockStatus.empty:
        stockBg = PosColors.dangerSoft;
        stockFg = PosColors.danger;
        break;
      case StockStatus.low:
        stockBg = PosColors.amberSoft;
        stockFg = PosColors.amber;
        break;
      case StockStatus.safe:
        stockBg = PosColors.primarySoft;
        stockFg = PosColors.primary;
        break;
    }

    final stockBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: stockBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '${formatCleanDecimal(p.stock)} ${p.unit}',
        style: PosTheme.numStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: stockFg,
        ),
      ),
    );

    final statusPill = Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: p.isActive ? PosColors.primarySoft : PosColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: p.isActive ? PosColors.primaryBorder : PosColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6.5,
            height: 6.5,
            decoration: BoxDecoration(
              color: p.isActive ? PosColors.primary : PosColors.textMuted,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            p.isActive ? 'Aktif' : 'Nonaktif',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: p.isActive ? PosColors.primary : PosColors.textMuted,
            ),
          ),
        ],
      ),
    );

    final rowContent = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Opacity(
        opacity: p.isActive ? 1.0 : 0.6,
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
                          '${p.sku} • ${p.barcode}',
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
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
              flex: 2,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatRupiah(p.price),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosTheme.numStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: PosColors.primary,
                    ),
                  ),
                  Text(
                    p.isWeighted ? 'Timbangan / ${p.unit}' : 'Per ${p.unit}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: PosColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: widget.canManage
                    ? MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: widget.onAdjustStock,
                          child: stockBadge,
                        ),
                      )
                    : stockBadge,
              ),
            ),

            SizedBox(
              width: 112,
              child: Align(
                alignment: Alignment.centerLeft,
                child: widget.canManage
                    ? Tooltip(
                        message: 'Klik untuk aktifkan / nonaktifkan di Kasir',
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: widget.onToggleActive,
                            child: statusPill,
                          ),
                        ),
                      )
                    : statusPill,
              ),
            ),

            if (widget.canManage)
              SizedBox(
                width: 122,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    _RowActionIcon(
                      icon: Icons.add_box_outlined,
                      tooltip: 'Atur / Restok Kios',
                      onTap: widget.onAdjustStock,
                    ),
                    const SizedBox(width: 6),
                    _RowActionIcon(
                      icon: Icons.edit_outlined,
                      tooltip: 'Edit produk',
                      onTap: widget.onEdit,
                    ),
                    const SizedBox(width: 6),
                    _RowActionIcon(
                      icon: Icons.delete_outline_rounded,
                      tooltip: 'Hapus produk',
                      isDanger: true,
                      onTap: widget.onDelete,
                    ),
                  ],
                ),
              ),
          ],
        ),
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
                  : (p.isActive
                      ? PosColors.surface
                      : PosColors.surfaceSubtle.withValues(alpha: 0.7)),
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

class _RowActionIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool isDanger;
  final VoidCallback onTap;

  const _RowActionIcon({
    required this.icon,
    required this.tooltip,
    this.isDanger = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: isDanger ? PosColors.dangerSoft : PosColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isDanger ? PosColors.dangerBorder : PosColors.border,
              ),
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              size: 15,
              color: isDanger ? PosColors.danger : PosColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductKpiCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final String sub;

  const _ProductKpiCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.sub,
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
                  style: PosTheme.numStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: PosColors.text,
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

class _MiniSegmentBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _MiniSegmentBtn({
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
