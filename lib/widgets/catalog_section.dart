import 'package:material_ui/material_ui.dart';
import '../data/default_products.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import 'product_card.dart';
import 'search_hero_bar.dart';
import 'smooth_scroll_view.dart';

class CatalogSection extends StatefulWidget {
  final PosController controller;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final ValueChanged<String> onSearchSubmitted;
  final ValueChanged<Product> onProductTap;
  final ValueChanged<Product> onOpenWeightModal;
  final ValueChanged<Product>? onEditProduct;
  final ValueChanged<int>? onGridColumnsChanged;

  const CatalogSection({
    super.key,
    required this.controller,
    required this.searchController,
    required this.searchFocusNode,
    required this.onSearchSubmitted,
    required this.onProductTap,
    required this.onOpenWeightModal,
    this.onEditProduct,
    this.onGridColumnsChanged,
  });

  @override
  State<CatalogSection> createState() => _CatalogSectionState();
}

class _CatalogSectionState extends State<CatalogSection> {
  static const double _topPad = 8.0;
  static const double _cardExtent = 184.0;
  static const double _rowGap = 12.0;
  static const double _rowStride = _cardExtent + _rowGap;

  final SmoothDesktopScrollController _gridScrollCtrl =
      SmoothDesktopScrollController();
  int _lastCols = 5;
  int _lastSelectedIndex = -1;
  int _catStartIndex = 0;

  @override
  void initState() {
    super.initState();
    _lastSelectedIndex = widget.controller.selectedProductIndex;
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant CatalogSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _gridScrollCtrl.dispose();
    super.dispose();
  }

