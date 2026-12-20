import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../product_avatar.dart';
import 'modal_shell.dart';

class ProductFormModal extends StatefulWidget {
  final PosController controller;
  final Product? editProduct;
  final String prefillBarcode;

  const ProductFormModal({
    super.key,
    required this.controller,
    this.editProduct,
    this.prefillBarcode = '',
  });

  @override
  State<ProductFormModal> createState() => _ProductFormModalState();
}

class _ProductFormModalState extends State<ProductFormModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _unitCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _photoUrlCtrl;

  String _category = 'sayur';
  SaleType _saleType = SaleType.unit;

  bool get _isEditing => widget.editProduct != null;

  @override
  void initState() {
    super.initState();
    final p = widget.editProduct;
    _barcodeCtrl = TextEditingController(
      text: p?.barcode ?? widget.prefillBarcode,
    );
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _category = p?.category ?? 'sayur';
    _saleType = p?.saleType ?? SaleType.unit;
    _unitCtrl = TextEditingController(text: p?.unit ?? 'pcs');
    _priceCtrl = TextEditingController(
      text: p != null ? p.price.toString() : '',
    );
    _skuCtrl = TextEditingController(text: p?.sku ?? '');
    _photoUrlCtrl = TextEditingController(text: p?.image ?? '');
  }

  @override
  void dispose() {
    _barcodeCtrl.dispose();
    _nameCtrl.dispose();
    _unitCtrl.dispose();
    _priceCtrl.dispose();
    _skuCtrl.dispose();
    _photoUrlCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final price = int.tryParse(_priceCtrl.text.trim()) ?? 0;
    if (price <= 0) return;

    widget.controller.saveProduct(
      editId: widget.editProduct?.id,
      barcode: _barcodeCtrl.text.trim(),
      name: _nameCtrl.text.trim(),
      category: _category,
      saleType: _saleType,
      unit: _unitCtrl.text.trim(),
      price: price,
      sku: _skuCtrl.text.trim(),
      image: _photoUrlCtrl.text.trim(),
    );

    Navigator.of(context).pop();
  }

  InputDecoration _fieldDecoration({required String hint}) {
    return InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: const TextStyle(color: PosColors.textMuted, fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      filled: true,
      fillColor: PosColors.surface,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: PosColors.borderStrong, width: 1.4),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: PosColors.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: PosColors.danger, width: 1.4),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: PosColors.danger, width: 1.6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PosModalShell(
      maxWidth: 530,
      titleWidget: PosModalTitle(
        title: _isEditing ? 'Edit Produk & Barcode' : 'Tambah Produk Baru',
        subtitle: _isEditing
            ? 'Ubah harga, foto opsional, atau kode barcode produk (in-memory)'
            : 'Tambahkan sayur segar atau barang retail ke tampilan katalog',
      ),
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _FieldLabel('Barcode Produk (opsional, otomatis jika kosong)'),
            const SizedBox(height: 5),
            TextFormField(
              controller: _barcodeCtrl,
              style: PosTheme.monoStyle(fontSize: 13),
              decoration: _fieldDecoration(
                hint: 'Scan barcode kemasan atau kosongkan untuk otomatis',
              ),
            ),
            const SizedBox(height: 12),

            _FieldLabel('Nama Produk *'),
            const SizedBox(height: 5),
            TextFormField(
              controller: _nameCtrl,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nama produk wajib diisi' : null,
              style: const TextStyle(fontSize: 13.5),
              decoration: _fieldDecoration(
                hint: 'Contoh: Buncis Segar / Kecap Manis 275ml',
              ),
            ),
            const SizedBox(height: 12),

            // Category & Sale Type Row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FieldLabel('Kategori *'),
                      const SizedBox(height: 5),
                      DropdownButtonFormField<String>(
                        initialValue: _category,
                        decoration: _fieldDecoration(hint: ''),
                        items: const [
                          DropdownMenuItem(value: 'sayur', child: Text('Sayur Segar')),
                          DropdownMenuItem(value: 'buah-umbi', child: Text('Buah & Umbi')),
                          DropdownMenuItem(value: 'lauk', child: Text('Lauk & Segar')),
                          DropdownMenuItem(value: 'sembako', child: Text('Sembako & Retail')),
                          DropdownMenuItem(value: 'minuman', child: Text('Minuman & Lainnya')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _category = v);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FieldLabel('Cara Jual *'),
                      const SizedBox(height: 5),
                      DropdownButtonFormField<SaleType>(
                        initialValue: _saleType,
                        decoration: _fieldDecoration(hint: ''),
                        items: const [
                          DropdownMenuItem(
                            value: SaleType.unit,
                            child: Text('Satuan (pcs / ikat)'),
                          ),
                          DropdownMenuItem(
                            value: SaleType.weight,
                            child: Text('Timbangan (per kg)'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _saleType = v;
                              if (v == SaleType.weight) {
                                _unitCtrl.text = 'kg';
                              } else if (_unitCtrl.text == 'kg') {
                                _unitCtrl.text = 'pcs';
                              }
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Unit & Price Row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FieldLabel('Satuan *'),
                      const SizedBox(height: 5),
                      TextFormField(
                        controller: _unitCtrl,
                        readOnly: _saleType == SaleType.weight,
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                        style: const TextStyle(fontSize: 13.5),
                        decoration: _fieldDecoration(hint: 'pcs / ikat / kg'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FieldLabel('Harga (Rp) *'),
                      const SizedBox(height: 5),
                      TextFormField(
                        controller: _priceCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        validator: (v) {
                          final n = int.tryParse(v?.trim() ?? '') ?? 0;
                          if (n < 100) return 'Minimal Rp 100';
                          return null;
                        },
                        style: PosTheme.numStyle(fontSize: 13.5),
                        decoration: _fieldDecoration(hint: '12000'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            _FieldLabel('Kode SKU (Opsional)'),
            const SizedBox(height: 5),
            TextFormField(
              controller: _skuCtrl,
              style: PosTheme.monoStyle(fontSize: 13),
              decoration: _fieldDecoration(hint: 'Kosongkan untuk otomatis'),
            ),
            const SizedBox(height: 12),

            // Optional Photo Preview Box
            _FieldLabel('Foto Produk (Opsional — URL gambar)'),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: PosColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: PosColors.borderStrong),
              ),
              child: Row(
                children: [
                  ListenableBuilder(
                    listenable: Listenable.merge([_nameCtrl, _photoUrlCtrl]),
                    builder: (_, _) => ProductAvatar(
                      name: _nameCtrl.text.trim().isEmpty
                          ? 'PR'
                          : _nameCtrl.text.trim(),
                      category: _category,
                      imageUrl: _photoUrlCtrl.text.trim(),
                      size: 56,
                      borderRadius: 12,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _photoUrlCtrl,
                      style: const TextStyle(fontSize: 12.5),
                      decoration: _fieldDecoration(
                        hint: 'Tempel tautan URL foto (boleh dikosongkan)',
                      ),
                    ),
                  ),
                  ListenableBuilder(
                    listenable: _photoUrlCtrl,
                    builder: (_, _) {
                      if (_photoUrlCtrl.text.trim().isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: IconButton(
                          onPressed: _photoUrlCtrl.clear,
                          icon: const Icon(Icons.close_rounded, size: 18),
                          tooltip: 'Hapus URL foto',
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      footerActions: [
        PosGhostBtn(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(),
        ),
        PosPrimaryBtn(
          label: _isEditing ? 'Simpan Perubahan' : 'Simpan Produk',
          onTap: _submit,
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: PosColors.textSecondary,
      ),
    );
  }
}
