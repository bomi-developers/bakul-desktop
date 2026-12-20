import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/cart_panel.dart';
import '../widgets/catalog_section.dart';
import '../widgets/desktop_nav_rail.dart';
import '../widgets/modals/held_orders_modal.dart';
import '../widgets/modals/history_modal.dart';
import '../widgets/modals/modal_shell.dart';
import '../widgets/modals/payment_modal.dart';
import '../widgets/modals/product_form_modal.dart';
import '../widgets/modals/receipt_modal.dart';
import '../widgets/modals/scanner_modal.dart';
import '../widgets/modals/stock_adjust_modal.dart';
import '../widgets/modals/weight_modal.dart';
import '../widgets/pos_topbar.dart';
import '../widgets/products_page.dart';
import '../widgets/stock_page.dart';
import '../widgets/toast_overlay.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final PosController _controller = PosController();
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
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

  Future<void> _confirmClearCart() async {
    if (_controller.cart.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
            label: 'Batal',
            onTap: () => Navigator.of(ctx).pop(false),
          ),
          PosPrimaryBtn(
            label: 'Kosongkan',
            onTap: () => Navigator.of(ctx).pop(true),
          ),
        ],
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
                ),
              ),
            ),
            RepaintBoundary(
              child: CartPanel(
                controller: _controller,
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
    }
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
            _controller.setPage(AppPage.pos),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
            _controller.setPage(AppPage.products),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
            _controller.setPage(AppPage.stock),
        const SingleActivator(LogicalKeyboardKey.f2): () {
          if (_controller.currentPage == AppPage.pos &&
              _controller.cart.isNotEmpty) {
            _openPaymentModal();
          }
        },
        const SingleActivator(LogicalKeyboardKey.slash): () {
          if (_controller.currentPage != AppPage.pos) return;
          final focus = FocusManager.instance.primaryFocus;
          final isTyping = focus?.context?.widget is EditableText;
          if (!isTyping) {
            _searchFocus.requestFocus();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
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
                                  cashierName: _controller.cashierName,
                                  activeShift: _controller.activeShift,
                                  onSelectPage: _controller.setPage,
                                  onOpenScanner: _openScannerModal,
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
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    children: [
                                      Expanded(child: _buildActiveWorkspace()),
                                      const _PosStatusFooter(),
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
        ),
      ),
    );
  }
}

class _PosStatusFooter extends StatelessWidget {
  const _PosStatusFooter();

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