  double _measureCategoryPillWidth(String label, int count, TextDirection dir) {
    final labelPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      textDirection: dir,
      maxLines: 1,
    )..layout();
    final countPainter = TextPainter(
      text: TextSpan(
        text: '$count',
        style: PosTheme.numStyle(fontSize: 11, fontWeight: FontWeight.w700),
      ),
      textDirection: dir,
      maxLines: 1,
    )..layout();
    // 13*2 pill padding + 6 gap + 6*2 badge padding + 2 border + 4 safety buffer
    return labelPainter.width + countPainter.width + 50.0;
  }

  void _onControllerChanged() {
    final nextIdx = widget.controller.selectedProductIndex;
    if (nextIdx != _lastSelectedIndex) {
      _lastSelectedIndex = nextIdx;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _ensureSelectedVisible(nextIdx);
      });
    }
  }

  void _ensureSelectedVisible(int index) {
    if (!mounted || !_gridScrollCtrl.hasClients) return;
    final count = widget.controller.filteredProducts.length;
    if (count == 0) return;

    final safeIdx = index.clamp(0, count - 1);
    final row = safeIdx ~/ _lastCols;
    final itemTop = _topPad + row * _rowStride;
    final itemBottom = itemTop + _cardExtent;

    final pos = _gridScrollCtrl.position;
    final viewportTop = pos.pixels;
    final viewportBottom = pos.pixels + pos.viewportDimension;
    const margin = 16.0;

    double? target;
    if (itemBottom + margin > viewportBottom) {
      target = (itemBottom + margin - pos.viewportDimension)
          .clamp(pos.minScrollExtent, pos.maxScrollExtent);
    } else if (itemTop - margin < viewportTop) {
      target = (itemTop - margin)
          .clamp(pos.minScrollExtent, pos.maxScrollExtent);
    }

    if (target != null && (target - pos.pixels).abs() > 1.0) {
      _gridScrollCtrl.animateTo(
        target,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final products = controller.filteredProducts;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Prominent Highlighted Search & Barcode Scan Bar
          SearchHeroBar(
            controller: widget.searchController,
            focusNode: widget.searchFocusNode,
            onChanged: controller.setSearchQuery,
            onSubmitted: widget.onSearchSubmitted,
            onClear: () {
              widget.searchController.clear();
              controller.setSearchQuery('');
              widget.searchFocusNode.requestFocus();
            },
          ),
          const SizedBox(height: 14),

          // Category Tabs (click-stepped with < and > buttons when overflowing, no drag-scroll) + Meta Toolbar
          LayoutBuilder(
            builder: (context, toolbarConstraints) {
              final stackToolbar = toolbarConstraints.maxWidth < 660;
              final categoryStrip = LayoutBuilder(
                builder: (context, constraints) {
                  final dir = Directionality.of(context);
                  const gap = 8.0;
                  const arrowSpace = 30.0 + 6.0; // button width + gap
                  final widths = [
                    for (final cat in kCategories)
                      _measureCategoryPillWidth(
                        cat.label,
                        controller.countForCategory(cat.id),
                        dir,
                      ),
                  ];
                  final totalWidth = widths.fold<double>(
                        0,
                        (sum, w) => sum + w,
                      ) +
                      gap * (kCategories.length - 1);
                  final needsArrows = totalWidth > constraints.maxWidth;

                  if (!needsArrows) {
                    return Row(
                      children: [
                        for (var i = 0; i < kCategories.length; i++) ...[
                          if (i > 0) const SizedBox(width: gap),
                          _CategoryPill(
                            label: kCategories[i].label,
                            count: controller.countForCategory(
                              kCategories[i].id,
                            ),
                            active:
                                controller.activeCategory == kCategories[i].id,
                            onTap: () =>
                                controller.setCategory(kCategories[i].id),
                          ),
                        ],
                      ],
                    );
                  }

                  final innerWidth =
                      (constraints.maxWidth - (arrowSpace * 2)).clamp(
                    80.0,
                    double.infinity,
                  );

                  // Compute max valid start index so the trailing page stays filled
                  int maxStart = kCategories.length - 1;
                  double tailUsed = 0;
                  for (var i = kCategories.length - 1; i >= 0; i--) {
                    final needed = widths[i] + (tailUsed > 0 ? gap : 0);
                    if (tailUsed + needed <= innerWidth) {
                      tailUsed += needed;
                      maxStart = i;
                    } else {
                      break;
                    }
                  }

                  final start = _catStartIndex.clamp(0, maxStart);
                  final visibleIndices = <int>[];
                  double used = 0;
                  for (var i = start; i < kCategories.length; i++) {
                    final needed = widths[i] + (visibleIndices.isEmpty ? 0 : gap);
                    if (visibleIndices.isEmpty || used + needed <= innerWidth) {
                      visibleIndices.add(i);
                      used += needed;
                    } else {
                      break;
                    }
                  }

                  final canPrev = start > 0;
                  final canNext = visibleIndices.isNotEmpty &&
                      visibleIndices.last < kCategories.length - 1;

                  return Row(
                    children: [
                      _CategoryScrollArrow(
                        key: const ValueKey('btn_cat_scroll_left'),
                        icon: Icons.chevron_left_rounded,
                        tooltip: 'Kategori sebelumnya',
                        enabled: canPrev,
                        onTap: () => setState(
                          () => _catStartIndex = (start - 1).clamp(0, maxStart),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ClipRect(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const NeverScrollableScrollPhysics(),
                            child: Row(
                              children: [
                                for (var j = 0;
                                    j < visibleIndices.length;
                                    j++) ...[
                                  if (j > 0) const SizedBox(width: gap),
                                  _CategoryPill(
                                    label: kCategories[visibleIndices[j]].label,
                                    count: controller.countForCategory(
                                      kCategories[visibleIndices[j]].id,
                                    ),
                                    active: controller.activeCategory ==
                                        kCategories[visibleIndices[j]].id,
                                    onTap: () => controller.setCategory(
                                      kCategories[visibleIndices[j]].id,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _CategoryScrollArrow(
                        key: const ValueKey('btn_cat_scroll_right'),
                        icon: Icons.chevron_right_rounded,
                        tooltip: 'Kategori berikutnya',
                        enabled: canNext,
                        onTap: () => setState(
                          () => _catStartIndex = (start + 1).clamp(0, maxStart),
                        ),
                      ),
                    ],
                  );
                },
              );

              final metaControls = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${products.length} produk',
                    style: PosTheme.numStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: PosColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  _WeightedToggle(
                    value: controller.weightedOnly,
                    onChanged: controller.setWeightedOnly,
                  ),
                  const SizedBox(width: 8),
                  _CatalogRefreshButton(
                    isLoading: controller.isSyncing,
                    onTap: () => controller.refreshKasirDataNow(),
                  ),
                ],
              );

              if (stackToolbar) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    categoryStrip,
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: metaControls,
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: categoryStrip),
                  const SizedBox(width: 12),
                  metaControls,
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          // Product Grid or Empty State
          Expanded(
            child: products.isEmpty
                ? _EmptyCatalogView(
                    onReset: () {
                      widget.searchController.clear();
                      controller.resetFilters();
                    },
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final cols = (width / 192).floor().clamp(2, 6);
                      _lastCols = cols;
                      widget.onGridColumnsChanged?.call(cols);
                      final selectedIdx = controller.selectedProductIndex
                          .clamp(0, products.length - 1);
                      return SmoothWheelScroll(
                        controller: _gridScrollCtrl,
                        builder: (context, scrollCtrl) => GridView.builder(
                          controller: scrollCtrl,
                          scrollCacheExtent: const ScrollCacheExtent.pixels(500),
                          padding: const EdgeInsets.only(
                            top: _topPad,
                            right: 8,
                            bottom: 12,
                          ),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: cols,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: _rowGap,
                            mainAxisExtent: _cardExtent,
                          ),
                          itemCount: products.length,
                          itemBuilder: (context, index) {
                            final product = products[index];
                            final cartItem =
                                controller.findCartItem(product.id);
                            return ProductCard(
                              product: product,
                              cartItem: cartItem,
                              isKeyboardSelected: index == selectedIdx,
                              onTap: () {
                                controller.setSelectedProductIndex(index);
                                widget.onProductTap(product);
                              },
                              onOpenWeight: product.isWeighted
                                  ? () => widget.onOpenWeightModal(product)
                                  : null,
                              onEdit: widget.onEditProduct != null
                                  ? () => widget.onEditProduct!(product)
                                  : null,
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _CategoryPill extends StatefulWidget {
  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;

  const _CategoryPill({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
  });

  @override
  State<_CategoryPill> createState() => _CategoryPillState();
}

class _CategoryPillState extends State<_CategoryPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.active;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: active ? PosColors.primary : PosColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active
                  ? PosColors.primary
                  : (_hovered ? PosColors.primaryBorder : PosColors.border),
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: PosColors.primary.withValues(alpha: 0.22),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: active
                      ? Colors.white
                      : (_hovered ? PosColors.primary : PosColors.textSecondary),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: active
                      ? Colors.white.withValues(alpha: 0.22)
                      : PosColors.text.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${widget.count}',
                  style: PosTheme.numStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : PosColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeightedToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _WeightedToggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Tampilkan hanya barang timbangan (kg/ons)',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => onChanged(!value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: value ? PosColors.amberSoft : PosColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: value ? PosColors.amberBorder : PosColors.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: value ? PosColors.primary : PosColors.surface,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: value ? PosColors.primary : PosColors.borderStrong,
                      width: 1.5,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: value
                      ? const Icon(Icons.check_rounded, size: 12, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: 7),
                Text(
                  'Khusus Timbangan',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: value ? PosColors.amber : PosColors.textSecondary,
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

class _CategoryScrollArrow extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  const _CategoryScrollArrow({
    super.key,
    required this.icon,
    required this.tooltip,
    this.enabled = true,
    required this.onTap,
  });

  @override
  State<_CategoryScrollArrow> createState() => _CategoryScrollArrowState();
}

class _CategoryScrollArrowState extends State<_CategoryScrollArrow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    final activeHover = enabled && _hovered;

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor:
            enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? widget.onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: !enabled
                  ? PosColors.surfaceSubtle
                  : (activeHover ? PosColors.primarySoft : PosColors.surface),
              shape: BoxShape.circle,
              border: Border.all(
                color: !enabled
                    ? PosColors.border
                    : (activeHover
                        ? PosColors.primary
                        : PosColors.borderStrong),
              ),
              boxShadow: enabled ? PosTheme.shadowSm : null,
            ),
            alignment: Alignment.center,
            child: Icon(
              widget.icon,
              size: 18,
              color: !enabled
                  ? PosColors.textMuted.withValues(alpha: 0.45)
                  : (activeHover ? PosColors.primary : PosColors.text),
            ),
          ),
        ),
      ),
    );
  }
}

class _CatalogRefreshButton extends StatefulWidget {
  final bool isLoading;
  final VoidCallback onTap;

  const _CatalogRefreshButton({
    required this.isLoading,
    required this.onTap,
  });

  @override
  State<_CatalogRefreshButton> createState() => _CatalogRefreshButtonState();
}

class _CatalogRefreshButtonState extends State<_CatalogRefreshButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Segarkan katalog, harga & stok kios terbaru dari server',
      child: MouseRegion(
        cursor: widget.isLoading
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          key: const ValueKey('btn_pos_refresh'),
          behavior: HitTestBehavior.opaque,
          onTap: widget.isLoading ? null : widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _hovered ? PosColors.primary : PosColors.primarySoft,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _hovered ? PosColors.primary : PosColors.primaryBorder,
              ),
            ),
            alignment: Alignment.center,
            child: widget.isLoading
                ? SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _hovered ? Colors.white : PosColors.primary,
                    ),
                  )
                : Icon(
                    Icons.refresh_rounded,
                    size: 18,
                    color: _hovered ? Colors.white : PosColors.primary,
                  ),
          ),
        ),
      ),
    );
  }
}

class _EmptyCatalogView extends StatelessWidget {
  final VoidCallback onReset;

  const _EmptyCatalogView({required this.onReset});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: PosColors.primarySoft,
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.search_off_rounded,
              size: 28,
              color: PosColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Barang tidak ditemukan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: PosColors.text,
            ),
          ),
          const SizedBox(height: 6),
          const SizedBox(
            width: 320,
            child: Text(
              'Coba kata kunci lain atau pilih kategori "Semua" untuk melihat katalog kios.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: PosColors.textSecondary,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: onReset,
            style: OutlinedButton.styleFrom(
              backgroundColor: PosColors.primarySoft,
              foregroundColor: PosColors.primary,
              side: const BorderSide(color: PosColors.primaryBorder),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Tampilkan Semua Barang',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
