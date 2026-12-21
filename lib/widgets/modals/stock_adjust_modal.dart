import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import '../product_avatar.dart';
import 'modal_shell.dart';

class StockAdjustModal extends StatefulWidget {
  final PosController controller;
  final Product product;
  final StockMutationType initialType;

  const StockAdjustModal({
    super.key,
    required this.controller,
    required this.product,
    this.initialType = StockMutationType.restock,
  });

  @override
  State<StockAdjustModal> createState() => _StockAdjustModalState();
}

class _StockAdjustModalState extends State<StockAdjustModal> {
  late StockMutationType _type;
  late final TextEditingController _valCtrl;
  final TextEditingController _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _valCtrl = TextEditingController(
      text: _type == StockMutationType.opname
          ? formatCleanDecimal(widget.product.stock)
          : (widget.product.isWeighted ? '5' : '10'),
    );
  }

  @override
  void dispose() {
    _valCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  double get _inputValue =>
      double.tryParse(_valCtrl.text.replaceAll(',', '.')) ?? 0;

  double get _previewAfter {
    final current = widget.product.stock;
    final v = _inputValue;
    switch (_type) {
      case StockMutationType.restock:
        return current + v.abs();
      case StockMutationType.shrink:
        return (current - v.abs()).clamp(0, 999999);
      case StockMutationType.opname:
        return v.clamp(0, 999999);
      case StockMutationType.sale:
        return (current - v.abs()).clamp(0, 999999);
    }
  }

  List<String> get _presets {
    if (widget.product.isWeighted) {
      return const ['0.5', '1', '2', '5', '10'];
    }
    return const ['5', '10', '20', '30', '50'];
  }

  void _save() {
    final v = _inputValue;
    if (_type != StockMutationType.opname && v <= 0) return;

    widget.controller.adjustStock(
      productId: widget.product.id,
      type: _type,
      value: v,
      note: _noteCtrl.text.trim(),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final canSave = _type == StockMutationType.opname || _inputValue > 0;

    return PosModalShell(
      maxWidth: 470,
      titleWidget: Row(
        children: [
          ProductAvatar(
            name: p.name,
            category: p.category,
            imageUrl: p.image,
            size: 44,
            borderRadius: 11,
            fontSize: 13.5,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PosModalTitle(
              title: 'Atur Stok • ${p.name}',
              subtitle:
                  'Stok saat ini: ${formatCleanDecimal(p.stock)} ${p.unit} (Min: ${formatCleanDecimal(p.minStock)} ${p.unit})',
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Adjustment Type Tabs
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: PosColors.chrome,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: PosColors.border),
            ),
            child: Row(
              children: [
                _TypeTab(
                  label: 'Restok (+)',
                  active: _type == StockMutationType.restock,
                  onTap: () => setState(() {
                    _type = StockMutationType.restock;
                    _valCtrl.text = p.isWeighted ? '5' : '10';
                  }),
                ),
                const SizedBox(width: 4),
                _TypeTab(
                  label: 'Susut / Keluar (−)',
                  active: _type == StockMutationType.shrink,
                  onTap: () => setState(() {
                    _type = StockMutationType.shrink;
                    _valCtrl.text = p.isWeighted ? '1' : '2';
                  }),
                ),
                const SizedBox(width: 4),
                _TypeTab(
                  label: 'Stok Opname',
                  active: _type == StockMutationType.opname,
                  onTap: () => setState(() {
                    _type = StockMutationType.opname;
                    _valCtrl.text = formatCleanDecimal(p.stock);
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          Text(
            _type == StockMutationType.opname
                ? 'Jumlah Stok Fisik Baru (${p.unit})'
                : 'Jumlah Perubahan (${p.unit})',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: PosColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _valCtrl,
            keyboardType: TextInputType.numberWithOptions(decimal: p.isWeighted),
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                p.isWeighted ? RegExp(r'[0-9.,]') : RegExp(r'[0-9]'),
              ),
            ],
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (canSave) _save();
            },
            style: PosTheme.numStyle(fontSize: 22, fontWeight: FontWeight.w800),
            decoration: InputDecoration(
              suffixText: p.unit,
              suffixStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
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
          const SizedBox(height: 10),

          // Quick Presets
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _presets.map((preset) {
              final prefix = _type == StockMutationType.restock
                  ? '+'
                  : (_type == StockMutationType.shrink ? '-' : '');
              return PosQuickChip(
                label: '$prefix$preset ${p.unit}',
                onTap: () => setState(() => _valCtrl.text = preset),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),

          // Note Field
          const Text(
            'Catatan Mutasi (Opsional)',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: PosColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _noteCtrl,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: _type == StockMutationType.restock
                  ? 'Contoh: Kiriman pagi dari supplier'
                  : (_type == StockMutationType.shrink
                      ? 'Contoh: Sayur layu / rusak'
                      : 'Contoh: Hitung fisik akhir shift'),
              hintStyle: const TextStyle(color: PosColors.textMuted),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: PosColors.borderStrong,
                  width: 1.4,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: PosColors.primary,
                  width: 1.6,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Live Preview Card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            decoration: BoxDecoration(
              color: PosColors.primarySoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PosColors.primaryBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Stok Sebelumnya',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: PosColors.textSecondary,
                      ),
                    ),
                    Text(
                      '${formatCleanDecimal(p.stock)} ${p.unit}',
                      style: PosTheme.numStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: PosColors.primary,
                  size: 18,
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Stok Akhir',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: PosColors.textSecondary,
                      ),
                    ),
                    Text(
                      '${formatCleanDecimal(_previewAfter)} ${p.unit}',
                      style: PosTheme.numStyle(
                        fontSize: 16.5,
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
        PosGhostBtn(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(),
        ),
        PosPrimaryBtn(
          label: 'Simpan Stok',
          onTap: canSave ? _save : null,
        ),
      ],
    );
  }
}

class _TypeTab extends StatefulWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _TypeTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  State<_TypeTab> createState() => _TypeTabState();
}

class _TypeTabState extends State<_TypeTab> {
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
                    fontSize: 11.5,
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
