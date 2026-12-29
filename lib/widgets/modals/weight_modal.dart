import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../models/pos_models.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import '../product_avatar.dart';
import 'modal_shell.dart';

class WeightSelectionResult {
  final double kg;
  final int subtotal;

  const WeightSelectionResult({required this.kg, required this.subtotal});
}

class WeightModal extends StatefulWidget {
  final Product product;
  final double initialKg;
  final double? maxAllowedKg;

  const WeightModal({
    super.key,
    required this.product,
    this.initialKg = 0.5,
    this.maxAllowedKg,
  });

  @override
  State<WeightModal> createState() => _WeightModalState();
}

class _WeightModalState extends State<WeightModal> {
  WeightInputMode _mode = WeightInputMode.kg;
  late final TextEditingController _inputCtrl;
  final FocusNode _inputFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _inputCtrl = TextEditingController(
      text: formatCleanDecimal(widget.initialKg),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _inputFocus.requestFocus();
      _inputCtrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _inputCtrl.text.length,
      );
    });
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _switchMode(WeightInputMode nextMode) {
    setState(() {
      _mode = nextMode;
      switch (nextMode) {
        case WeightInputMode.kg:
          _inputCtrl.text = '0.5';
          break;
        case WeightInputMode.gram:
          _inputCtrl.text = '250';
          break;
        case WeightInputMode.nominal:
          _inputCtrl.text = '5000';
          break;
      }
    });
  }

  double get _maxKg =>
      (widget.maxAllowedKg ?? widget.product.stock).clamp(0.0, double.infinity);

  int get _maxGrams => (_maxKg * 1000).round();

  WeightSelectionResult _compute() {
    final rawText = _inputCtrl.text.trim().replaceAll(',', '.');
    final raw = double.tryParse(rawText) ?? 0;
    if (raw <= 0) {
      return const WeightSelectionResult(kg: 0, subtotal: 0);
    }
    switch (_mode) {
      case WeightInputMode.kg:
        return WeightSelectionResult(
          kg: raw,
          subtotal: (raw * widget.product.price).round(),
        );
      case WeightInputMode.gram:
        final kg = raw / 1000.0;
        return WeightSelectionResult(
          kg: kg,
          subtotal: (kg * widget.product.price).round(),
        );
      case WeightInputMode.nominal:
        final subtotal = raw.round();
        final kg = subtotal / widget.product.price;
        return WeightSelectionResult(kg: kg, subtotal: subtotal);
    }
  }

  String? _validationError(WeightSelectionResult res) {
    final rawText = _inputCtrl.text.trim().replaceAll(',', '.');
    final parsed = double.tryParse(rawText);

    if (_maxGrams <= 0) {
      return 'Stok ${widget.product.name} di kios sudah habis atau seluruhnya ada di keranjang.';
    }
    if (rawText.startsWith('-') || (parsed != null && parsed < 0)) {
      return _mode == WeightInputMode.nominal
          ? 'Nominal pembelian tidak boleh negatif.'
          : 'Berat tidak boleh negatif.';
    }
    final grams = (res.kg * 1000).round();
    if (rawText.isEmpty || res.kg <= 0 || grams < 1 || res.subtotal <= 0) {
      return _mode == WeightInputMode.nominal
          ? 'Masukkan nominal lebih dari Rp 0.'
          : 'Berat harus lebih dari 0 (minimal 1 gram).';
    }
    if (grams > _maxGrams) {
      return 'Berat melebihi stok kios (maksimal ${formatCleanDecimal(_maxKg)} kg / $_maxGrams g).';
    }
    return null;
  }

  List<({String label, String value})> get _presets {
    switch (_mode) {
      case WeightInputMode.kg:
        return const [
          (label: '0.1 kg (1 ons)', value: '0.1'),
          (label: '0.25 kg (1/4 kg)', value: '0.25'),
          (label: '0.5 kg (1/2 kg)', value: '0.5'),
          (label: '1 kg', value: '1'),
          (label: '2 kg', value: '2'),
        ];
      case WeightInputMode.gram:
        return const [
          (label: '100 g', value: '100'),
          (label: '250 g', value: '250'),
          (label: '500 g', value: '500'),
          (label: '750 g', value: '750'),
          (label: '1000 g', value: '1000'),
        ];
      case WeightInputMode.nominal:
        return const [
          (label: 'Rp 2.000', value: '2000'),
          (label: 'Rp 5.000', value: '5000'),
          (label: 'Rp 10.000', value: '10000'),
          (label: 'Rp 15.000', value: '15000'),
          (label: 'Rp 20.000', value: '20000'),
        ];
    }
  }

  String get _unitSuffix {
    switch (_mode) {
      case WeightInputMode.kg:
        return 'kg';
      case WeightInputMode.gram:
        return 'gram';
      case WeightInputMode.nominal:
        return 'Rp';
    }
  }

  void _confirm() {
    final res = _compute();
    if (_validationError(res) != null) return;
    Navigator.of(context).pop(res);
  }

  @override
  Widget build(BuildContext context) {
    final res = _compute();
    final errorMsg = _validationError(res);
    final valid = errorMsg == null;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.digit1, alt: true): () =>
            _switchMode(WeightInputMode.kg),
        const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () =>
            _switchMode(WeightInputMode.gram),
        const SingleActivator(LogicalKeyboardKey.digit3, alt: true): () =>
            _switchMode(WeightInputMode.nominal),
      },
      child: PosModalShell(
      maxWidth: 450,
      titleWidget: Row(
        children: [
          ProductAvatar(
            name: widget.product.name,
            category: widget.product.category,
            imageUrl: widget.product.image,
            size: 46,
            borderRadius: 12,
            fontSize: 14,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PosModalTitle(
              title: widget.product.name,
              subtitle:
                  '${formatRupiah(widget.product.price)} / ${widget.product.unit} • Stok tersedia: ${formatCleanDecimal(_maxKg)} kg',
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Mode Tabs
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: PosColors.chrome,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: PosColors.border),
            ),
            child: Row(
              children: [
                _ModeTab(
                  label: 'Input Berat (kg)',
                  active: _mode == WeightInputMode.kg,
                  onTap: () => _switchMode(WeightInputMode.kg),
                ),
                const SizedBox(width: 4),
                _ModeTab(
                  label: 'Input Gram (g)',
                  active: _mode == WeightInputMode.gram,
                  onTap: () => _switchMode(WeightInputMode.gram),
                ),
                const SizedBox(width: 4),
                _ModeTab(
                  label: 'Beli Nominal (Rp)',
                  active: _mode == WeightInputMode.nominal,
                  onTap: () => _switchMode(WeightInputMode.nominal),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Big Number Input
          TextField(
            key: const ValueKey('input_weight_value'),
            controller: _inputCtrl,
            focusNode: _inputFocus,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]')),
            ],
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _confirm(),
            style: PosTheme.numStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: errorMsg != null ? PosColors.danger : PosColors.text,
            ),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              suffixText: _unitSuffix,
              suffixStyle: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: errorMsg != null
                    ? PosColors.danger
                    : PosColors.textMuted,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: errorMsg != null
                      ? PosColors.danger
                      : PosColors.borderStrong,
                  width: 2,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: errorMsg != null
                      ? PosColors.danger
                      : PosColors.primary,
                  width: 2,
                ),
              ),
            ),
          ),
          if (errorMsg != null) ...[
            const SizedBox(height: 8),
            Container(
              key: const ValueKey('weight_modal_error'),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: PosColors.dangerSoft,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: PosColors.dangerBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.error_outline_rounded,
                      size: 15,
                      color: PosColors.danger,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      errorMsg,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PosColors.danger,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Quick Preset Chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _presets.map((preset) {
              return PosQuickChip(
                label: preset.label,
                onTap: () {
                  setState(() => _inputCtrl.text = preset.value);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Preview Card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            decoration: BoxDecoration(
              color: errorMsg != null
                  ? PosColors.dangerSoft
                  : PosColors.primarySoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: errorMsg != null
                    ? PosColors.dangerBorder
                    : PosColors.primaryBorder,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Berat Ditimbang',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: PosColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        formatWeight(res.kg),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PosTheme.numStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: errorMsg != null
                              ? PosColors.danger
                              : PosColors.text,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'Subtotal Harga',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: PosColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        formatRupiah(res.subtotal),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PosTheme.numStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: errorMsg != null
                              ? PosColors.danger
                              : PosColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      footerActions: [
        PosGhostBtn(
          label: 'Batal (Esc)',
          onTap: () => Navigator.of(context).pop(),
        ),
        PosPrimaryBtn(
          label: 'Simpan Berat (Enter)',
          onTap: valid ? _confirm : null,
        ),
      ],
      ),
    );
  }
}

class _ModeTab extends StatefulWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ModeTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  State<_ModeTab> createState() => _ModeTabState();
}

class _ModeTabState extends State<_ModeTab> {
  final ValueNotifier<bool> _hovered = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _hovered.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        hitTestBehavior: HitTestBehavior.opaque,
        onEnter: (_) => _hovered.value = true,
        onExit: (_) => _hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: ValueListenableBuilder<bool>(
            valueListenable: _hovered,
            builder: (_, isHovered, _) {
              final active = widget.active;
              return Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: active
                      ? PosColors.primary
                      : (isHovered
                          ? PosColors.surface.withValues(alpha: 0.7)
                          : Colors.transparent),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active
                        ? Colors.white
                        : (isHovered ? PosColors.text : PosColors.textSecondary),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
