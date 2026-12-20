import 'package:material_ui/material_ui.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import 'modal_shell.dart';

class HeldOrdersModal extends StatelessWidget {
  final PosController controller;

  const HeldOrdersModal({super.key, required this.controller});

  Future<void> _resume(BuildContext context, String draftId) async {
    if (controller.cart.isNotEmpty) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Ganti Keranjang Saat Ini?',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          content: const Text(
            'Keranjang saat ini masih berisi barang. Ganti dengan pesanan yang ditahan?',
            style: TextStyle(fontSize: 13.5, color: PosColors.textSecondary),
          ),
          actions: [
            PosGhostBtn(
              label: 'Batal',
              onTap: () => Navigator.of(ctx).pop(false),
            ),
            PosPrimaryBtn(
              label: 'Ya, Ganti',
              onTap: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    controller.resumeHeldOrder(draftId);
    if (context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final drafts = controller.heldOrders;

        return PosModalShell(
          maxWidth: 520,
          titleWidget: const PosModalTitle(
            title: 'Pesanan Ditahan (Draft)',
            subtitle: 'Lanjutkan belanja pelanggan yang sempat tertunda',
          ),
          body: drafts.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: PosColors.primarySoft,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.pause_rounded,
                          size: 26,
                          color: PosColors.primary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Belum ada pesanan ditahan',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: PosColors.text,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Klik ikon tahan (pause) di keranjang jika pelanggan ingin menambah belanjaan lagi.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: PosColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: drafts.map((draft) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: PosColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: PosColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  draft.customerName,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.text,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${draft.items.length} item • Ditahan pukul ${formatTimeId(draft.savedAt)}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: PosColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            formatRupiah(draft.total),
                            style: PosTheme.numStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 10),
                          PosSecondaryBtn(
                            label: 'Lanjutkan',
                            onTap: () => _resume(context, draft.id),
                          ),
                          const SizedBox(width: 6),
                          Tooltip(
                            message: 'Hapus draft',
                            child: InkWell(
                              onTap: () => controller.deleteHeldOrder(draft.id),
                              borderRadius: BorderRadius.circular(9),
                              hoverColor: PosColors.dangerSoft,
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(color: PosColors.border),
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: PosColors.danger,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
          footerActions: [
            PosPrimaryBtn(
              label: 'Tutup',
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }
}
