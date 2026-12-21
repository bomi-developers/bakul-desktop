import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import 'modal_shell.dart';

class ChargeAdjustmentModal extends StatefulWidget {
  final PosController controller;
  final ChargeTab initialTab;

  const ChargeAdjustmentModal({
    super.key,
    required this.controller,
    this.initialTab = ChargeTab.discount,
  });

  @override
  State<ChargeAdjustmentModal> createState() => _ChargeAdjustmentModalState();
}

class _ChargeAdjustmentModalState extends State<ChargeAdjustmentModal> {
  late DiscountState _draft;
  late final TextEditingController _inputCtrl;
  final FocusNode _inputFocus = FocusNode();

  ChargeTab get _tab => widget.initialTab;

  @override
  void initState() {
    super.initState();
    _draft = switch (_tab) {
      ChargeTab.discount => widget.controller.discount,
      ChargeTab.tax => widget.controller.tax,
      ChargeTab.service => widget.controller.service,
    };
    _inputCtrl = TextEditingController(
      text: _draft.enabled && _draft.value > 0
          ? formatCleanDecimal(_draft.value, maxDecimals: 2)
          : '',
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusAndSelect();
    });
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _focusAndSelect() {
    if (!mounted) return;
    _inputFocus.requestFocus();
    _inputCtrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _inputCtrl.text.length,
    );
  }

  void _switchMode(DiscountMode mode) {
    if (_draft.mode == mode) return;
    setState(() {
      _draft = _draft.copyWith(mode: mode, value: 0, enabled: false);
      _inputCtrl.clear();
    });
    _focusAndSelect();
  }

  void _onInputChanged(String raw) {
    final val = double.tryParse(raw.replaceAll(',', '.')) ?? 0;
    setState(() {
      _draft = _draft.copyWith(enabled: val > 0, value: val > 0 ? val : 0);
    });
  }

  void _applyPreset(double val) {
    setState(() {
      _draft = _draft.copyWith(enabled: val > 0, value: val);
      _inputCtrl.text = formatCleanDecimal(val, maxDecimals: 2);
    });
  }

  void _clearAndClose() {
    widget.controller.removeCharge(_tab);
    Navigator.of(context).pop();
  }

  void _applyAndClose() {
    widget.controller.setCharge(
      _tab,
      enabled: _draft.enabled,
      mode: _draft.mode,
      value: _draft.value,
    );
    Navigator.of(context).pop();
  }

  List<({String label, double value})> get _presets {
    final isPct = _draft.mode == DiscountMode.pct;
    switch (_tab) {
      case ChargeTab.discount:
        if (isPct) {
          return const [
            (label: '5%', value: 5),
            (label: '10%', value: 10),
            (label: '15%', value: 15),
            (label: '20%', value: 20),
            (label: '25%', value: 25),
          ];
        }
        return const [
          (label: 'Rp 1.000', value: 1000),
          (label: 'Rp 2.000', value: 2000),
          (label: 'Rp 5.000', value: 5000),
          (label: 'Rp 10.000', value: 10000),
          (label: 'Rp 20.000', value: 20000),
        ];
      case ChargeTab.tax:
        if (isPct) {
          return const [
            (label: '5%', value: 5),
            (label: '10%', value: 10),
            (label: '11% (PPN)', value: 11),
            (label: '12%', value: 12),
          ];
        }
        return const [
          (label: 'Rp 1.000', value: 1000),
          (label: 'Rp 2.000', value: 2000),
          (label: 'Rp 5.000', value: 5000),
          (label: 'Rp 10.000', value: 10000),
        ];
      case ChargeTab.service:
        if (isPct) {
          return const [
            (label: '2%', value: 2),
            (label: '5%', value: 5),
            (label: '7.5%', value: 7.5),
            (label: '10%', value: 10),
          ];
        }
        return const [
          (label: 'Rp 2.000', value: 2000),
          (label: 'Rp 3.000', value: 3000),
          (label: 'Rp 5.000', value: 5000),
          (label: 'Rp 10.000', value: 10000),
        ];
    }
  }

  String get _tabTitle => switch (_tab) {
        ChargeTab.discount => 'Atur Diskon Belanja',
        ChargeTab.tax => 'Atur Tax / Pajak (PPN)',
        ChargeTab.service => 'Atur Biaya Service',
      };

  String get _tabSubtitle => switch (_tab) {
        ChargeTab.discount =>
          'Potongan harga berdasarkan nominal Rp atau persentase %',
        ChargeTab.tax => 'Tambahkan pajak PPN atau biaya pajak nominal',
        ChargeTab.service => 'Tambahkan biaya layanan / pengemasan toko',
      };

  IconData get _tabIcon => switch (_tab) {
        ChargeTab.discount => Icons.local_offer_outlined,
        ChargeTab.tax => Icons.receipt_long_outlined,
        ChargeTab.service => Icons.room_service_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final preview = widget.controller.computeTotalsFor(
      discountOverride: _tab == ChargeTab.discount ? _draft : null,
      taxOverride: _tab == ChargeTab.tax ? _draft : null,
      serviceOverride: _tab == ChargeTab.service ? _draft : null,
    );
    final isPct = _draft.mode == DiscountMode.pct;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.enter, control: true):
            _applyAndClose,
      },
      child: PosModalShell(
        maxWidth: 470,
        titleWidget: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: _tab == ChargeTab.discount
                    ? PosColors.dangerSoft
                    : (_tab == ChargeTab.tax
                        ? const Color(0xFFEBF0FF)
                        : PosColors.amberSoft),
                borderRadius: BorderRadius.circular(11),
              ),
              alignment: Alignment.center,
              child: Icon(
                _tabIcon,
                size: 20,
                color: _tab == ChargeTab.discount
                    ? PosColors.danger
                    : (_tab == ChargeTab.tax
                        ? const Color(0xFF1D4ED8)
                        : PosColors.amber),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: PosModalTitle(
                title: _tabTitle,
                subtitle: _tabSubtitle,
              ),
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Input Row + Mode Toggle (% / Rp)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    focusNode: _inputFocus,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    onChanged: _onInputChanged,
                    onSubmitted: (_) => _applyAndClose(),
                    style: PosTheme.numStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: PosTheme.numStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: PosColors.textMuted.withValues(alpha: 0.5),
                      ),
                      prefixText: isPct ? null : 'Rp ',
                      prefixStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: PosColors.textMuted,
                      ),
                      suffixText: isPct ? '%' : null,
                      suffixStyle: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: PosColors.textMuted,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: PosColors.borderStrong,
                          width: 1.8,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: PosColors.primary,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  height: 54,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: PosColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: PosColors.borderStrong),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ModeUnitBtn(
                        label: '%',
                        active: isPct,
                        onTap: () => _switchMode(DiscountMode.pct),
                      ),
                      const SizedBox(width: 4),
                      _ModeUnitBtn(
                        label: 'Rp',
                        active: !isPct,
                        onTap: () => _switchMode(DiscountMode.rp),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Quick Presets
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _presets.map((preset) {
                return PosQuickChip(
                  label: preset.label,
                  onTap: () => _applyPreset(preset.value),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Live Calculation Preview Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: PosColors.primarySoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: PosColors.primaryBorder),
              ),
              child: Column(
                children: [
                  _PreviewRow(
                    label: 'Subtotal Belanja',
                    value: formatRupiah(preview.subtotal),
                  ),
                  if (preview.discountAmount > 0) ...[
                    const SizedBox(height: 5),
                    _PreviewRow(
                      label: 'Diskon',
                      value: '-${formatRupiah(preview.discountAmount)}',
                      valueColor: PosColors.danger,
                    ),
                  ],
                  if (preview.serviceAmount > 0) ...[
                    const SizedBox(height: 5),
                    _PreviewRow(
                      label: 'Service',
                      value: '+${formatRupiah(preview.serviceAmount)}',
                    ),
                  ],
                  if (preview.taxAmount > 0) ...[
                    const SizedBox(height: 5),
                    _PreviewRow(
                      label: 'Tax / Pajak',
                      value: '+${formatRupiah(preview.taxAmount)}',
                    ),
                  ],
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1, color: PosColors.primaryBorder),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'Total Bayar',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: PosColors.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatRupiah(preview.total),
                        style: PosTheme.numStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          color: PosColors.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        footerActions: [
          if (_draft.enabled && _draft.value > 0)
            PosGhostBtn(
              label: 'Hapus ${_tab.label}',
              onTap: _clearAndClose,
            ),
          PosGhostBtn(
            label: 'Batal (Esc)',
            onTap: () => Navigator.of(context).pop(),
          ),
          PosPrimaryBtn(
            label: 'Terapkan (Enter)',
            onTap: _applyAndClose,
          ),
        ],
      ),
    );
  }
}

class _ModeUnitBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ModeUnitBtn({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? PosColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: active ? Colors.white : PosColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _PreviewRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            color: PosColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: PosTheme.numStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: valueColor ?? PosColors.text,
          ),
        ),
      ],
    );
  }
}
