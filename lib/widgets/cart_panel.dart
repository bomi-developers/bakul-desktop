import 'package:material_ui/material_ui.dart';
import '../models/pos_models.dart';
import '../models/shortcut_config.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';
import 'product_avatar.dart';
import 'smooth_scroll_view.dart';

class CartPanel extends StatefulWidget {
  final PosController controller;
  final FocusNode noteFocusNode;
  final VoidCallback onOpenCustomerPicker;
  final VoidCallback onOpenDiscountModal;
  final ValueChanged<CartItem> onEditWeight;
  final VoidCallback onCheckout;
  final VoidCallback onClearCartRequested;

  const CartPanel({
    super.key,
    required this.controller,
    required this.noteFocusNode,
    required this.onOpenCustomerPicker,
    required this.onOpenDiscountModal,
    required this.onEditWeight,
    required this.onCheckout,
    required this.onClearCartRequested,
  });

  @override
  State<CartPanel> createState() => _CartPanelState();
}

class _CartPanelState extends State<CartPanel> {
  late final TextEditingController _noteCtrl;
  final SmoothDesktopScrollController _cartScrollCtrl =
      SmoothDesktopScrollController();
  String? _lastSelectedCartId;

  @override
  void initState() {
    super.initState();
    _noteCtrl = TextEditingController(text: widget.controller.transactionNote);
    _lastSelectedCartId = widget.controller.selectedCartItem?.productId;
    widget.controller.addListener(_syncControllers);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncControllers);
    _noteCtrl.dispose();
    _cartScrollCtrl.dispose();
    super.dispose();
  }

  void _syncControllers() {
    if (_noteCtrl.text != widget.controller.transactionNote) {
      _noteCtrl.text = widget.controller.transactionNote;
    }

    final selId = widget.controller.selectedCartItem?.productId;
    if (selId != null && selId != _lastSelectedCartId) {
      _lastSelectedCartId = selId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _ensureCartItemVisible(selId);
      });
    } else if (selId == null) {
      _lastSelectedCartId = null;
    }
  }

  void _ensureCartItemVisible(String productId) {
    if (!mounted || !_cartScrollCtrl.hasClients) return;
    final items = widget.controller.cart;
    final idx = items.indexWhere((c) => c.productId == productId);
    if (idx == -1) return;

    const approxTileHeight = 104.0;
    final itemTop = 12.0 + idx * approxTileHeight;
    final itemBottom = itemTop + approxTileHeight;
    final pos = _cartScrollCtrl.position;

    double? target;
    if (itemBottom > pos.pixels + pos.viewportDimension) {
      target = (itemBottom - pos.viewportDimension)
          .clamp(pos.minScrollExtent, pos.maxScrollExtent);
    } else if (itemTop < pos.pixels) {
      target = itemTop.clamp(pos.minScrollExtent, pos.maxScrollExtent);
    }

    if (target != null && (target - pos.pixels).abs() > 1.0) {
      _cartScrollCtrl.animateTo(
        target,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final items = ctrl.cart;
    final hasItems = items.isNotEmpty;
    final totals = ctrl.totals;
    final discount = ctrl.discount;
    final selectedCustomer = ctrl.selectedCustomer;

    String? shortDiscountBadge(DiscountState s) {
      if (!s.enabled || s.value <= 0) return null;
      if (s.mode == DiscountMode.pct) {
        return '${formatCleanDecimal(s.value, maxDecimals: 1)}%';
      }
      if (s.value >= 1000) {
        return '${formatCleanDecimal(s.value / 1000, maxDecimals: 1)}k';
      }
      return '${s.value.round()}';
    }

    final discountBadge = shortDiscountBadge(discount);

    return Container(
      width: 396,
      decoration: const BoxDecoration(
        color: PosColors.surface,
        border: Border(
          left: BorderSide(color: PosColors.border, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x0816211B),
            blurRadius: 20,
            offset: Offset(-4, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          // Cart Header
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 16, 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: PosColors.border)),
            ),
            child: Row(
              children: [
                const Text(
                  'Keranjang',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: PosColors.text,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: PosColors.primarySoft,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        ctrl.currentOrderCode,
                        overflow: TextOverflow.ellipsis,
                        style: PosTheme.monoStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: PosColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _HeaderIconBtn(
                  icon: Icons.pause_rounded,
                  tooltip: 'Tahan pesanan ini (Draft)',
                  onTap: ctrl.holdCurrentOrder,
                ),
                const SizedBox(width: 6),
                _HeaderIconBtn(
                  icon: Icons.delete_outline_rounded,
                  tooltip: 'Kosongkan keranjang',
                  isDanger: true,
                  onTap: hasItems ? widget.onClearCartRequested : null,
                ),
              ],
            ),
          ),

          // Customer Picker Bar + Transaction Note Field
          Container(
            padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
            decoration: const BoxDecoration(
              color: PosColors.surfaceSubtle,
              border: Border(bottom: BorderSide(color: PosColors.border)),
            ),
            child: Column(
              children: [
                // Customer Picker Trigger
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onOpenCustomerPicker,
                    child: Container(
                      key: const ValueKey('btn_cart_customer_picker'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: selectedCustomer != null
                            ? PosColors.primarySoft
                            : PosColors.surface,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: selectedCustomer != null
                              ? PosColors.primaryBorder
                              : PosColors.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            selectedCustomer != null
                                ? Icons.person_rounded
                                : Icons.person_outline_rounded,
                            size: 16,
                            color: selectedCustomer != null
                                ? PosColors.primary
                                : PosColors.textMuted,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  selectedCustomer?.name ?? 'Pelanggan Umum',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: selectedCustomer != null
                                        ? PosColors.primaryDark
                                        : PosColors.text,
                                  ),
                                ),
                                if (selectedCustomer != null &&
                                    selectedCustomer.phone.isNotEmpty)
                                  Text(
                                    selectedCustomer.phone,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: PosColors.textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (selectedCustomer != null)
                            Tooltip(
                              message: 'Kembali ke Pelanggan Umum',
                              child: GestureDetector(
                                onTap: () => ctrl.selectCustomer(null),
                                child: const Padding(
                                  padding: EdgeInsets.all(2),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 15,
                                    color: PosColors.primary,
                                  ),
                                ),
                              ),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: PosColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: PosColors.border),
                              ),
                              child: Text(
                                '${ctrl.shortcutLabel(PosShortcutAction.focusCustomer)} Pilih',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: PosColors.textMuted,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),

                // Compact Transaction Note Input
                Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: PosColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: PosColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.sticky_note_2_outlined,
                        size: 14,
                        color: PosColors.textMuted,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: TextField(
                          key: const ValueKey('input_cart_note'),
                          controller: _noteCtrl,
                          focusNode: widget.noteFocusNode,
                          onChanged: ctrl.setTransactionNote,
                          maxLength: 80,
                          style: const TextStyle(
                            fontSize: 12,
                            color: PosColors.text,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: const InputDecoration(
                            isDense: true,
                            counterText: '',
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(vertical: 6),
                            hintText: 'Catatan transaksi (opsional)...',
                            hintStyle: TextStyle(
                              fontSize: 12,
                              color: PosColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Cart Items or Empty State
          Expanded(
            child: !hasItems
                ? const _EmptyCartState()
                : SmoothWheelScroll(
                    controller: _cartScrollCtrl,
                    builder: (context, scrollCtrl) => ListView.separated(
                      controller: scrollCtrl,
                      scrollCacheExtent: const ScrollCacheExtent.pixels(400),
                      padding: const EdgeInsets.all(12),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final isHighlighted =
                            ctrl.lastAddedProductId == item.productId;
                        final isSelected =
                            ctrl.selectedCartItem?.productId == item.productId;
                        final stock = ctrl.findProduct(item.productId)?.stock;
                        final canIncrement = stock == null
                            ? true
                            : (item.isWeighted
                                ? (item.qty * 1000).round() <
                                    (stock * 1000).round()
                                : item.qty.round() < stock.floor());
                        return _CartItemTile(
                          item: item,
                          highlighted: isHighlighted,
                          selected: isSelected,
                          canIncrement: canIncrement,
                          onSelect: () =>
                              ctrl.selectCartProduct(item.productId),
                          onAdjustUnit: (delta) =>
                              ctrl.adjustUnitQty(item.productId, delta),
                          onAdjustWeight: (deltaKg) =>
                              ctrl.adjustWeightQty(item.productId, deltaKg),
                          onEditWeight: () => widget.onEditWeight(item),
                          onRemove: () => ctrl.removeCartItem(item.productId),
                        );
                      },
                    ),
                  ),
          ),

          // Cart Footer (Discount only — Tax & Service hidden per API v1)
          Container(
            padding: const EdgeInsets.fromLTRB(18, 13, 18, 16),
            decoration: const BoxDecoration(
              color: PosColors.surface,
              border: Border(top: BorderSide(color: PosColors.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Single Discount Action Button (Tax & Service hidden)
                _DiscountActionRow(
                  key: const ValueKey('btn_charge_discount'),
                  activeBadge: discountBadge,
                  shortcutLabel:
                      ctrl.shortcutLabel(PosShortcutAction.focusDiscount),
                  onTap: widget.onOpenDiscountModal,
                  onClear: discountBadge != null ? ctrl.removeDiscount : null,
                ),
                const SizedBox(height: 10),

                // Summary Lines
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Subtotal (${items.length} item)',
                      style: const TextStyle(
                        fontSize: 13,
                        color: PosColors.textSecondary,
                      ),
                    ),
                    Text(
                      formatRupiah(totals.subtotal),
                      style: PosTheme.numStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: PosColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                if (totals.discountAmount > 0) ...[
                  const SizedBox(height: 5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        discount.mode == DiscountMode.pct
                            ? 'Diskon (${formatCleanDecimal(discount.value, maxDecimals: 1)}%)'
                            : 'Diskon',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: PosColors.danger,
                        ),
                      ),
                      Text(
                        '-${formatRupiah(totals.discountAmount)}',
                        style: PosTheme.numStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: PosColors.danger,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.only(top: 9),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: PosColors.borderStrong, width: 1),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Bayar',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: PosColors.text,
                        ),
                      ),
                      Text(
                        formatRupiah(totals.total),
                        style: PosTheme.numStyle(
                          fontSize: 19.5,
                          fontWeight: FontWeight.w800,
                          color: PosColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Primary Checkout CTA Button (Metode pembayaran dipilih di Modal Pembayaran)
                _CheckoutButton(
                  enabled: hasItems,
                  shortcutLabel: ctrl.shortcutLabel(PosShortcutAction.checkout),
                  onTap: widget.onCheckout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscountActionRow extends StatefulWidget {
  final String? activeBadge;
  final String shortcutLabel;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _DiscountActionRow({
    super.key,
    required this.activeBadge,
    required this.shortcutLabel,
    required this.onTap,
    this.onClear,
  });

  @override
  State<_DiscountActionRow> createState() => _DiscountActionRowState();
}

class _DiscountActionRowState extends State<_DiscountActionRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isActive = widget.activeBadge != null;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: isActive
                ? PosColors.dangerSoft
                : (_hovered ? PosColors.surfaceHover : PosColors.surfaceSubtle),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive
                  ? PosColors.dangerBorder
                  : (_hovered ? PosColors.borderStrong : PosColors.border),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.local_offer_outlined,
                size: 15,
                color: isActive ? PosColors.danger : PosColors.textSecondary,
              ),
              const SizedBox(width: 7),
              Text(
                isActive ? 'Diskon Aktif' : 'Tambah Diskon Belanja',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isActive ? PosColors.danger : PosColors.textSecondary,
                ),
              ),
              const Spacer(),
              if (isActive) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: PosColors.danger,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    widget.activeBadge!,
                    style: PosTheme.numStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (widget.onClear != null) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: widget.onClear,
                    child: const Icon(
                      Icons.close_rounded,
                      size: 15,
                      color: PosColors.danger,
                    ),
                  ),
                ],
              ] else
                Text(
                  widget.shortcutLabel,
                  style: PosTheme.monoStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: PosColors.textMuted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderIconBtn extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final bool isDanger;
  final VoidCallback? onTap;

  const _HeaderIconBtn({
    required this.icon,
    required this.tooltip,
    this.isDanger = false,
    this.onTap,
  });

  @override
  State<_HeaderIconBtn> createState() => _HeaderIconBtnState();
}

class _HeaderIconBtnState extends State<_HeaderIconBtn> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final bg = !enabled
        ? PosColors.surfaceSubtle
        : (_hovered
            ? (widget.isDanger ? PosColors.dangerSoft : PosColors.surfaceSubtle)
            : PosColors.surface);
    final border = !enabled
        ? PosColors.border
        : (_hovered
            ? (widget.isDanger ? PosColors.dangerBorder : PosColors.borderStrong)
            : PosColors.border);
    final fg = !enabled
        ? PosColors.textMuted.withValues(alpha: 0.45)
        : (_hovered
            ? (widget.isDanger ? PosColors.danger : PosColors.text)
            : PosColors.textSecondary);

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: border),
            ),
            alignment: Alignment.center,
            child: Icon(widget.icon, size: 17, color: fg),
          ),
        ),
      ),
    );
  }
}

class _EmptyCartState extends StatelessWidget {
  const _EmptyCartState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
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
                Icons.shopping_bag_outlined,
                size: 28,
                color: PosColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Keranjang masih kosong',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: PosColors.text,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Scan barcode dengan alat scanner atau langsung klik produk di sebelah kiri untuk masuk ke daftar pembelian.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: PosColors.textMuted,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartItemTile extends StatelessWidget {
  final CartItem item;
  final bool highlighted;
  final bool selected;
  final bool canIncrement;
  final VoidCallback onSelect;
  final ValueChanged<int> onAdjustUnit;
  final ValueChanged<double> onAdjustWeight;
  final VoidCallback onEditWeight;
  final VoidCallback onRemove;

  const _CartItemTile({
    required this.item,
    required this.highlighted,
    required this.selected,
    required this.canIncrement,
    required this.onSelect,
    required this.onAdjustUnit,
    required this.onAdjustWeight,
    required this.onEditWeight,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: highlighted
              ? const Color(0xFFE5F6EC)
              : (selected ? const Color(0xFFF3FAF6) : PosColors.surfaceSubtle),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: highlighted || selected ? PosColors.primary : PosColors.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProductAvatar(
                  name: item.name,
                  category: item.category,
                  imageUrl: item.image,
                  size: 36,
                  borderRadius: 9,
                  fontSize: 11.5,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          color: PosColors.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatRupiah(item.price)} / ${item.unit}',
                        style: PosTheme.numStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: PosColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Tooltip(
                  message: 'Hapus item',
                  child: InkWell(
                    onTap: onRemove,
                    borderRadius: BorderRadius.circular(6),
                    hoverColor: PosColors.dangerSoft,
                    child: const SizedBox(
                      width: 26,
                      height: 26,
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: PosColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (item.isWeighted)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _StepSquareBtn(
                        label: '−',
                        tooltip: 'Kurangi 250g',
                        onTap: () => onAdjustWeight(-0.25),
                      ),
                      const SizedBox(width: 5),
                      Tooltip(
                        message: 'Ubah berat / beli nominal Rp',
                        child: InkWell(
                          onTap: onEditWeight,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4.5,
                            ),
                            decoration: BoxDecoration(
                              color: PosColors.amberSoft,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: PosColors.amberBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.scale_rounded,
                                  size: 12,
                                  color: PosColors.amber,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  formatShortQty(item),
                                  style: PosTheme.numStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.amber,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                const Icon(
                                  Icons.edit_rounded,
                                  size: 11.5,
                                  color: PosColors.amber,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      _StepSquareBtn(
                        key: ValueKey('btn_cart_plus_${item.productId}'),
                        label: '+',
                        tooltip: canIncrement
                            ? 'Tambah 250g'
                            : 'Mencapai batas stok kios',
                        onTap: canIncrement ? () => onAdjustWeight(0.25) : null,
                      ),
                    ],
                  )
                else
                  Container(
                    decoration: BoxDecoration(
                      color: PosColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: PosColors.borderStrong),
                    ),
                    clipBehavior: Clip.hardEdge,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _QtyStepperBtn(
                          key: ValueKey('btn_cart_minus_${item.productId}'),
                          label: '−',
                          onTap: () => onAdjustUnit(-1),
                        ),
                        Container(
                          constraints: const BoxConstraints(minWidth: 34),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          alignment: Alignment.center,
                          child: Text(
                            '${item.qty.round()}',
                            style: PosTheme.numStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        _QtyStepperBtn(
                          key: ValueKey('btn_cart_plus_${item.productId}'),
                          label: '+',
                          tooltip: canIncrement
                              ? 'Tambah 1 ${item.unit}'
                              : 'Mencapai batas stok kios',
                          onTap: canIncrement ? () => onAdjustUnit(1) : null,
                        ),
                      ],
                    ),
                  ),
                Text(
                  formatRupiah(item.subtotal),
                  style: PosTheme.numStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: PosColors.text,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StepSquareBtn extends StatelessWidget {
  final String label;
  final String tooltip;
  final VoidCallback? onTap;

  const _StepSquareBtn({
    super.key,
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.forbidden,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: enabled ? PosColors.surface : PosColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: enabled ? PosColors.borderStrong : PosColors.border,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1,
                color: enabled
                    ? PosColors.text
                    : PosColors.textMuted.withValues(alpha: 0.45),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QtyStepperBtn extends StatelessWidget {
  final String label;
  final String? tooltip;
  final VoidCallback? onTap;

  const _QtyStepperBtn({
    super.key,
    required this.label,
    this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final btn = MouseRegion(
      cursor: enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.forbidden,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          color: enabled ? Colors.transparent : PosColors.surfaceSubtle,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                height: 1,
                color: enabled
                    ? PosColors.text
                    : PosColors.textMuted.withValues(alpha: 0.45),
              ),
            ),
          ),
        ),
      ),
    );
    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: btn);
    }
    return btn;
  }
}

class _CheckoutButton extends StatefulWidget {
  final bool enabled;
  final String shortcutLabel;
  final VoidCallback onTap;

  const _CheckoutButton({
    required this.enabled,
    required this.shortcutLabel,
    required this.onTap,
  });

  @override
  State<_CheckoutButton> createState() => _CheckoutButtonState();
}

class _CheckoutButtonState extends State<_CheckoutButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = !widget.enabled
        ? PosColors.primary.withValues(alpha: 0.42)
        : (_hovered ? PosColors.primaryHover : PosColors.primary);

    return MouseRegion(
      cursor:
          widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            boxShadow: widget.enabled
                ? [
                    BoxShadow(
                      color: PosColors.primary.withValues(alpha: 0.25),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Bayar Sekarang',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  widget.shortcutLabel,
                  style: PosTheme.monoStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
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
