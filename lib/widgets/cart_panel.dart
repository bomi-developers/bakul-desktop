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
  final FocusNode customerFocusNode;
  final ValueChanged<ChargeTab> onOpenChargeModal;
  final ValueChanged<CartItem> onEditWeight;
  final VoidCallback onCheckout;
  final VoidCallback onClearCartRequested;

  const CartPanel({
    super.key,
    required this.controller,
    required this.customerFocusNode,
    required this.onOpenChargeModal,
    required this.onEditWeight,
    required this.onCheckout,
    required this.onClearCartRequested,
  });

  @override
  State<CartPanel> createState() => _CartPanelState();
}

class _CartPanelState extends State<CartPanel> {
  late final TextEditingController _customerCtrl;
  final SmoothDesktopScrollController _cartScrollCtrl =
      SmoothDesktopScrollController();
  String? _lastSelectedCartId;

  @override
  void initState() {
    super.initState();
    _customerCtrl = TextEditingController(text: widget.controller.customerName);
    _lastSelectedCartId = widget.controller.selectedCartItem?.productId;
    widget.controller.addListener(_syncControllers);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncControllers);
    _customerCtrl.dispose();
    _cartScrollCtrl.dispose();
    super.dispose();
  }

  void _syncControllers() {
    if (_customerCtrl.text != widget.controller.customerName) {
      _customerCtrl.text = widget.controller.customerName;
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
    final tax = ctrl.tax;
    final service = ctrl.service;

    String? shortChargeBadge(DiscountState s) {
      if (!s.enabled || s.value <= 0) return null;
      if (s.mode == DiscountMode.pct) {
        return '${formatCleanDecimal(s.value, maxDecimals: 1)}%';
      }
      if (s.value >= 1000) {
        return '${formatCleanDecimal(s.value / 1000, maxDecimals: 1)}k';
      }
      return '${s.value.round()}';
    }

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
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: PosColors.primarySoft,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    ctrl.currentOrderCode,
                    style: PosTheme.monoStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: PosColors.primary,
                    ),
                  ),
                ),
                const Spacer(),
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

          // Customer Input Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: const BoxDecoration(
              color: PosColors.surfaceSubtle,
              border: Border(bottom: BorderSide(color: PosColors.border)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.person_outline_rounded,
                  size: 16,
                  color: PosColors.textMuted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _customerCtrl,
                    focusNode: widget.customerFocusNode,
                    onChanged: ctrl.setCustomerName,
                    maxLength: 40,
                    style: const TextStyle(
                      fontSize: 13,
                      color: PosColors.text,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      counterText: '',
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 4),
                      hintText:
                          'Pelanggan Umum (${ctrl.shortcutLabel(PosShortcutAction.focusCustomer)}: isi nama/catatan)',
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: PosColors.textMuted,
                      ),
                    ),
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
                        return _CartItemTile(
                          item: item,
                          highlighted: isHighlighted,
                          selected: isSelected,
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

          // Cart Footer
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            decoration: const BoxDecoration(
              color: PosColors.surface,
              border: Border(top: BorderSide(color: PosColors.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 3 Icon Action Buttons: Diskon | Tax | Service (opens popup)
                Row(
                  children: [
                    Expanded(
                      child: _ChargeIconButton(
                        key: const ValueKey('btn_charge_discount'),
                        icon: Icons.local_offer_outlined,
                        label: 'Diskon',
                        activeBadge: shortChargeBadge(discount),
                        activeColor: PosColors.danger,
                        activeBg: PosColors.dangerSoft,
                        activeBorder: PosColors.dangerBorder,
                        tooltip:
                            'Atur Diskon (${ctrl.shortcutLabel(PosShortcutAction.focusDiscount)})',
                        onTap: () => widget.onOpenChargeModal(ChargeTab.discount),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: _ChargeIconButton(
                        key: const ValueKey('btn_charge_tax'),
                        icon: Icons.receipt_long_outlined,
                        label: 'Tax',
                        activeBadge: shortChargeBadge(tax),
                        activeColor: const Color(0xFF1D4ED8),
                        activeBg: const Color(0xFFEBF0FF),
                        activeBorder: const Color(0xFFBFDBFE),
                        tooltip: 'Atur Pajak / PPN',
                        onTap: () => widget.onOpenChargeModal(ChargeTab.tax),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: _ChargeIconButton(
                        key: const ValueKey('btn_charge_service'),
                        icon: Icons.room_service_outlined,
                        label: 'Service',
                        activeBadge: shortChargeBadge(service),
                        activeColor: PosColors.amber,
                        activeBg: PosColors.amberSoft,
                        activeBorder: PosColors.amberBorder,
                        tooltip: 'Atur Biaya Service',
                        onTap: () => widget.onOpenChargeModal(ChargeTab.service),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 11),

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
                if (totals.serviceAmount > 0) ...[
                  const SizedBox(height: 5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        service.mode == DiscountMode.pct
                            ? 'Service (${formatCleanDecimal(service.value, maxDecimals: 1)}%)'
                            : 'Service',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: PosColors.textSecondary,
                        ),
                      ),
                      Text(
                        '+${formatRupiah(totals.serviceAmount)}',
                        style: PosTheme.numStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: PosColors.text,
                        ),
                      ),
                    ],
                  ),
                ],
                if (totals.taxAmount > 0) ...[
                  const SizedBox(height: 5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        tax.mode == DiscountMode.pct
                            ? 'Tax / PPN (${formatCleanDecimal(tax.value, maxDecimals: 1)}%)'
                            : 'Tax / PPN',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: PosColors.textSecondary,
                        ),
                      ),
                      Text(
                        '+${formatRupiah(totals.taxAmount)}',
                        style: PosTheme.numStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: PosColors.text,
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

                // Payment Methods
                Row(
                  children: [
                    Expanded(
                      child: _PayMethodChip(
                        icon: Icons.payments_outlined,
                        label: 'Tunai',
                        active: ctrl.paymentMethod == PaymentMethod.tunai,
                        onTap: () => ctrl.setPaymentMethod(PaymentMethod.tunai),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: _PayMethodChip(
                        icon: Icons.qr_code_2_rounded,
                        label: 'QRIS',
                        active: ctrl.paymentMethod == PaymentMethod.qris,
                        onTap: () => ctrl.setPaymentMethod(PaymentMethod.qris),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: _PayMethodChip(
                        icon: Icons.credit_card_rounded,
                        label: 'Transfer',
                        active: ctrl.paymentMethod == PaymentMethod.transfer,
                        onTap: () =>
                            ctrl.setPaymentMethod(PaymentMethod.transfer),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Primary Checkout CTA Button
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
  final VoidCallback onSelect;
  final ValueChanged<int> onAdjustUnit;
  final ValueChanged<double> onAdjustWeight;
  final VoidCallback onEditWeight;
  final VoidCallback onRemove;

  const _CartItemTile({
    required this.item,
    required this.highlighted,
    required this.selected,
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
                      label: '+',
                      tooltip: 'Tambah 250g',
                      onTap: () => onAdjustWeight(0.25),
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
                  clipBehavior: Clip.antiAlias,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _QtyStepperBtn(
                        label: '−',
                        onTap: () => onAdjustUnit(-1),
                      ),
                      Container(
                        constraints: const BoxConstraints(minWidth: 30),
                        alignment: Alignment.center,
                        child: Text(
                          '${item.qty.round()}',
                          style: PosTheme.numStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      _QtyStepperBtn(
                        label: '+',
                        onTap: () => onAdjustUnit(1),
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
  final VoidCallback onTap;

  const _StepSquareBtn({
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        hoverColor: PosColors.primarySoft,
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
              color: PosColors.text,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}

class _QtyStepperBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QtyStepperBtn({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      hoverColor: PosColors.primarySoft,
      child: SizedBox(
        width: 29,
        height: 28,
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: PosColors.text,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}

class _ChargeIconButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final String? activeBadge;
  final Color activeColor;
  final Color activeBg;
  final Color activeBorder;
  final String tooltip;
  final VoidCallback onTap;

  const _ChargeIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.activeBadge,
    required this.activeColor,
    required this.activeBg,
    required this.activeBorder,
    required this.tooltip,
    required this.onTap,
  });

  @override
  State<_ChargeIconButton> createState() => _ChargeIconButtonState();
}

class _ChargeIconButtonState extends State<_ChargeIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isActive = widget.activeBadge != null;
    final bg = isActive
        ? widget.activeBg
        : (_hovered ? PosColors.surfaceHover : PosColors.surfaceSubtle);
    final border = isActive
        ? widget.activeBorder
        : (_hovered ? PosColors.primaryBorder : PosColors.border);
    final fg = isActive
        ? widget.activeColor
        : (_hovered ? PosColors.primary : PosColors.textSecondary);

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 130),
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: border, width: isActive ? 1.4 : 1),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(widget.icon, size: 15, color: fg),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    isActive ? widget.activeBadge! : widget.label,
                    overflow: TextOverflow.ellipsis,
                    style: PosTheme.numStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: fg,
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

class _PayMethodChip extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _PayMethodChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  State<_PayMethodChip> createState() => _PayMethodChipState();
}

class _PayMethodChipState extends State<_PayMethodChip> {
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
          height: 38,
          decoration: BoxDecoration(
            color: active ? PosColors.primarySoft : PosColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: active
                  ? PosColors.primary
                  : (_hovered ? PosColors.primaryBorder : PosColors.border),
              width: 1.5,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  widget.icon,
                  size: 14.5,
                  color: active ? PosColors.primary : PosColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    widget.label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: active ? PosColors.primary : PosColors.textSecondary,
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
    final enabled = widget.enabled;

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: enabled ? widget.onTap : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 140),
          opacity: enabled ? 1.0 : 0.48,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: _hovered && enabled
                  ? PosColors.primaryHover
                  : PosColors.primary,
              borderRadius: BorderRadius.circular(12),
              boxShadow: enabled
                  ? [
                      BoxShadow(
                        color: PosColors.primary.withValues(alpha: 0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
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
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    widget.shortcutLabel,
                    style: PosTheme.monoStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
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
