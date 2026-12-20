import 'package:material_ui/material_ui.dart';
import '../data/default_products.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import 'product_card.dart';
import 'search_hero_bar.dart';

class CatalogSection extends StatelessWidget {
  final PosController controller;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final ValueChanged<String> onSearchSubmitted;
  final ValueChanged<Product> onProductTap;
  final ValueChanged<Product> onOpenWeightModal;
  final ValueChanged<Product> onEditProduct;

  const CatalogSection({
    super.key,
    required this.controller,
    required this.searchController,
    required this.searchFocusNode,
    required this.onSearchSubmitted,
    required this.onProductTap,
    required this.onOpenWeightModal,
    required this.onEditProduct,
  });

  @override
  Widget build(BuildContext context) {
    final products = controller.filteredProducts;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Prominent Highlighted Search & Barcode Scan Bar
          SearchHeroBar(
            controller: searchController,
            focusNode: searchFocusNode,
            onChanged: controller.setSearchQuery,
            onSubmitted: onSearchSubmitted,
            onClear: () {
              searchController.clear();
              controller.setSearchQuery('');
              searchFocusNode.requestFocus();
            },
          ),
          const SizedBox(height: 14),

          // Category Tabs + Meta Toolbar
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: kCategories.map((cat) {
                      final active = controller.activeCategory == cat.id;
                      final count = controller.countForCategory(cat.id);
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _CategoryPill(
                          label: cat.label,
                          count: count,
                          active: active,
                          onTap: () => controller.setCategory(cat.id),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${products.length} produk',
                style: PosTheme.numStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: PosColors.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              _WeightedToggle(
                value: controller.weightedOnly,
                onChanged: controller.setWeightedOnly,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Product Grid or Empty State
          Expanded(
            child: products.isEmpty
                ? _EmptyCatalogView(
                    onReset: () {
                      searchController.clear();
                      controller.resetFilters();
                    },
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final cols = (width / 192).floor().clamp(2, 6);
                      return GridView.builder(
                        padding: const EdgeInsets.only(top: 6, right: 6, bottom: 12),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          mainAxisExtent: 184,
                        ),
                        itemCount: products.length,
                        itemBuilder: (context, index) {
                          final product = products[index];
                          final cartItem = controller.findCartItem(product.id);
                          return ProductCard(
                            product: product,
                            cartItem: cartItem,
                            onTap: () => onProductTap(product),
                            onOpenWeight: product.isWeighted
                                ? () => onOpenWeightModal(product)
                                : null,
                            onEdit: () => onEditProduct(product),
                          );
                        },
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
              'Coba kata kunci lain, pilih kategori "Semua", atau tambahkan barang baru.',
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
