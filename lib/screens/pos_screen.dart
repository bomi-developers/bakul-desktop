import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/pos_models.dart';
import '../models/shortcut_config.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/cart_panel.dart';
import '../widgets/catalog_section.dart';
import '../widgets/daily_report_page.dart';
import '../widgets/desktop_nav_rail.dart';
import '../widgets/modals/charge_adjustment_modal.dart';
import '../widgets/modals/held_orders_modal.dart';
import '../widgets/modals/history_modal.dart';
import '../widgets/modals/modal_shell.dart';
import '../widgets/modals/payment_modal.dart';
import '../widgets/modals/product_form_modal.dart';
import '../widgets/modals/receipt_modal.dart';
import '../widgets/modals/scanner_modal.dart';
import '../widgets/modals/shortcuts_modal.dart';
import '../widgets/modals/stock_adjust_modal.dart';
import '../widgets/modals/warehouse_request_modal.dart';
import '../widgets/modals/weight_modal.dart';
import '../widgets/pos_topbar.dart';
import '../widgets/products_page.dart';
import '../widgets/stock_page.dart';
import '../widgets/toast_overlay.dart';
import '../widgets/warehouse_requests_page.dart';
import '../widgets/warehouse_stock_page.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final PosController _controller = PosController();
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final FocusNode _customerFocus = FocusNode();

  int _gridColumns = 5;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleGlobalKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKeyEvent);
    _controller.dispose();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _customerFocus.dispose();
    super.dispose();
  }

  bool get _isEditingText {
    final focus = FocusManager.instance.primaryFocus;
    return focus?.context?.widget is EditableText;
  }

  bool _matchesAction(
    PosShortcutAction action,
    KeyEvent event,
    HardwareKeyboard hw, {
    required bool typing,
  }) {
    final combo = _controller.shortcutFor(action);
    if (typing && !combo.worksWhileTyping) return false;
    return combo.matches(event, hw);
  }

  bool _handleGlobalKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (!mounted) return false;

    // Only intercept when PosScreen is the top active route (no modal open)
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final key = event.logicalKey;
    final hw = HardwareKeyboard.instance;
    final ctrlOrCmd = hw.isControlPressed || hw.isMetaPressed;
    final alt = hw.isAltPressed;
    final typing = _isEditingText;

    // 1. Global Page Switching (customizable, defaults Ctrl+1..6)
    if (_matchesAction(PosShortcutAction.navPos, event, hw, typing: typing)) {
      _controller.setPage(AppPage.pos);
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.navProducts, event, hw, typing: typing)) {
      _controller.setPage(AppPage.products);
      return true;
    }
    if (_matchesAction(PosShortcutAction.navStock, event, hw, typing: typing)) {
      _controller.setPage(AppPage.stock);
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.navWarehouseRequests, event, hw, typing: typing)) {
      _controller.setPage(AppPage.warehouseRequests);
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.navWarehouseStock, event, hw, typing: typing)) {
      _controller.setPage(AppPage.warehouseStock);
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.navDailyReport, event, hw, typing: typing)) {
      _controller.setPage(AppPage.dailyReport);
      return true;
    }

    // 2. Global Shortcuts Customizer Modal (default F12)
    if (_matchesAction(
        PosShortcutAction.openShortcuts, event, hw, typing: typing)) {
      _openShortcutsModal();
      return true;
    }

    // Only POS-specific cashier shortcuts below
    if (_controller.currentPage != AppPage.pos) return false;

    // 3. Escape: clear search or release input focus cleanly
    if (key == LogicalKeyboardKey.escape) {
      if (_searchFocus.hasFocus && _searchCtrl.text.isNotEmpty) {
        _searchCtrl.clear();
        _controller.setSearchQuery('');
        return true;
      }
      if (typing) {
        FocusManager.instance.primaryFocus?.unfocus();
        return true;
      }
      return false;
    }

    // 4. From inside Search input: ArrowDown jumps cleanly to product grid
    if (_searchFocus.hasFocus && key == LogicalKeyboardKey.arrowDown) {
      FocusManager.instance.primaryFocus?.unfocus();
      return true;
    }

    // 5. Dynamic Customizable POS Shortcuts
    if (_matchesAction(
            PosShortcutAction.focusSearch, event, hw, typing: typing) ||
        (ctrlOrCmd && !alt && key == LogicalKeyboardKey.keyF) ||
        (!typing && !ctrlOrCmd && !alt && key == LogicalKeyboardKey.slash)) {
      _focusSearch();
      return true;
    }
    if (_matchesAction(PosShortcutAction.checkout, event, hw, typing: typing)) {
      if (_controller.cart.isNotEmpty) {
        _openPaymentModal();
      } else {
        _controller.showToast('Keranjang masih kosong, pilih produk dulu');
      }
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.focusCustomer, event, hw, typing: typing)) {
      _customerFocus.requestFocus();
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.removeDiscount, event, hw, typing: typing)) {
      _controller.removeDiscount();
      _controller.showToast('Diskon dihapus');
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.focusDiscount, event, hw, typing: typing)) {
      _openChargeModal(ChargeTab.discount);
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.toggleDiscountMode, event, hw, typing: typing)) {
      _openChargeModal(ChargeTab.tax);
      return true;
    }
    if (_matchesAction(PosShortcutAction.holdOrder, event, hw, typing: typing)) {
      _controller.holdCurrentOrder();
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.openHeldOrders, event, hw, typing: typing)) {
      _openHeldOrdersModal();
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.openHistory, event, hw, typing: typing)) {
      _openHistoryModal();
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.openAddProduct, event, hw, typing: typing)) {
      _openProductModal();
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.openScanner, event, hw, typing: typing)) {
      _openScannerModal();
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.toggleShift, event, hw, typing: typing)) {
      _controller.toggleShift();
      return true;
    }
    if (_matchesAction(PosShortcutAction.clearCart, event, hw, typing: typing)) {
      _confirmClearCart();
      return true;
    }

    // Payment methods
    if (_matchesAction(PosShortcutAction.payTunai, event, hw, typing: typing)) {
      _controller.setPaymentMethod(PaymentMethod.tunai);
      _controller.showToast('Metode bayar: Tunai');
      return true;
    }
    if (_matchesAction(PosShortcutAction.payQris, event, hw, typing: typing)) {
      _controller.setPaymentMethod(PaymentMethod.qris);
      _controller.showToast('Metode bayar: QRIS');
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.payTransfer, event, hw, typing: typing)) {
      _controller.setPaymentMethod(PaymentMethod.transfer);
      _controller.showToast('Metode bayar: Transfer');
      return true;
    }

    // Categories
    if (_matchesAction(PosShortcutAction.catAll, event, hw, typing: typing)) {
      _controller.setCategory('all');
      return true;
    }
    if (_matchesAction(PosShortcutAction.catSayur, event, hw, typing: typing)) {
      _controller.setCategory('sayur');
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.catBuahUmbi, event, hw, typing: typing)) {
      _controller.setCategory('buah-umbi');
      return true;
    }
    if (_matchesAction(PosShortcutAction.catLauk, event, hw, typing: typing)) {
      _controller.setCategory('lauk');
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.catSembako, event, hw, typing: typing)) {
      _controller.setCategory('sembako');
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.catMinuman, event, hw, typing: typing)) {
      _controller.setCategory('minuman');
      return true;
    }

    // Filters
    if (_matchesAction(
        PosShortcutAction.toggleWeightedOnly, event, hw, typing: typing)) {
      _controller.setWeightedOnly(!_controller.weightedOnly);
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.resetFilters, event, hw, typing: typing)) {
      _searchCtrl.clear();
      _controller.resetFilters();
      _controller.showToast('Filter & pencarian direset');
      return true;
    }

    // Cart selection (Alt + Up/Down) & cart item actions
    if (alt && !ctrlOrCmd && key == LogicalKeyboardKey.arrowUp) {
      _controller.moveCartSelection(-1);
      return true;
    }
    if (alt && !ctrlOrCmd && key == LogicalKeyboardKey.arrowDown) {
      _controller.moveCartSelection(1);
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.editCartWeight, event, hw, typing: typing)) {
      final ci = _controller.selectedCartItem;
      if (ci != null && ci.isWeighted) {
        final prod = _controller.findProduct(ci.productId);
        if (prod != null) _openWeightModal(prod, editingExisting: true);
      }
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.increaseQty, event, hw, typing: typing)) {
      _controller.stepSelectedCartItem(1);
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.decreaseQty, event, hw, typing: typing)) {
      _controller.stepSelectedCartItem(-1);
      return true;
    }
    if (_matchesAction(
            PosShortcutAction.removeCartItem, event, hw, typing: typing) ||
        (ctrlOrCmd &&
            !alt &&
            !typing &&
            key == LogicalKeyboardKey.backspace)) {
      _controller.removeSelectedCartItem();
      return true;
    }

    // Selected Catalog Product actions
    if (_matchesAction(
            PosShortcutAction.addSelectedProduct, event, hw, typing: typing) ||
        (!typing && !ctrlOrCmd && !alt && key == LogicalKeyboardKey.space)) {
      final prod = _controller.selectedCatalogProduct;
      if (prod != null) {
        _controller.addProductToCart(prod);
      }
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.weightSelectedProduct, event, hw, typing: typing)) {
      final prod = _controller.selectedCatalogProduct;
      if (prod != null && prod.isWeighted) {
        _openWeightModal(prod, editingExisting: false);
      } else if (prod != null) {
        _controller.showToast(
          '${prod.name} adalah produk satuan (bukan timbangan)',
        );
      }
      return true;
    }
    if (_matchesAction(
        PosShortcutAction.editSelectedProduct, event, hw, typing: typing)) {
      final prod = _controller.selectedCatalogProduct;
      if (prod != null) _openProductModal(editProduct: prod);
      return true;
    }

    // Product Grid Arrow Navigation (when not typing)
    if (!typing && !ctrlOrCmd && !alt) {
      if (key == LogicalKeyboardKey.arrowRight) {
        _controller.moveCatalogSelection(1);
        return true;
      }
      if (key == LogicalKeyboardKey.arrowLeft) {
        _controller.moveCatalogSelection(-1);
        return true;
      }
      if (key == LogicalKeyboardKey.arrowDown) {
        _controller.moveCatalogSelection(_gridColumns);
        return true;
      }
      if (key == LogicalKeyboardKey.arrowUp) {
        _controller.moveCatalogSelection(-_gridColumns);
        return true;
      }
    }

    return false;
  }

  void _focusSearch() {
    _searchFocus.requestFocus();
    _searchCtrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _searchCtrl.text.length,
    );
  }

  void _handleSearchSubmitted(String rawValue) {
    final q = rawValue.trim();
    if (q.isEmpty) return;

    final match = _controller.parseAndFindBarcode(q);
    if (match != null) {
      _controller.processBarcodeScan(
        q,
        onUnknownBarcodeRegister: _openAddProductWithBarcode,
      );
      _searchCtrl.clear();
      _controller.setSearchQuery('');
      return;
    }

    final filtered = _controller.filteredProducts;
    if (filtered.length == 1) {
      _controller.addProductToCart(filtered.first, fromScan: true);
      _searchCtrl.clear();
      _controller.setSearchQuery('');
      return;
    }

    if (RegExp(r'^\d{6,}$').hasMatch(q)) {
      _controller.processBarcodeScan(
        q,
        onUnknownBarcodeRegister: _openAddProductWithBarcode,
      );
      _searchCtrl.clear();
      _controller.setSearchQuery('');
    }
  }

  Future<void> _openWeightModal(
    Product product, {
    required bool editingExisting,
  }) async {
    final existing = _controller.findCartItem(product.id);
    final initialKg = editingExisting && existing != null ? existing.qty : 0.5;

    final result = await showPosModal<WeightSelectionResult>(
      context: context,
      builder: (_) => WeightModal(product: product, initialKg: initialKg),
    );

    if (result != null) {
      _controller.setWeightedCartItem(
        product: product,
        kg: result.kg,
        subtotal: result.subtotal,
        editingExisting: editingExisting,
      );
    }
  }

  Future<void> _openPaymentModal() async {
    if (_controller.cart.isEmpty) return;

    final result = await showPosModal<PaymentResult>(
      context: context,
      builder: (_) => PaymentModal(controller: _controller),
    );

    if (result != null) {
      final trx = _controller.completeSale(
        paidAmount: result.paidAmount,
        transferReference: result.transferRef,
      );
      if (trx != null && mounted) {
        _openReceiptModal(trx);
      }
    }
  }

  void _openReceiptModal(TransactionRecord trx) {
    showPosModal<void>(
      context: context,
      builder: (ctx) => ReceiptModal(
        transaction: trx,
        onSimulatePrint: () {
          _controller.showToast(
            'Simulasi cetak struk ${trx.id} dikirim ke printer thermal',
          );
        },
      ),
    );
  }

  void _openHistoryModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => HistoryModal(
        controller: _controller,
        onViewReceipt: _openReceiptModal,
      ),
    );
  }

  void _openHeldOrdersModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => HeldOrdersModal(controller: _controller),
    );
  }

  void _openProductModal({Product? editProduct, String prefillBarcode = ''}) {
    showPosModal<void>(
      context: context,
      builder: (_) => ProductFormModal(
        controller: _controller,
        editProduct: editProduct,
        prefillBarcode: prefillBarcode,
      ),
    );
  }

  void _openStockAdjustModal(
    Product product, {
    StockMutationType initialType = StockMutationType.restock,
  }) {
    showPosModal<void>(
      context: context,
      builder: (_) => StockAdjustModal(
        controller: _controller,
        product: product,
        initialType: initialType,
      ),
    );
  }

  void _openWarehouseRequestModal({
    Product? preselectedProduct,
    bool prefillCritical = false,
  }) {
    showPosModal<void>(
      context: context,
      builder: (_) => WarehouseRequestModal(
        controller: _controller,
        preselectedProduct: preselectedProduct,
        prefillCritical: prefillCritical,
      ),
    );
  }

  void _openAddProductWithBarcode(String code) {
    _openProductModal(prefillBarcode: code);
  }

  void _openScannerModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => ScannerModal(
        controller: _controller,
        onSimulateScan: (code) {
          _controller.processBarcodeScan(
            code,
            onUnknownBarcodeRegister: _openAddProductWithBarcode,
          );
        },
      ),
    );
  }

  void _openShortcutsModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => ShortcutsModal(controller: _controller),
    );
  }

  void _openChargeModal(ChargeTab initialTab) {
    showPosModal<void>(
      context: context,
      builder: (_) => ChargeAdjustmentModal(
        controller: _controller,
        initialTab: initialTab,
      ),
    );
  }

  Future<void> _confirmClearCart() async {
    if (_controller.cart.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.enter): () =>
              Navigator.of(ctx).pop(true),
        },
        child: Focus(
          autofocus: true,
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text(
              'Kosongkan Keranjang?',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            content: const Text(
              'Semua barang di keranjang saat ini akan dihapus.',
              style: TextStyle(fontSize: 13.5, color: PosColors.textSecondary),
            ),
            actions: [
              PosGhostBtn(
                label: 'Batal (Esc)',
                onTap: () => Navigator.of(ctx).pop(false),
              ),
              PosPrimaryBtn(
                label: 'Kosongkan (Enter)',
                onTap: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true) {
      _controller.resetCurrentCart(silent: false);
    }
  }

  Widget _buildActiveWorkspace() {
    switch (_controller.currentPage) {
      case AppPage.pos:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: RepaintBoundary(
                child: CatalogSection(
                  controller: _controller,
                  searchController: _searchCtrl,
                  searchFocusNode: _searchFocus,
                  onSearchSubmitted: _handleSearchSubmitted,
                  onProductTap: (product) =>
                      _controller.addProductToCart(product),
                  onOpenWeightModal: (product) =>
                      _openWeightModal(product, editingExisting: false),
                  onEditProduct: (product) =>
                      _openProductModal(editProduct: product),
                  onGridColumnsChanged: (cols) => _gridColumns = cols,
                ),
              ),
            ),
            RepaintBoundary(
              child: CartPanel(
                controller: _controller,
                customerFocusNode: _customerFocus,
                onOpenChargeModal: _openChargeModal,
                onEditWeight: (cartItem) {
                  final product = _controller.findProduct(cartItem.productId);
                  if (product != null) {
                    _openWeightModal(product, editingExisting: true);
                  }
                },
                onCheckout: _openPaymentModal,
                onClearCartRequested: _confirmClearCart,
              ),
            ),
          ],
        );

      case AppPage.products:
        return RepaintBoundary(
          child: ProductsPage(
            controller: _controller,
            onAddProduct: () => _openProductModal(),
            onEditProduct: (product) => _openProductModal(editProduct: product),
            onAdjustStock: (product) => _openStockAdjustModal(product),
          ),
        );

      case AppPage.stock:
        return RepaintBoundary(
          child: StockPage(
            controller: _controller,
            onOpenAdjustStock: (product, initialType) => _openStockAdjustModal(
              product,
              initialType: initialType,
            ),
          ),
        );

      case AppPage.warehouseRequests:
        return RepaintBoundary(
          child: WarehouseRequestsPage(
            controller: _controller,
            onCreateRequest: () => _openWarehouseRequestModal(),
            onCreateCriticalRequest: () =>
                _openWarehouseRequestModal(prefillCritical: true),
          ),
        );

      case AppPage.warehouseStock:
        return RepaintBoundary(
          child: WarehouseStockPage(
            controller: _controller,
            onRequestToStore: (product) =>
                _openWarehouseRequestModal(preselectedProduct: product),
          ),
        );

      case AppPage.dailyReport:
        return RepaintBoundary(
          child: DailyReportPage(
            controller: _controller,
            onViewReceipt: _openReceiptModal,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PosColors.chrome,
      body: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Stack(
              children: [
                Column(
                  children: [
                    // Seamless WhatsApp-style Top Frame Header
                    RepaintBoundary(
                      child: PosTopBar(
                        controller: _controller,
                        onOpenScanner: _openScannerModal,
                        onOpenHeldOrders: _openHeldOrdersModal,
                        onOpenHistory: _openHistoryModal,
                        onOpenAddProduct: () => _openProductModal(),
                      ),
                    ),

                    // Seamless Left Icon Rail + Rounded Content Workspace Sheet
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Icon-Only Left Sidebar Rail
                          RepaintBoundary(
                            child: DesktopNavRail(
                              currentPage: _controller.currentPage,
                              lowStockCount: _controller.lowStockAlertCount,
                              activeRequestCount:
                                  _controller.activeWarehouseRequestCount,
                              cashierName: _controller.cashierName,
                              activeShift: _controller.activeShift,
                              shortcutsKeyLabel: _controller
                                  .shortcutLabel(PosShortcutAction.openShortcuts),
                              onSelectPage: _controller.setPage,
                              onOpenScanner: _openScannerModal,
                              onOpenShortcuts: _openShortcutsModal,
                              onToggleShift: _controller.toggleShift,
                            ),
                          ),

                          // Rounded Main Content Surface (WhatsApp Desktop style)
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: PosColors.bg,
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(16),
                                ),
                                border: Border.all(
                                  color: PosColors.borderStrong,
                                  width: 1,
                                ),
                              ),
                              clipBehavior: Clip.hardEdge,
                              child: Column(
                                children: [
                                  Expanded(child: _buildActiveWorkspace()),
                                  _PosStatusFooter(
                                    shortcutKeyLabel: _controller.shortcutLabel(
                                      PosShortcutAction.openShortcuts,
                                    ),
                                    onOpenShortcuts: _openShortcutsModal,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Bottom-Center Toast Notification Overlay
                ToastOverlay(
                  toasts: _controller.toasts,
                  onDismiss: _controller.dismissToast,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PosStatusFooter extends StatelessWidget {
  final String shortcutKeyLabel;
  final VoidCallback onOpenShortcuts;

  const _PosStatusFooter({
    required this.shortcutKeyLabel,
    required this.onOpenShortcuts,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        color: PosColors.surfaceSubtle,
        border: Border(
          top: BorderSide(color: PosColors.border, width: 1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text.rich(
                TextSpan(
                  text: 'Powered By ',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: PosColors.textMuted,
                  ),
                  children: [
                    TextSpan(
                      text: 'BomiDev',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: PosColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: onOpenShortcuts,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: PosColors.surface,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: PosColors.border),
                    ),
                    child: Text(
                      '$shortcutKeyLabel: Pintasan Keyboard',
                      style: PosTheme.monoStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: PosColors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Text(
            'Build Version 1.0.0',
            style: PosTheme.monoStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: PosColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
