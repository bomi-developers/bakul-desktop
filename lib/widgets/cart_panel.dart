import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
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
  final FocusNode discountFocusNode;
  final ValueChanged<CartItem> onEditWeight;
  final VoidCallback onCheckout;
  final VoidCallback onClearCartRequested;

  const CartPanel({
    super.key,
    required this.controller,
    required this.customerFocusNode,
    required this.discountFocusNode,
    required this.onEditWeight,
    required this.onCheckout,
    required this.onClearCartRequested,
  });

  @override
  State<CartPanel> createState() => _CartPanelState();
}

class _CartPanelState extends State<CartPanel> {
  late final TextEditingController _customerCtrl;
  late final TextEditingController _discountCtrl;
  final SmoothDesktopScrollController _cartScrollCtrl =
      SmoothDesktopScrollController();
  String? _lastSelectedCartId;

  @override
  void initState() {
    super.initState();
    _customerCtrl = TextEditingController(text: widget.controller.customerName);
    _discountCtrl = TextEditingController();
    _lastSelectedCartId = widget.controller.selectedCartItem?.productId;
    widget.controller.addListener(_syncControllers);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncControllers);
    _customerCtrl.dispose();
    _discountCtrl.dispose();
    _cartScrollCtrl.dispose();
    super.dispose();
  }

  void _syncControllers() {
    if (_customerCtrl.text != widget.controller.customerName) {
      _customerCtrl.text = widget.controller.customerName;
    }
    final disc = widget.controller.discount;
    if (!disc.enabled && _discountCtrl.text.isNotEmpty) {
      _discountCtrl.clear();
    } else if (disc.enabled && disc.value > 0 && _discountCtrl.text.isEmpty) {
      _discountCtrl.text = formatCleanDecimal(disc.value, maxDecimals: 2);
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
                // Discount Row
                if (!discount.enabled)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: InkWell(
                      onTap: () {
                        ctrl.enableDiscount();
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          widget.discountFocusNode.requestFocus();
                        });
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 3,
                          horizontal: 2,
                        ),
                        child: Text(
                          '+ Tambah Diskon (${ctrl.shortcutLabel(PosShortcutAction.focusDiscount)})',
                          style: const TextStyle(
                            color: PosColors.primary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Row(
                    children: [
                      // Rp / % segmented toggle
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: PosColors.borderStrong),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _DiscModeBtn(
                              label: 'Rp',
                              active: discount.mode == DiscountMode.rp,
                              onTap: () => ctrl.setDiscountMode(DiscountMode.rp),
                            ),
                            _DiscModeBtn(
                              label: '%',
                              active: discount.mode == DiscountMode.pct,
                              onTap: () => ctrl.setDiscountMode(DiscountMode.pct),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: SizedBox(
                          height: 32,
                          child: TextField(
                            controller: _discountCtrl,
                            focusNode: widget.discountFocusNode,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                            ],
                            onChanged: (v) {
                              ctrl.setDiscountValue(double.tryParse(v) ?? 0);
                            },
                            style: PosTheme.numStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: '0',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(7),
                                borderSide: const BorderSide(
                                  color: PosColors.borderStrong,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(7),
                                borderSide: const BorderSide(
                                  color: PosColors.primary,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Tooltip(
                        message: 'Hapus diskon',
                        child: InkWell(
                          onTap: () {
                            _discountCtrl.clear();
                            ctrl.removeDiscount();
                          },
                          borderRadius: BorderRadius.circular(6),
                          child: const SizedBox(
                            width: 28,
                            height: 28,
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
                      const Text(
                        'Diskon',
                        style: TextStyle(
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

class _DiscModeBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _DiscModeBtn({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        color: active ? PosColors.primary : PosColors.surfaceSubtle,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
