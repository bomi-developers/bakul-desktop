import 'package:material_ui/material_ui.dart';
import '../models/pos_models.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';
import 'product_avatar.dart';

class ProductCard extends StatefulWidget {
  final Product product;
  final CartItem? cartItem;
  final bool isKeyboardSelected;
  final VoidCallback onTap;
  final VoidCallback? onOpenWeight;
  final VoidCallback? onEdit;

  const ProductCard({
    super.key,
    required this.product,
    this.cartItem,
    this.isKeyboardSelected = false,
    required this.onTap,
    this.onOpenWeight,
    this.onEdit,
  });

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  final ValueNotifier<bool> _hovered = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _hovered.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final inCart = widget.cartItem != null;
    final isEmptyStock = p.stock <= 0;

    final cardContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Row: Avatar + Sale Badge
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            ProductAvatar(
              name: p.name,
              category: p.category,
              imageUrl: p.image,
              size: 46,
              borderRadius: 12,
              fontSize: 14,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: isEmptyStock
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: PosColors.dangerSoft,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: PosColors.dangerBorder),
                      ),
                      child: const Text(
                        'Habis',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: PosColors.danger,
                        ),
                      ),
                    )
                  : (p.isWeighted
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: PosColors.amberSoft,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: PosColors.amberBorder),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.scale_rounded,
                                size: 11.5,
                                color: PosColors.amber,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Timbang',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: PosColors.amber,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: PosColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: PosColors.border),
                          ),
                          child: Text(
                            'Per ${p.unit}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: PosColors.textMuted,
                            ),
                          ),
                        )),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Product Name
        Expanded(
          child: Text(
            p.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              height: 1.28,
              color: PosColors.text,
            ),
          ),
        ),

        // Barcode / Stock + quick scale button (Edit button hidden in read-only cashier mode)
        Row(
          children: [
            Expanded(
              child: Text(
                'Stok: ${formatCleanDecimal(p.stock)} ${p.unit}',
                overflow: TextOverflow.ellipsis,
                style: PosTheme.monoStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: p.stockStatus == StockStatus.empty
                      ? PosColors.danger
                      : (p.stockStatus == StockStatus.low
                          ? PosColors.amber
                          : PosColors.textMuted),
                ),
              ),
            ),
            if (p.isWeighted && !isEmptyStock && widget.onOpenWeight != null) ...[
              const SizedBox(width: 4),
              _CardMiniButton(
                icon: Icons.scale_rounded,
                tooltip: 'Atur berat / beli nominal Rp',
                isAmber: true,
                onTap: widget.onOpenWeight!,
              ),
            ],
            if (widget.onEdit != null) ...[
              const SizedBox(width: 4),
              _CardMiniButton(
                icon: Icons.edit_rounded,
                tooltip: 'Edit produk, harga, atau foto (Admin)',
                onTap: widget.onEdit!,
              ),
            ],
          ],
        ),

        const SizedBox(height: 8),

        // Divider + Price
        Container(
          padding: const EdgeInsets.only(top: 7),
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: PosColors.border, width: 1),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  formatRupiah(p.price),
                  overflow: TextOverflow.ellipsis,
                  style: PosTheme.numStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: PosColors.primary,
                  ),
                ),
              ),
              Text(
                '/${p.unit}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: PosColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Tooltip(
      message: isEmptyStock ? 'Stok habis — tidak dapat dibeli' : '',
      child: MouseRegion(
        cursor: isEmptyStock
            ? SystemMouseCursors.forbidden
            : SystemMouseCursors.click,
        onEnter: (_) {
          if (!isEmptyStock) _hovered.value = true;
        },
        onExit: (_) => _hovered.value = false,
        child: GestureDetector(
          onTap: isEmptyStock ? null : widget.onTap,
          child: Opacity(
            opacity: isEmptyStock ? 0.58 : 1.0,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: _hovered,
                  child: cardContent,
                  builder: (_, isHovered, child) {
                    final kbd = widget.isKeyboardSelected;
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        color: isEmptyStock
                            ? PosColors.surfaceSubtle
                            : (kbd
                                ? const Color(0xFFEAF7F0)
                                : (inCart
                                    ? const Color(0xFFFBFDFC)
                                    : (isHovered
                                        ? const Color(0xFFFAFDFB)
                                        : PosColors.surface))),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isEmptyStock
                              ? PosColors.border
                              : (kbd
                                  ? PosColors.primary
                                  : (isHovered || inCart
                                      ? PosColors.primaryBorder
                                      : PosColors.border)),
                          width: !isEmptyStock && kbd ? 2.5 : 1.5,
                        ),
                        boxShadow: !isEmptyStock && kbd
                            ? [
                                BoxShadow(
                                  color:
                                      PosColors.primary.withValues(alpha: 0.22),
                                  blurRadius: 12,
                                  spreadRadius: 1,
                                ),
                              ]
                            : null,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(13),
                        child: child,
                      ),
                    );
                  },
                ),

                // Floating Cart Quantity Pill
                if (inCart)
                  Positioned(
                    top: -8,
                    right: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: PosColors.primary,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: PosColors.surface, width: 2),
                      ),
                      child: Text(
                        formatCardCartPill(widget.cartItem!),
                        style: PosTheme.numStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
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

class _CardMiniButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool isAmber;
  final VoidCallback onTap;

  const _CardMiniButton({
    required this.icon,
    required this.tooltip,
    this.isAmber = false,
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
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: isAmber ? PosColors.amberSoft : PosColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isAmber ? PosColors.amberBorder : PosColors.border,
              ),
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              size: 13,
              color: isAmber ? PosColors.amber : PosColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
