import 'package:material_ui/material_ui.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import '../product_avatar.dart';
import '../smooth_scroll_view.dart';
import 'modal_shell.dart';

class WarehouseRequestModal extends StatefulWidget {
  final PosController controller;
  final Product? preselectedProduct;
  final bool prefillCritical;

  const WarehouseRequestModal({
    super.key,
    required this.controller,
    this.preselectedProduct,
    this.prefillCritical = false,
  });

  @override
  State<WarehouseRequestModal> createState() => _WarehouseRequestModalState();
}

class _WarehouseRequestModalState extends State<WarehouseRequestModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  final Map<String, double> _selectedQty = {};

  late final List<Product> _sortedProducts;
  late List<Product> _filteredProducts;
  RequestPriority _priority = RequestPriority.normal;
  String? _selectedWarehouseId;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final allowedWarehouses = widget.controller.accessibleWarehouseList;
    _selectedWarehouseId = widget.controller.selectedWarehouse?.id ??
        (allowedWarehouses.isNotEmpty ? allowedWarehouses.first.id : null);
    if (widget.preselectedProduct != null) {
      final p = widget.preselectedProduct!;
      _selectedQty[p.id] = _recommendedQty(p);
      if (p.stockStatus == StockStatus.empty) {
        _priority = RequestPriority.urgent;
      }
    } else if (widget.prefillCritical) {
      _fillCriticalItems();
    }

    // Pre-sort ONCE on open so opening, scrolling, and tapping never re-sort
    _sortedProducts = widget.controller.products
        .where((p) => p.isActive)
        .toList()
      ..sort((a, b) {
        final aSel = _selectedQty.containsKey(a.id) ? 0 : 1;
        final bSel = _selectedQty.containsKey(b.id) ? 0 : 1;
        if (aSel != bSel) return aSel.compareTo(bSel);
        int rank(StockStatus s) =>
            s == StockStatus.empty ? 0 : (s == StockStatus.low ? 1 : 2);
        final r = rank(a.stockStatus).compareTo(rank(b.stockStatus));
        if (r != 0) return r;
        return a.name.compareTo(b.name);
      });
    _filteredProducts = _sortedProducts;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    final q = raw.trim().toLowerCase();
    setState(() {
      _filteredProducts = q.isEmpty
          ? _sortedProducts
          : _sortedProducts
              .where(
                (p) =>
                    p.name.toLowerCase().contains(q) ||
                    p.sku.toLowerCase().contains(q),
              )
              .toList();
    });
  }

  double _recommendedQty(Product p) {
    final target = (p.minStock * 2 - p.stock).clamp(
      p.isWeighted ? 2.0 : 5.0,
      p.warehouseStock > 0 ? p.warehouseStock : 50.0,
    );
    return p.isWeighted
        ? (target * 2).round() / 2.0
        : target.ceilToDouble();
  }

  void _fillCriticalItems() {
    _selectedQty.clear();
    for (final p in widget.controller.products) {
      if (p.isActive && p.stockStatus != StockStatus.safe) {
        _selectedQty[p.id] = _recommendedQty(p);
      }
    }
    if (_selectedQty.isNotEmpty) {
      _priority = RequestPriority.urgent;
    }
  }

  void _stepQty(Product p, double delta) {
    setState(() {
      final current = _selectedQty[p.id] ?? 0;
      final next = double.parse((current + delta).toStringAsFixed(2));
      if (next <= 0) {
        _selectedQty.remove(p.id);
      } else {
        _selectedQty[p.id] = next;
      }
    });
  }

  Future<void> _submit() async {
    if (_submitting || _selectedQty.isEmpty) return;
    final items = <WarehouseRequestItem>[];
    for (final entry in _selectedQty.entries) {
      final p = widget.controller.findProduct(entry.key);
      if (p != null && entry.value > 0) {
        items.add(
          WarehouseRequestItem(
            productId: p.id,
            productName: p.name,
            unit: p.unit,
            isWeighted: p.isWeighted,
            qty: entry.value,
          ),
        );
      }
    }
    if (items.isEmpty) return;

    setState(() => _submitting = true);
    await widget.controller.createWarehouseRequest(
      items: items,
      priority: _priority,
      warehouseId: _selectedWarehouseId,
      note: _noteCtrl.text.trim(),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredProducts;

    return PosModalShell(
      maxWidth: 620,
      titleWidget: const PosModalTitle(
        title: 'Buat Permintaan Barang ke Gudang',
        subtitle:
            'Pilih produk toko yang habis atau menipis untuk diminta dari Gudang Pusat',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Priority + Auto-fill row
          Row(
            children: [
              const Text(
                'Prioritas:',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: PosColors.textSecondary,
                ),
              ),
              const SizedBox(width: 8),
              _PriorityChip(
                label: 'Mendesak',
                active: _priority == RequestPriority.urgent,
                isUrgent: true,
                onTap: () =>
                    setState(() => _priority = RequestPriority.urgent),
              ),
              const SizedBox(width: 6),
              _PriorityChip(
                label: 'Normal',
                active: _priority == RequestPriority.normal,
                isUrgent: false,
                onTap: () =>
                    setState(() => _priority = RequestPriority.normal),
              ),
              const Spacer(),
              PosSecondaryBtn(
                label: 'Isi Otomatis Barang Kritis',
                icon: Icons.auto_fix_high_rounded,
                onTap: () => setState(_fillCriticalItems),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (widget.controller.accessibleWarehouseList.isNotEmpty) ...[
            Row(
              children: [
                const Text(
                  'Gudang Tujuan:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: PosColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: PosColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: PosColors.border),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedWarehouseId,
                        isExpanded: true,
                        isDense: true,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: PosColors.text,
                        ),
                        items: widget.controller.accessibleWarehouseList
                            .map(
                              (w) => DropdownMenuItem(
                                value: w.id,
                                child: Text(w.name),
                              ),
                            )
                            .toList(),
                        onChanged: widget.controller.canSwitchWarehouse
                            ? (v) => setState(() => _selectedWarehouseId = v)
                            : null,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],

          // Search box
          SizedBox(
            height: 38,
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onSearchChanged,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 17,
                  color: PosColors.textMuted,
                ),
                hintText: 'Cari produk yang ingin diminta...',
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
          const SizedBox(height: 10),

          // Smooth RepaintBoundary Product Selector List
          Container(
            height: 270,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PosColors.border),
              color: PosColors.surfaceSubtle,
            ),
            clipBehavior: Clip.hardEdge,
            child: SmoothWheelScroll(
              builder: (context, scrollCtrl) => ListView.builder(
                controller: scrollCtrl,
                itemExtent: 58,
                addAutomaticKeepAlives: false,
                addSemanticIndexes: false,
                scrollCacheExtent: const ScrollCacheExtent.pixels(120),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final p = filtered[index];
                  final qty = _selectedQty[p.id] ?? 0;
                  final selected = qty > 0;
                  final step = p.isWeighted ? 1.0 : 5.0;

                  return DecoratedBox(
                    decoration: BoxDecoration(
                      color: selected
                          ? PosColors.primarySoft.withValues(alpha: 0.55)
                          : PosColors.surface,
                      border: const Border(
                        bottom: BorderSide(color: PosColors.border, width: 1),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          ProductAvatar(
                            name: p.name,
                            category: p.category,
                            imageUrl: p.image,
                            size: 34,
                            borderRadius: 9,
                            fontSize: 11.5,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.text,
                                  ),
                                ),
                                Text(
                                  'Toko: ${formatCleanDecimal(p.stock)} ${p.unit}  •  Gudang: ${formatCleanDecimal(p.warehouseStock)} ${p.unit}',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: p.stockStatus == StockStatus.empty
                                        ? PosColors.danger
                                        : (p.stockStatus == StockStatus.low
                                            ? PosColors.amber
                                            : PosColors.textMuted),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (!selected)
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _stepQty(p, _recommendedQty(p)),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: PosColors.surfaceSubtle,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: PosColors.borderStrong,
                                    ),
                                  ),
                                  child: const Text(
                                    '+ Pilih',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: PosColors.text,
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _MiniStepBtn(
                                  label: '−',
                                  onTap: () => _stepQty(p, -step),
                                ),
                                Container(
                                  constraints: const BoxConstraints(
                                    minWidth: 58,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    '${formatCleanDecimal(qty)} ${p.unit}',
                                    style: PosTheme.numStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: PosColors.primary,
                                    ),
                                  ),
                                ),
                                _MiniStepBtn(
                                  label: '+',
                                  onTap: () => _stepQty(p, step),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Note input
          TextField(
            controller: _noteCtrl,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              isDense: true,
              hintText:
                  'Catatan pengiriman untuk gudang (opsional, misal: Kirim sebelum jam 12:00)',
              hintStyle: const TextStyle(
                color: PosColors.textMuted,
                fontSize: 12.5,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 11,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: PosColors.borderStrong,
                  width: 1.4,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: PosColors.primary,
                  width: 1.6,
                ),
              ),
            ),
          ),
        ],
      ),
      footerActions: [
        PosGhostBtn(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(),
        ),
        PosPrimaryBtn(
          label: _submitting
              ? 'Mengirim...'
              : 'Kirim Permintaan (${_selectedQty.length} item)',
          icon: Icons.send_rounded,
          onTap: (!_submitting && _selectedQty.isNotEmpty) ? _submit : null,
        ),
      ],
    );
  }
}

class _PriorityChip extends StatelessWidget {
  final String label;
  final bool active;
  final bool isUrgent;
  final VoidCallback onTap;

  const _PriorityChip({
    required this.label,
    required this.active,
    required this.isUrgent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeBg = isUrgent ? PosColors.dangerSoft : PosColors.primarySoft;
    final activeFg = isUrgent ? PosColors.danger : PosColors.primary;
    final activeBorder =
        isUrgent ? PosColors.dangerBorder : PosColors.primaryBorder;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: active ? activeBg : PosColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? activeBorder : PosColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active ? activeFg : PosColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniStepBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _MiniStepBtn({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: PosColors.surface,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: PosColors.borderStrong),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}
