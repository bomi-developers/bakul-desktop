import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/pos_models.dart';
import '../models/shortcut_config.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/cart_panel.dart';
import '../widgets/catalog_section.dart';
import '../widgets/connection_status_pill.dart';
import '../widgets/daily_report_page.dart';
import '../widgets/desktop_nav_rail.dart';
import '../widgets/modals/account_modal.dart';
import '../widgets/modals/cash_expense_modal.dart';
import '../widgets/modals/charge_adjustment_modal.dart';
import '../widgets/modals/customer_picker_modal.dart';
import '../widgets/modals/held_orders_modal.dart';
import '../widgets/modals/history_modal.dart';
import '../widgets/modals/kios_picker_modal.dart';
import '../widgets/modals/modal_shell.dart';
import '../widgets/modals/opname_modal.dart';
import '../widgets/modals/payment_modal.dart';
import '../widgets/modals/printer_settings_modal.dart';
import '../widgets/modals/product_form_modal.dart';
import '../widgets/modals/receipt_modal.dart';
import '../widgets/modals/return_cancel_modal.dart';
import '../widgets/modals/scanner_modal.dart';
import '../widgets/modals/session_expired_modal.dart';
import '../widgets/modals/shift_modal.dart';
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
import 'login_screen.dart';

class PosScreen extends StatefulWidget {
  final PosController? controller;
  final bool useDemoMode;

  const PosScreen({
    super.key,
    this.controller,
    this.useDemoMode = false,
  });

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  late final PosController _controller;
  late final bool _ownsController;
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final FocusNode _noteFocus = FocusNode();

