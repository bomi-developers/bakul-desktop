import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import 'modal_shell.dart';

class ReceiptModal extends StatefulWidget {
  final TransactionRecord transaction;
  final PosController? controller;
  final PrinterSettings printerSettings;
  final Future<void> Function() onSimulatePrint;
  final VoidCallback? onOpenPrinterSettings;
  final VoidCallback? onReturnOrCancel;

  const ReceiptModal({
    super.key,
    required this.transaction,
    this.controller,
    this.printerSettings = const PrinterSettings(),
    required this.onSimulatePrint,
    this.onOpenPrinterSettings,
    this.onReturnOrCancel,
  });

  @override
  State<ReceiptModal> createState() => _ReceiptModalState();
}

class _ReceiptModalState extends State<ReceiptModal> {
  bool _printing = false;

  Future<void> _handlePrint() async {
    if (_printing) return;
    setState(() => _printing = true);
    try {
      await widget.onSimulatePrint();
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    if (ctrl != null) {
      return AnimatedBuilder(
        animation: ctrl,
        builder: (context, _) =>
            _buildModal(context, ctrl.resolveLatestTransaction(widget.transaction)),
      );
    }
    return _buildModal(context, widget.transaction);
  }

  Widget _buildModal(BuildContext context, TransactionRecord trx) {
    final printerSettings = widget.printerSettings;
    final mono = PosTheme.monoStyle(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: const Color(0xFF111111),
    );
    final monoBold = PosTheme.monoStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: const Color(0xFF111111),
    );
    final monoSub = PosTheme.monoStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w500,
      color: const Color(0xFF444444),
    );

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyP, control: true):
            _handlePrint,
        const SingleActivator(LogicalKeyboardKey.keyP): _handlePrint,
        const SingleActivator(LogicalKeyboardKey.enter): () =>
            Navigator.of(context).pop(),
        const SingleActivator(LogicalKeyboardKey.space): () =>
            Navigator.of(context).pop(),
      },
      child: Focus(
        autofocus: true,
        child: PosModalShell(
          maxWidth: 420,
          bodyBackground: PosColors.receiptBackdrop,
          titleWidget: const PosModalTitle(
            title: 'Transaksi Berhasil',
            subtitle: 'Struk siap dicetak atau mulai transaksi baru',
          ),
          body: Center(
            child: Container(
              width: 332,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 20,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Store Header
                  Center(
                    child: Image.asset(
                      'assets/images/logo-sayur-segar.png',
                      height: 46,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    trx.kiosName,
                    textAlign: TextAlign.center,
                    style: monoBold,
                  ),
                  if (printerSettings.headerSubtitle.trim().isNotEmpty)
                    Text(
                      printerSettings.headerSubtitle.trim(),
                      textAlign: TextAlign.center,
                      style: monoSub,
                    ),

                  const _DashedReceiptDivider(),

                  if (trx.isCancelled) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: PosColors.dangerSoft,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: PosColors.dangerBorder),
                      ),
                      child: Text(
                        'TRANSAKSI DIBATALKAN${trx.cancelReason != null && trx.cancelReason!.isNotEmpty ? ': ${trx.cancelReason}' : ''}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: PosColors.danger,
                        ),
                      ),
                    ),
                  ],

                  if (trx.totalReturned > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: PosColors.amberSoft,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: PosColors.amberBorder),
                      ),
                      child: Text(
                        'Total Retur: ${formatRupiah(trx.totalReturned)}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: PosColors.amber,
                        ),
                      ),
                    ),
                  ],

                  if (trx.isUnsynced) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: trx.syncStatus == TransactionSyncStatus.failed
                            ? PosColors.dangerSoft
                            : PosColors.amberSoft,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: trx.syncStatus == TransactionSyncStatus.failed
                              ? PosColors.dangerBorder
                              : PosColors.amberBorder,
                        ),
                      ),
                      child: Text(
                        trx.syncStatus == TransactionSyncStatus.failed
                            ? 'Gagal Sync: ${trx.syncError ?? 'Periksa antrean offline'}'
                            : 'Tersimpan Lokal — Menunggu Sinkronisasi Server',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: trx.syncStatus == TransactionSyncStatus.failed
                              ? PosColors.danger
                              : PosColors.amber,
                        ),
                      ),
                    ),
                  ],

                  _ReceiptRow(label: 'Invoice', value: trx.id, style: mono),
                  _ReceiptRow(
                    label: 'Tgl',
                    value: formatReceiptDate(trx.timestamp),
                    style: mono,
                  ),
                  _ReceiptRow(
                    label: 'Kasir',
                    value: trx.cashierName,
                    style: mono,
                  ),
                  _ReceiptRow(
                    label: 'Pelanggan',
                    value: trx.customerName,
                    style: mono,
                  ),
                  if (trx.note.isNotEmpty)
                    _ReceiptRow(label: 'Catatan', value: trx.note, style: mono),

                  const _DashedReceiptDivider(),

                  // Items
                  ...trx.items.map((item) {
                    final qtyDesc = item.isWeighted
                        ? '${formatCleanDecimal(item.qty)} kg x ${formatRupiah(item.price)}'
                        : '${item.qty.round()} ${item.unit} x ${formatRupiah(item.price)}';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.name, style: monoBold),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(qtyDesc, style: monoSub),
                              Text(formatRupiah(item.subtotal), style: monoSub),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),

                  const _DashedReceiptDivider(),

                  _ReceiptRow(
                    label: 'Subtotal',
                    value: formatRupiah(trx.subtotal),
                    style: mono,
                  ),
                  if (trx.discountAmount > 0)
                    _ReceiptRow(
                      label: 'Diskon',
                      value: '-${formatRupiah(trx.discountAmount)}',
                      style: mono,
                    ),
                  const SizedBox(height: 2),
                  _ReceiptRow(
                    label: 'TOTAL',
                    value: formatRupiah(trx.total),
                    style: PosTheme.monoStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF111111),
                    ),
                  ),

                  const _DashedReceiptDivider(),

                  if (trx.isCashPayment) ...[
                    _ReceiptRow(
                      label: trx.paymentMethodName,
                      value: formatRupiah(trx.paidAmount),
                      style: mono,
                    ),
                    _ReceiptRow(
                      label: 'Kembalian',
                      value: formatRupiah(trx.changeAmount),
                      style: mono,
                    ),
                  ] else ...[
                    _ReceiptRow(
                      label: 'Metode',
                      value: trx.paymentMethodName,
                      style: mono,
                    ),
                    if (trx.paymentAccountNumber.isNotEmpty)
                      _ReceiptRow(
                        label: 'No. Rek',
                        value: trx.paymentAccountNumber,
                        style: monoSub,
                      ),
                    if (trx.reference.isNotEmpty)
                      _ReceiptRow(
                        label: 'Ref',
                        value: trx.reference,
                        style: mono,
                      ),
                  ],

                  const _DashedReceiptDivider(),

                  if (printerSettings.footerLine1.trim().isNotEmpty)
                    Text(
                      printerSettings.footerLine1.trim(),
                      textAlign: TextAlign.center,
                      style: mono,
                    ),
                  if (printerSettings.footerLine2.trim().isNotEmpty)
                    Text(
                      printerSettings.footerLine2.trim(),
                      textAlign: TextAlign.center,
                      style: monoSub,
                    ),
                ],
              ),
            ),
          ),
          footerActions: [
            if (widget.onReturnOrCancel != null)
              OutlinedButton.icon(
                onPressed: widget.onReturnOrCancel,
                style: OutlinedButton.styleFrom(
                  backgroundColor: PosColors.dangerSoft,
                  foregroundColor: PosColors.danger,
                  side: const BorderSide(color: PosColors.dangerBorder),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  minimumSize: const Size(0, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.assignment_return_outlined, size: 15),
                label: const Text(
                  'Retur / Batal',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            if (widget.onOpenPrinterSettings != null)
              Tooltip(
                message:
                    'Pengaturan Printer (${printerSettings.activeReceiptPrinterLabel})',
                child: PosSecondaryBtn(
                  label: 'Printer',
                  icon: Icons.settings_outlined,
                  onTap: widget.onOpenPrinterSettings,
                ),
              ),
            PosSecondaryBtn(
              label: _printing ? 'Mencetak...' : 'Cetak Struk (P)',
              icon: Icons.print_outlined,
              onTap: _printing ? null : _handlePrint,
            ),
            PosPrimaryBtn(
              label: 'Transaksi Baru (Enter)',
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;
  final TextStyle style;

  const _ReceiptRow({
    required this.label,
    required this.value,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedReceiptDivider extends StatelessWidget {
  const _DashedReceiptDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const dashWidth = 4.0;
          const dashSpace = 3.0;
          final count =
              (constraints.maxWidth / (dashWidth + dashSpace)).floor();
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(count, (_) {
              return Container(
                width: dashWidth,
                height: 1,
                color: const Color(0xFF999999),
              );
            }),
          );
        },
      ),
    );
  }
}
