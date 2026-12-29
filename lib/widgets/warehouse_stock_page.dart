import 'package:material_ui/material_ui.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';
import 'modals/modal_shell.dart';
import 'product_avatar.dart';
import 'smooth_scroll_view.dart';

class WarehouseStockPage extends StatefulWidget {
  final PosController controller;
  final ValueChanged<Product> onRequestToStore;

  const WarehouseStockPage({
    super.key,
    required this.controller,
    required this.onRequestToStore,
  });

  @override
  State<WarehouseStockPage> createState() => _WarehouseStockPageState();
}

class _WarehouseStockPageState extends State<WarehouseStockPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _zoneFilter = 'all'; // 'all' | 'Chiller' | 'Rak Kering' | 'Sembako'

  @override
  void initState() {
    super.initState();
    widget.controller.refreshWarehouseStock();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Product> _filtered(List<Product> all) {
    final q = _query.trim().toLowerCase();
    return all.where((p) {
      if (_zoneFilter != 'all' && p.warehouseZone != _zoneFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        return p.name.toLowerCase().contains(q) ||
            p.sku.toLowerCase().contains(q) ||
            p.warehouseRack.toLowerCase().contains(q) ||
            p.warehouseZone.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.controller.products;
    final list = _filtered(all);
    final safeCount =
        all.where((p) => p.warehouseStatus == StockStatus.safe).length;
    final lowCount =
        all.where((p) => p.warehouseStatus != StockStatus.safe).length;
    final totalWhValue = all.fold<int>(
      0,
      (sum, p) => sum + (p.warehouseStock * p.price).round(),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 4 Warehouse KPI Cards
          Row(
            children: [
              Expanded(
                child: _WhKpiCard(
                  icon: Icons.warehouse_outlined,
                  iconBg: PosColors.primarySoft,
                  iconColor: PosColors.primary,
                  label: 'Total SKU Gudang',
                  value: '${all.length} item',
                  sub: 'Tersebar di 3 zona simpan',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _WhKpiCard(
                  icon: Icons.verified_outlined,
                  iconBg: const Color(0xFFE6F5EC),
                  iconColor: const Color(0xFF166534),
                  label: 'Gudang Aman',
                  value: '$safeCount item',
                  sub: 'Siap suplai ke toko',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _WhKpiCard(
                  icon: Icons.warning_amber_rounded,
                  iconBg: PosColors.amberSoft,
                  iconColor: PosColors.amber,
                  label: 'Perlu PO Supplier',
                  value: '$lowCount item',
                  sub: 'Stok gudang menipis',
                  valueColor: lowCount > 0 ? PosColors.amber : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _WhKpiCard(
                  icon: Icons.account_balance_outlined,
                  iconBg: const Color(0xFFEBF0FF),
                  iconColor: const Color(0xFF1D4ED8),
                  label: 'Nilai Aset Gudang',
                  value: formatRupiah(totalWhValue),
                  sub: 'Estimasi nilai stok pusat',
                  valueColor: PosColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Main Warehouse Table Card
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
                  // Toolbar
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: PosColors.border),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 38,
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (v) => setState(() => _query = v),
                              style: const TextStyle(fontSize: 13),
                              decoration: InputDecoration(
                                isDense: true,
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  size: 17,
                                  color: PosColors.textMuted,
                                ),
                                hintText:
                                    'Cari produk, SKU, zona, atau kode rak (misal CH-01)...',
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
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (widget.controller.accessibleWarehouseList
                                    .isNotEmpty) ...[
                                  Container(
                                    height: 36,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: PosColors.surface,
                                      borderRadius: BorderRadius.circular(9),
                                      border: Border.all(
                                        color: PosColors.borderStrong,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (!widget
                                            .controller.canSwitchWarehouse) ...[
                                          const Icon(
                                            Icons.lock_outline_rounded,
                                            size: 13,
                                            color: PosColors.primary,
                                          ),
                                          const SizedBox(width: 5),
                                        ],
                                        DropdownButtonHideUnderline(
                                          child: DropdownButton<String>(
                                            value: widget.controller
                                                    .selectedWarehouse?.id ??
                                                widget.controller
                                                    .accessibleWarehouseList
                                                    .first
                                                    .id,
                                            isDense: true,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: PosColors.text,
                                            ),
                                            items: widget.controller
                                                .accessibleWarehouseList
                                                .map(
                                                  (w) => DropdownMenuItem(
                                                    value: w.id,
                                                    child: Text(w.name),
                                                  ),
                                                )
                                                .toList(),
                                            onChanged: widget
                                                    .controller
                                                    .canSwitchWarehouse
                                                ? (id) {
                                                    if (id == null) return;
                                                    final wh = widget
                                                        .controller
                                                        .accessibleWarehouseList
                                                        .firstWhere(
                                                          (w) => w.id == id,
                                                        );
                                                    widget.controller
                                                        .selectWarehouse(wh);
                                                  }
                                                : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                _ZonePill(
                                  label: 'Semua Zona',
                                  active: _zoneFilter == 'all',
                                  onTap: () =>
                                      setState(() => _zoneFilter = 'all'),
                                ),
                                const SizedBox(width: 6),
                                _ZonePill(
                                  label: 'Chiller',
                                  active: _zoneFilter == 'Chiller',
                                  onTap: () =>
                                      setState(() => _zoneFilter = 'Chiller'),
                                ),
                                const SizedBox(width: 6),
                                _ZonePill(
                                  label: 'Rak Kering',
                                  active: _zoneFilter == 'Rak Kering',
                                  onTap: () => setState(
                                    () => _zoneFilter = 'Rak Kering',
                                  ),
                                ),
                                const SizedBox(width: 6),
                                _ZonePill(
                                  label: 'Sembako',
                                  active: _zoneFilter == 'Sembako',
                                  onTap: () =>
                                      setState(() => _zoneFilter = 'Sembako'),
                                ),
                                const SizedBox(width: 8),
                                PosSecondaryBtn(
                                  label: 'Segarkan',
                                  icon: Icons.refresh_rounded,
                                  onTap: () => widget.controller
                                      .refreshWarehouseStock(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Table Header
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    color: PosColors.surfaceSubtle,
                    child: const Row(
                      children: [
                        Expanded(flex: 4, child: _WhColHeader('PRODUK & SKU')),
                        Expanded(flex: 2, child: _WhColHeader('ZONA & RAK')),
                        Expanded(flex: 2, child: _WhColHeader('STOK TOKO')),
                        Expanded(flex: 2, child: _WhColHeader('STOK GUDANG')),
                        SizedBox(width: 96, child: _WhColHeader('STATUS')),
                        SizedBox(
                          width: 244,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _WhColHeader('AKSI'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: PosColors.border),

                  // Smooth ListView
                  Expanded(
                    child: list.isEmpty
                        ? const Center(
                            child: Text(
                              'Tidak ada stok gudang yang sesuai pencarian',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: PosColors.textSecondary,
                              ),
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
                                return _WarehouseStockRow(
                                  product: p,
                                  canAdjustWarehouse:
                                      widget.controller.isAdmin,
                                  onRequestToStore: () =>
                                      widget.onRequestToStore(p),
                                  onQuickAddWarehouse: () =>
                                      widget.controller.addWarehouseStock(
                                    p.id,
                                    p.isWeighted ? 10 : 20,
                                  ),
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

class _WarehouseStockRow extends StatefulWidget {
  final Product product;
  final bool canAdjustWarehouse;
  final VoidCallback onRequestToStore;
  final VoidCallback onQuickAddWarehouse;

  const _WarehouseStockRow({
    required this.product,
    required this.canAdjustWarehouse,
    required this.onRequestToStore,
    required this.onQuickAddWarehouse,
  });

  @override
  State<_WarehouseStockRow> createState() => _WarehouseStockRowState();
}

class _WarehouseStockRowState extends State<_WarehouseStockRow> {
  final ValueNotifier<bool> _hovered = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _hovered.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;

    Color zoneBg;
    Color zoneFg;
    switch (p.warehouseZone) {
      case 'Chiller':
        zoneBg = const Color(0xFFE6F6FB);
        zoneFg = const Color(0xFF0369A1);
        break;
      case 'Sembako':
        zoneBg = const Color(0xFFEBF0FF);
        zoneFg = const Color(0xFF1D4ED8);
        break;
      default:
        zoneBg = const Color(0xFFFEF3E2);
        zoneFg = const Color(0xFFB45309);
        break;
    }

    Color whBg;
    Color whFg;
    String whLabel;
    switch (p.warehouseStatus) {
      case StockStatus.empty:
        whBg = PosColors.dangerSoft;
        whFg = PosColors.danger;
        whLabel = 'Habis';
        break;
      case StockStatus.low:
        whBg = PosColors.amberSoft;
        whFg = PosColors.amber;
        whLabel = 'Menipis';
        break;
      case StockStatus.safe:
        whBg = PosColors.primarySoft;
        whFg = PosColors.primary;
        whLabel = 'Tersedia';
        break;
    }

    final storeDanger = p.stockStatus == StockStatus.empty
        ? PosColors.danger
        : (p.stockStatus == StockStatus.low
            ? PosColors.amber
            : PosColors.textSecondary);

    final rowContent = Padding(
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
                        p.sku,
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

          // Zone & Rack
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: zoneBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${p.warehouseZone} • ${p.warehouseRack}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: zoneFg,
                  ),
                ),
              ),
            ),
          ),

          // Store Stock
          Expanded(
            flex: 2,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatCleanDecimal(p.stock)} ${p.unit}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PosTheme.numStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: storeDanger,
                  ),
                ),
                Text(
                  p.stockStatus == StockStatus.empty
                      ? 'Habis di toko'
                      : (p.stockStatus == StockStatus.low
                          ? 'Menipis di toko'
                          : 'Aman di toko'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: storeDanger,
                  ),
                ),
              ],
            ),
          ),

          // Warehouse Stock
          Expanded(
            flex: 2,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatCleanDecimal(p.warehouseStock)} ${p.unit}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PosTheme.numStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: PosColors.text,
                  ),
                ),
                Text(
                  'Min ${formatCleanDecimal(p.warehouseMinStock)} ${p.unit}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: PosColors.textMuted,
                  ),
                ),
              ],
            ),
          ),

          // Status
          SizedBox(
            width: 96,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: whBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  whLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: whFg,
                  ),
                ),
              ),
            ),
          ),

          // Actions
          SizedBox(
            width: 244,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _WhPillBtn(
                  label: 'Minta ke Kios',
                  isPrimary: true,
                  onTap: widget.onRequestToStore,
                ),
                if (widget.canAdjustWarehouse) ...[
                  const SizedBox(width: 6),
                  Tooltip(
                    message:
                        'Simulasi tambah stok gudang (+${p.isWeighted ? '10 kg' : '20 ${p.unit}'})',
                    child: _WhPillBtn(
                      label: '+${p.isWeighted ? '10' : '20'}',
                      isPrimary: false,
                      onTap: widget.onQuickAddWarehouse,
                    ),
                  ),
                ],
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

class _WhPillBtn extends StatelessWidget {
  final String label;
  final bool isPrimary;
  final VoidCallback onTap;

  const _WhPillBtn({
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
          padding: const EdgeInsets.symmetric(horizontal: 10),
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
              fontSize: 11.5,
              fontWeight: isPrimary ? FontWeight.w700 : FontWeight.w600,
              color: isPrimary ? PosColors.primary : PosColors.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _WhKpiCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final String sub;
  final Color? valueColor;

  const _WhKpiCard({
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

class _ZonePill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ZonePill({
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
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: active ? PosColors.primary : PosColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? PosColors.primary : PosColors.border,
          ),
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
    );
  }
}

class _WhColHeader extends StatelessWidget {
  final String text;
  const _WhColHeader(this.text);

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