  int _gridColumns = 5;
  bool _kiosDialogOpen = false;
  bool _shiftDialogOpen = false;
  bool _sessionDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ??
        (widget.useDemoMode ? PosController.demo() : PosController());
    _controller.addListener(_onControllerStateChanged);
    HardwareKeyboard.instance.addHandler(_handleGlobalKeyEvent);
    _checkModalGates();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKeyEvent);
    _controller.removeListener(_onControllerStateChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  void _onControllerStateChanged() {
    _checkModalGates();
  }

  void _checkModalGates() {
    if (!mounted) return;
    if (_controller.isAuthenticated &&
        _controller.needsKiosSelection &&
        !_kiosDialogOpen) {
      _kiosDialogOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) {
          _kiosDialogOpen = false;
          return;
        }
        await showPosModal<KiosLocation>(
          context: context,
          barrierDismissible: false,
          builder: (_) => KiosPickerModal(
            controller: _controller,
            mandatory: true,
          ),
        );
        _kiosDialogOpen = false;
      });
    }

    if (_controller.isAuthenticated &&
        !_controller.needsKiosSelection &&
        _controller.needsOpenShift &&
        !_shiftDialogOpen &&
        !_kiosDialogOpen) {
      _shiftDialogOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) {
          _shiftDialogOpen = false;
          return;
        }
        await showPosModal<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => ShiftModal(
            controller: _controller,
            mandatoryOpen: true,
          ),
        );
        _shiftDialogOpen = false;
      });
    }

    if (_controller.isAuthenticated &&
        _controller.sessionExpired &&
        !_sessionDialogOpen) {
      _sessionDialogOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) {
          _sessionDialogOpen = false;
          return;
        }
        await showPosModal<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => SessionExpiredModal(
            onRelogin: _controller.resolveSessionExpiredToLogin,
          ),
        );
        _sessionDialogOpen = false;
      });
    }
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
    if (!mounted || !_controller.isAuthenticated) return false;

    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final key = event.logicalKey;
    final hw = HardwareKeyboard.instance;
    final ctrlOrCmd = hw.isControlPressed || hw.isMetaPressed;
    final alt = hw.isAltPressed;
    final typing = _isEditingText;

    // 1. Global Page Switching (6 pages: Ctrl+1..6)
    if (_matchesAction(PosShortcutAction.navPos, event, hw, typing: typing)) {
      _controller.setPage(AppPage.pos);
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.navProducts,
      event,
      hw,
      typing: typing,
    )) {
      _controller.setPage(AppPage.products);
      return true;
    }
    if (_matchesAction(PosShortcutAction.navStock, event, hw, typing: typing)) {
      _controller.setPage(AppPage.stock);
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.navWarehouseRequests,
      event,
      hw,
      typing: typing,
    )) {
      _controller.setPage(AppPage.warehouseRequests);
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.navWarehouseStock,
      event,
      hw,
      typing: typing,
    )) {
      _controller.setPage(AppPage.warehouseStock);
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.navDailyReport,
      event,
      hw,
      typing: typing,
    )) {
      _controller.setPage(AppPage.dailyReport);
      return true;
    }

    // 2. Global Shortcuts Modal (F12) & Account / Kios
    if (_matchesAction(
      PosShortcutAction.openShortcuts,
      event,
      hw,
      typing: typing,
    )) {
      _openShortcutsModal();
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.openKiosPicker,
      event,
      hw,
      typing: typing,
    )) {
      if (_controller.canSwitchKios) {
        _openKiosPickerModal();
      } else {
        _controller.showToast(
          _controller.isUnassignedLocation
              ? _controller.unassignedLocationMessage
              : 'Kios terkunci sesuai penempatan akun Anda',
        );
      }
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.openAccount,
      event,
      hw,
      typing: typing,
    )) {
      _openAccountModal();
      return true;
    }

    if (_controller.currentPage != AppPage.pos) return false;

    // 3. Escape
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

    if (_searchFocus.hasFocus && key == LogicalKeyboardKey.arrowDown) {
      FocusManager.instance.primaryFocus?.unfocus();
      return true;
    }

    // 4. POS Shortcuts
    if (_matchesAction(
          PosShortcutAction.focusSearch,
          event,
          hw,
          typing: typing,
        ) ||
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
      PosShortcutAction.focusCustomer,
      event,
      hw,
      typing: typing,
    )) {
      _openCustomerPickerModal();
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.removeDiscount,
      event,
      hw,
      typing: typing,
    )) {
      _controller.removeDiscount();
      _controller.showToast('Diskon dihapus');
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.focusDiscount,
      event,
      hw,
      typing: typing,
    )) {
      _openDiscountModal();
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.holdOrder,
      event,
      hw,
      typing: typing,
    )) {
      _controller.holdCurrentOrder();
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.openHeldOrders,
      event,
      hw,
      typing: typing,
    )) {
      _openHeldOrdersModal();
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.openHistory,
      event,
      hw,
      typing: typing,
    )) {
      _openHistoryModal();
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.openScanner,
      event,
      hw,
      typing: typing,
    )) {
      _openScannerModal();
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.clearCart,
      event,
      hw,
      typing: typing,
    )) {
      _confirmClearCart();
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
      PosShortcutAction.catBuahUmbi,
      event,
      hw,
      typing: typing,
    )) {
      _controller.setCategory('buah-umbi');
      return true;
    }
    if (_matchesAction(PosShortcutAction.catLauk, event, hw, typing: typing)) {
      _controller.setCategory('lauk');
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.catSembako,
      event,
      hw,
      typing: typing,
    )) {
      _controller.setCategory('sembako');
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.catMinuman,
      event,
      hw,
      typing: typing,
    )) {
      _controller.setCategory('minuman');
      return true;
    }

    // Filters
    if (_matchesAction(
      PosShortcutAction.toggleWeightedOnly,
      event,
      hw,
      typing: typing,
    )) {
      _controller.setWeightedOnly(!_controller.weightedOnly);
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.resetFilters,
      event,
      hw,
      typing: typing,
    )) {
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
      PosShortcutAction.editCartWeight,
      event,
      hw,
      typing: typing,
    )) {
      final ci = _controller.selectedCartItem;
      if (ci != null && ci.isWeighted) {
        final prod = _controller.findProduct(ci.productId);
        if (prod != null) _openWeightModal(prod, editingExisting: true);
      }
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.increaseQty,
      event,
      hw,
      typing: typing,
    )) {
      _controller.stepSelectedCartItem(1);
      return true;
    }
    if (_matchesAction(
      PosShortcutAction.decreaseQty,
      event,
      hw,
      typing: typing,
    )) {
      _controller.stepSelectedCartItem(-1);
      return true;
    }
    if (_matchesAction(
          PosShortcutAction.removeCartItem,
          event,
          hw,
          typing: typing,
        ) ||
        (ctrlOrCmd &&
            !alt &&
            !typing &&
            key == LogicalKeyboardKey.backspace)) {
      _controller.removeSelectedCartItem();
      return true;
    }

    if (typing) return false;

    // Catalog Grid Navigation (Arrow Keys)
    if (!ctrlOrCmd && !alt && key == LogicalKeyboardKey.arrowRight) {
      _controller.moveCatalogSelection(1);
      return true;
    }
    if (!ctrlOrCmd && !alt && key == LogicalKeyboardKey.arrowLeft) {
      _controller.moveCatalogSelection(-1);
      return true;
    }
    if (!ctrlOrCmd && !alt && key == LogicalKeyboardKey.arrowDown) {
      _controller.moveCatalogSelection(_gridColumns);
      return true;
    }
    if (!ctrlOrCmd && !alt && key == LogicalKeyboardKey.arrowUp) {
      _controller.moveCatalogSelection(-_gridColumns);
      return true;
    }

    // Add selected product
    if (_matchesAction(
      PosShortcutAction.addSelectedProduct,
      event,
      hw,
      typing: false,
    )) {
      final prod = _controller.selectedCatalogProduct;
      if (prod != null) {
        _controller.addProductToCart(prod);
      }
      return true;
    }

    // Open weight modal for selected product
    if (_matchesAction(
      PosShortcutAction.weightSelectedProduct,
      event,
      hw,
      typing: false,
    )) {
      final prod = _controller.selectedCatalogProduct;
      if (prod != null) {
        if (prod.isWeighted) {
          _openWeightModal(prod, editingExisting: false);
        } else {
          _controller.showToast('"${prod.name}" adalah produk satuan');
        }
      }
      return true;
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
    final code = rawValue.trim();
    if (code.isEmpty) return;

    final matched = _controller.parseAndFindBarcode(code);
    if (matched != null) {
      _controller.processBarcodeScan(
        code,
        onUnknownBarcodeRegister: _controller.isAdmin
            ? (unknown) => _openProductModal(prefillBarcode: unknown)
            : null,
      );
      _searchCtrl.clear();
      _controller.setSearchQuery('');
      _searchFocus.requestFocus();
      return;
    }

    if (RegExp(r'^\d{5,}$').hasMatch(code)) {
      _controller.processBarcodeScan(
        code,
        onUnknownBarcodeRegister: _controller.isAdmin
            ? (unknown) => _openProductModal(prefillBarcode: unknown)
            : null,
      );
      _searchCtrl.clear();
      _controller.setSearchQuery('');
      _searchFocus.requestFocus();
      return;
    }

    final filtered = _controller.filteredProducts;
    if (filtered.length == 1) {
      _controller.addProductToCart(filtered.first);
      _searchCtrl.clear();
      _controller.setSearchQuery('');
      _searchFocus.requestFocus();
    }
  }

  Future<void> _openWeightModal(
    Product product, {
    required bool editingExisting,
  }) async {
    if ((product.stock * 1000).round() <= 0) {
      _controller.showToast(
        'Stok "${product.name}" habis di kios ini',
        isError: true,
      );
      return;
    }
    final existing = _controller.findCartItem(product.id);
    final maxAllowedKg = editingExisting
        ? product.stock
        : (product.stock - (existing?.qty ?? 0)).clamp(0.0, product.stock);
    final initialKg = editingExisting
        ? (existing?.qty ?? 0.5)
        : (maxAllowedKg > 0 && maxAllowedKg < 0.5 ? maxAllowedKg : 0.5);
    final result = await showPosModal<WeightSelectionResult>(
      context: context,
      builder: (_) => WeightModal(
        product: product,
        initialKg: initialKg,
        maxAllowedKg: maxAllowedKg,
      ),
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
    final trx = await showPosModal<TransactionRecord?>(
      context: context,
      builder: (_) => PaymentModal(
        controller: _controller,
        onSubmit: (result) => _controller.completeSaleAsync(
          method: result.method,
          paidAmount: result.paidAmount,
          transferReference: result.transferRef,
        ),
      ),
    );
    if (trx != null && mounted) {
      _openReceiptModal(trx);
    }
  }

  void _openReceiptModal(TransactionRecord trx) {
    final resolvedInitial = _controller.resolveLatestTransaction(trx);
    final canAct = !resolvedInitial.isUnsynced &&
        !resolvedInitial.isCancelled &&
        resolvedInitial.serverId != null &&
        (_controller.canReturnSale || _controller.canCancelSale);

    showPosModal<void>(
      context: context,
      builder: (ctx) => ReceiptModal(
        transaction: resolvedInitial,
        controller: _controller,
        printerSettings: _controller.printerSettings,
        onSimulatePrint: () async {
          final latest = _controller.resolveLatestTransaction(resolvedInitial);
          await _controller.printReceiptAsync(latest);
        },
        onOpenPrinterSettings: _openPrinterSettingsModal,
        onReturnOrCancel: canAct
            ? () {
                Navigator.of(ctx).pop();
                _openReturnCancelModal(
                  _controller.resolveLatestTransaction(resolvedInitial),
                );
              }
            : null,
      ),
    );
  }

  void _openPrinterSettingsModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => PrinterSettingsModal(controller: _controller),
    );
  }

  Future<void> _openReturnCancelModal(TransactionRecord trx) async {
    final detailed = await _controller.loadTransactionDetail(trx);
    if (!mounted) return;
    final updated = await showPosModal<TransactionRecord>(
      context: context,
      builder: (_) => ReturnCancelModal(
        controller: _controller,
        transaction: detailed,
      ),
    );
    if (updated != null && mounted) {
      _openReceiptModal(updated);
    }
  }

  void _openShiftModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => ShiftModal(controller: _controller),
    );
  }

  void _openCashExpenseModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => CashExpenseModal(controller: _controller),
    );
  }

  void _openOpnameModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => OpnameModal(controller: _controller),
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

  void _openScannerModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => ScannerModal(
        controller: _controller,
        onSimulateScan: (code) => _controller.processBarcodeScan(
          code,
          onUnknownBarcodeRegister: _controller.isAdmin
              ? (unknown) => _openProductModal(prefillBarcode: unknown)
              : null,
        ),
      ),
    );
  }

  void _openProductModal({Product? editProduct, String prefillBarcode = ''}) {
    if (!_controller.isAdmin) return;
    showPosModal<void>(
      context: context,
      builder: (_) => ProductFormModal(
        controller: _controller,
        editProduct: editProduct,
        prefillBarcode: prefillBarcode,
      ),
    );
  }

  void _openShortcutsModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => ShortcutsModal(controller: _controller),
    );
  }

  void _openDiscountModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => ChargeAdjustmentModal(
        controller: _controller,
        initialTab: ChargeTab.discount,
      ),
    );
  }

  void _openCustomerPickerModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => CustomerPickerModal(controller: _controller),
    );
  }

  void _openKiosPickerModal() {
    if (!_controller.canSwitchKios) {
      _controller.showToast(
        _controller.isUnassignedLocation
            ? _controller.unassignedLocationMessage
            : 'Kios terkunci sesuai penempatan akun Anda',
      );
      return;
    }
    showPosModal<void>(
      context: context,
      builder: (_) => KiosPickerModal(controller: _controller),
    );
  }

  void _openAccountModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => AccountModal(
        controller: _controller,
        onChangeKios: _openKiosPickerModal,
      ),
    );
  }

  void _openConnectionStatusModal() {
    showPosModal<void>(
      context: context,
      builder: (_) => ConnectionStatusModal(controller: _controller),
    );
  }

  void _openStockAdjustModal(
    Product product, {
    StockMutationType initialType = StockMutationType.restock,
  }) {
    if (!_controller.isAdmin) return;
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
              PosDangerBtn(
                key: const ValueKey('btn_confirm_clear_cart'),
                label: 'Kosongkan (Enter)',
                icon: Icons.delete_outline_rounded,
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
                  onEditProduct: _controller.isAdmin
                      ? (product) => _openProductModal(editProduct: product)
                      : null,
                  onGridColumnsChanged: (cols) => _gridColumns = cols,
                ),
              ),
            ),
            RepaintBoundary(
              child: CartPanel(
                controller: _controller,
                noteFocusNode: _noteFocus,
                onOpenCustomerPicker: _openCustomerPickerModal,
                onOpenDiscountModal: _openDiscountModal,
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
            onOpenOpname: _controller.canOpname ? _openOpnameModal : null,
            onRequestFromWarehouse: (product) =>
                _openWarehouseRequestModal(preselectedProduct: product),
            onOpenCriticalRequest: () =>
                _openWarehouseRequestModal(prefillCritical: true),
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
            onViewReceipt: (trx) async {
              final detailed = await _controller.loadTransactionDetail(trx);
              if (mounted) _openReceiptModal(detailed);
            },
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          // Auth Gate: Show Login Screen when unauthenticated
          if (!_controller.isAuthenticated) {
            return Stack(
              children: [
                LoginScreen(controller: _controller),
                ToastOverlay(
                  toasts: _controller.toasts,
                  onDismiss: _controller.dismissToast,
                ),
              ],
            );
          }

          final isOffline = _controller.isOffline;
          final pendingCount = _controller.pendingTransactionCount;
          final failedCount = _controller.failedTransactionCount;

          return Scaffold(
            backgroundColor: PosColors.chrome,
            body: Stack(
              children: [
                Column(
                  children: [
                    // Seamless Top Frame Header (Kios Pill + Account Pill + Connection Status)
                    RepaintBoundary(
                      child: PosTopBar(
                        controller: _controller,
                        onOpenKiosPicker: _openKiosPickerModal,
                        onOpenAccount: _openAccountModal,
                        onOpenConnectionStatus: _openConnectionStatusModal,
                        onOpenScanner: _openScannerModal,
                        onOpenHeldOrders: _openHeldOrdersModal,
                        onOpenHistory: _openHistoryModal,
                        onOpenShift: _openShiftModal,
                        onOpenCashExpense: _openCashExpenseModal,
                        onOpenAddProduct:
                            _controller.isAdmin ? () => _openProductModal() : null,
                      ),
                    ),

                    // Seamless Left Icon Rail (4 Cashier Kios pages) + Rounded Workspace Sheet
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          RepaintBoundary(
                            child: DesktopNavRail(
                              currentPage: _controller.currentPage,
                              lowStockCount: _controller.lowStockAlertCount,
                              activeRequestCount:
                                  _controller.activeWarehouseRequestCount,
                              cashierName: _controller.cashierName,
                              currentRole: _controller.currentRole,
                              shortcutsKeyLabel: _controller.shortcutLabel(
                                PosShortcutAction.openShortcuts,
                              ),
                              onSelectPage: _controller.setPage,
                              onOpenScanner: _openScannerModal,
                              onOpenPrinterSettings: _openPrinterSettingsModal,
                              onOpenShortcuts: _openShortcutsModal,
                              onOpenAccount: _openAccountModal,
                            ),
                          ),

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
                                  // Top Sync Progress Bar (when loading/refreshing)
                                  if (_controller.isSyncing)
                                    const LinearProgressIndicator(
                                      minHeight: 2.5,
                                      backgroundColor: PosColors.primarySoft,
                                      color: PosColors.primary,
                                    ),

                                  // Unassigned Bound Location Banner (mirrors backend AppLayout.vue)
                                  if (_controller.isUnassignedLocation)
                                    Container(
                                      key: const ValueKey(
                                        'banner_unassigned_location',
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 9,
                                      ),
                                      decoration: const BoxDecoration(
                                        color: PosColors.amberSoft,
                                        border: Border(
                                          bottom: BorderSide(
                                            color: PosColors.amberBorder,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.location_off_outlined,
                                            size: 16,
                                            color: PosColors.amber,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              _controller
                                                  .unassignedLocationMessage,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: PosColors.amber,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          MouseRegion(
                                            cursor: SystemMouseCursors.click,
                                            child: GestureDetector(
                                              onTap: () => _controller
                                                  .refreshUserProfile(),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: PosColors.amber,
                                                  borderRadius:
                                                      BorderRadius.circular(7),
                                                ),
                                                child: const Text(
                                                  'Muat Ulang Akun',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                  // Offline-First Queue Banner
                                  if (isOffline || failedCount > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isOffline
                                            ? PosColors.amberSoft
                                            : PosColors.dangerSoft,
                                        border: Border(
                                          bottom: BorderSide(
                                            color: isOffline
                                                ? PosColors.amberBorder
                                                : PosColors.dangerBorder,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            isOffline
                                                ? Icons.cloud_off_rounded
                                                : Icons.sync_problem_rounded,
                                            size: 16,
                                            color: isOffline
                                                ? PosColors.amber
                                                : PosColors.danger,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              isOffline
                                                  ? (pendingCount > 0
                                                      ? 'Mode Offline — transaksi tetap diproses & disimpan lokal ($pendingCount antrean menunggu internet).'
                                                      : 'Mode Offline — memakai cache master lokal. Transaksi baru akan disimpan lokal dan dikirim otomatis saat internet aktif.')
                                                  : '$failedCount transaksi offline gagal disinkronkan — klik Detail Antrean untuk meninjau.',
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: isOffline
                                                    ? PosColors.amber
                                                    : PosColors.danger,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          MouseRegion(
                                            cursor: SystemMouseCursors.click,
                                            child: GestureDetector(
                                              onTap: isOffline
                                                  ? () => _controller
                                                      .simulateRefresh(
                                                      label:
                                                          'Sinkronisasi & cek koneksi selesai',
                                                    )
                                                  : _openConnectionStatusModal,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isOffline
                                                      ? PosColors.amber
                                                      : PosColors.danger,
                                                  borderRadius:
                                                      BorderRadius.circular(7),
                                                ),
                                                child: Text(
                                                  isOffline
                                                      ? 'Sinkronkan Ulang'
                                                      : 'Detail Antrean',
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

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
            ),
          );
        },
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
