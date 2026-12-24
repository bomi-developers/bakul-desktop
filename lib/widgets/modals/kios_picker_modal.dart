import 'package:material_ui/material_ui.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import 'modal_shell.dart';

class KiosPickerModal extends StatefulWidget {
  final PosController controller;
  final bool mandatory;

  const KiosPickerModal({
    super.key,
    required this.controller,
    this.mandatory = false,
  });

  @override
  State<KiosPickerModal> createState() => _KiosPickerModalState();
}

class _KiosPickerModalState extends State<KiosPickerModal> {
  String _selectedId = '';
  bool _reloading = false;

  @override
  void initState() {
    super.initState();
    final allowed = widget.controller.accessibleKiosList;
    _selectedId = widget.controller.activeKios?.id ??
        (allowed.isNotEmpty ? allowed.first.id : '');
  }

  Future<void> _reloadKios() async {
    if (_reloading) return;
    setState(() => _reloading = true);
    await widget.controller.refreshMasterDataNow(
      successLabel: 'Daftar kios berhasil dimuat',
    );
    if (!mounted) return;
    final allowed = widget.controller.accessibleKiosList;
    setState(() {
      _reloading = false;
      if (_selectedId.isEmpty && allowed.isNotEmpty) {
        _selectedId = allowed.first.id;
      }
    });
  }

  void _confirm() {
    final allowed = widget.controller.accessibleKiosList;
    if (allowed.isEmpty) return;
    final chosen = allowed.firstWhere(
      (k) => k.id == _selectedId,
      orElse: () => allowed.first,
    );
    widget.controller.selectKios(chosen);
    Navigator.of(context).pop(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final allowedKios = ctrl.accessibleKiosList;
    final hasCartItems = ctrl.cart.isNotEmpty;
    final isChangingKios =
        ctrl.activeKios != null && ctrl.activeKios!.id != _selectedId;

    return PopScope(
      canPop: !widget.mandatory,
      child: PosModalShell(
        maxWidth: 500,
        showCloseButton: !widget.mandatory,
        titleWidget: PosModalTitle(
          title: widget.mandatory ? 'Pilih Kios Aktif' : 'Ganti Kios Aktif',
          subtitle: widget.mandatory
              ? 'Halo ${ctrl.cashierName}, pilih lokasi kios tempat Anda bertugas hari ini'
              : 'Katalog produk dan informasi stok akan menyesuaikan lokasi kios terpilih',
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasCartItems && isChangingKios) ...[
              Container(
                padding: const EdgeInsets.all(11),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: PosColors.amberSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: PosColors.amberBorder),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: PosColors.amber,
                    ),
                    SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Keranjang belanja saat ini akan dikosongkan saat berpindah kios.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: PosColors.amber,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (allowedKios.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: PosColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: PosColors.border),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.storefront_outlined,
                      size: 32,
                      color: PosColors.textMuted,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Daftar kios belum tersedia',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Pastikan server backend aktif lalu muat ulang daftar kios.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: PosColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    PosSecondaryBtn(
                      label: _reloading ? 'Memuat...' : 'Muat Ulang Kios',
                      icon: Icons.refresh_rounded,
                      onTap: _reloading ? null : _reloadKios,
                    ),
                  ],
                ),
              ),
            ...allowedKios.map((kios) {
              final selected = _selectedId == kios.id;
              final isCurrent = ctrl.activeKios?.id == kios.id;
              return Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _selectedId = kios.id),
                    child: Container(
                      key: ValueKey('kios_option_${kios.id}'),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: selected
                            ? PosColors.primarySoft
                            : PosColors.surface,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color:
                              selected ? PosColors.primary : PosColors.border,
                          width: selected ? 1.8 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: selected
                                  ? PosColors.primary
                                  : PosColors.surfaceSubtle,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.storefront_rounded,
                              size: 20,
                              color: selected
                                  ? Colors.white
                                  : PosColors.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        kios.name,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: PosColors.text,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: PosColors.surface,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: PosColors.border,
                                        ),
                                      ),
                                      child: Text(
                                        kios.code,
                                        style: PosTheme.monoStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: PosColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                    if (isCurrent) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: PosColors.primary,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: const Text(
                                          'Aktif',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${kios.address} • ${kios.phone}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: PosColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            selected
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 20,
                            color: selected
                                ? PosColors.primary
                                : PosColors.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
        footerActions: [
          if (!widget.mandatory)
            PosGhostBtn(
              label: 'Batal',
              onTap: () => Navigator.of(context).pop(),
            ),
          PosPrimaryBtn(
            label: widget.mandatory ? 'Mulai Kasir di Kios Ini' : 'Gunakan Kios Ini',
            icon: Icons.check_circle_outline_rounded,
            onTap: allowedKios.isEmpty ? null : _confirm,
          ),
        ],
      ),
    );
  }
}
