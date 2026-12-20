import 'package:material_ui/material_ui.dart';
import '../models/pos_models.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';
import 'product_avatar.dart';

class ProductCard extends StatefulWidget {
  final Product product;
  final CartItem? cartItem;
  final VoidCallback onTap;
  final VoidCallback? onOpenWeight;
  final VoidCallback onEdit;

  const ProductCard({
    super.key,
    required this.product,
    this.cartItem,
    required this.onTap,
    this.onOpenWeight,
    required this.onEdit,
  });

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final inCart = widget.cartItem != null;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          setState(() => _pressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(
                0,
                _pressed ? 0 : (_hovered ? -2 : 0),
                0,
              ),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: inCart ? const Color(0xFFFBFDFC) : PosColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _hovered || inCart ? PosColors.primary : PosColors.border,
                  width: 1.5,
                ),
                boxShadow: _hovered ? PosTheme.shadowMd : null,
              ),
              child: Column(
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
                        child: p.isWeighted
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
                              ),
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

                  // Barcode / SKU + quick mini action buttons
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          p.barcode.isNotEmpty ? p.barcode : p.sku,
                          overflow: TextOverflow.ellipsis,
                          style: PosTheme.monoStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: PosColors.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (p.isWeighted && widget.onOpenWeight != null) ...[
                        _CardMiniButton(
                          icon: Icons.scale_rounded,
                          tooltip: 'Atur berat / beli nominal Rp',
                          isAmber: true,
                          onTap: widget.onOpenWeight!,
                        ),
                        const SizedBox(width: 4),
                      ],
                      _CardMiniButton(
                        icon: Icons.edit_rounded,
                        tooltip: 'Edit produk, harga, foto, atau barcode',
                        onTap: widget.onEdit,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Dashed Divider + Price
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
              ),
            ),

            // Floating Cart Quantity Pill
            if (inCart)
              Positioned(
                top: -8,
                right: -6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: PosColors.primary,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: PosColors.surface, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: PosColors.primary.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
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
    );
  }
}

class _CardMiniButton extends StatefulWidget {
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
  State<_CardMiniButton> createState() => _CardMiniButtonState();
}

class _CardMiniButtonState extends State<_CardMiniButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.isAmber
        ? (_hovered ? PosColors.amberBorder : PosColors.amberSoft)
        : (_hovered ? PosColors.primarySoft : PosColors.surfaceSubtle);
    final border = widget.isAmber
        ? PosColors.amberBorder
        : (_hovered ? PosColors.primary : PosColors.border);
    final fg = widget.isAmber
        ? PosColors.amber
        : (_hovered ? PosColors.primary : PosColors.textSecondary);

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: border),
            ),
            alignment: Alignment.center,
            child: Icon(widget.icon, size: 13, color: fg),
          ),
        ),
      ),
    );
  }
}
