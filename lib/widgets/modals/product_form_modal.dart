import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/desktop_image_picker.dart';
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
  String _localFilePath = '';
  bool _pickingFile = false;
  bool _saving = false;
  Map<String, String> _serverErrors = {};
  String? _generalError;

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
    final existingImage = p?.image.trim() ?? '';
    final isUrl = ProductAvatar.isNetworkUrl(existingImage);
    _localFilePath = isUrl ? '' : existingImage;
    _photoUrlCtrl = TextEditingController(text: isUrl ? existingImage : '');
  }

  String get _effectiveImage =>
      _localFilePath.isNotEmpty ? _localFilePath : _photoUrlCtrl.text.trim();

  String _fileBasename(String path) {
    final normalized = path.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    return idx == -1 ? normalized : normalized.substring(idx + 1);
  }

  Future<void> _pickImageFile() async {
    if (_pickingFile) return;
    setState(() => _pickingFile = true);
    try {
      final picked = await DesktopImagePicker.pickImageFile();
      if (!mounted) return;
      if (picked != null && picked.trim().isNotEmpty) {
        setState(() {
          _localFilePath = picked.trim();
          _photoUrlCtrl.clear();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _pickingFile = false);
      }
    }
  }

  void _clearPhoto() {
    setState(() {
      _localFilePath = '';
      _photoUrlCtrl.clear();
    });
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

  void _clearServerError(List<String> keys) {
    if (keys.any(_serverErrors.containsKey) || _generalError != null) {
      setState(() {
        for (final k in keys) {
          _serverErrors.remove(k);
        }
        if (_serverErrors.isEmpty) _generalError = null;
      });
    }
  }

  String? _firstServerError(List<String> keys) {
    for (final k in keys) {
      final err = _serverErrors[k];
      if (err != null && err.isNotEmpty) return err;
    }
    return null;
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _serverErrors = {};
      _generalError = null;
    });
    if (!_formKey.currentState!.validate()) return;
    final price = int.tryParse(_priceCtrl.text.trim()) ?? 0;
    if (price < 100) return;

    setState(() => _saving = true);
    String? errMsg;
    Map<String, String> fieldErrs = const {};
    final ok = await widget.controller.saveProductAsync(
      editId: widget.editProduct?.id,
      barcode: _barcodeCtrl.text.trim(),
      name: _nameCtrl.text.trim(),
      category: _category,
      saleType: _saleType,
      unit: _unitCtrl.text.trim(),
      price: price,
      sku: _skuCtrl.text.trim(),
      image: _effectiveImage,
      onValidationError: (msg, errs) {
        errMsg = msg;
        fieldErrs = errs;
      },
    );

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = false;
      _serverErrors = Map<String, String>.from(fieldErrs);
      _generalError = fieldErrs.isEmpty ? errMsg : null;
    });
  }

  InputDecoration _fieldDecoration({
    required String hint,
    String? errorText,
  }) {
    return InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: const TextStyle(color: PosColors.textMuted, fontSize: 13),
      errorText: errorText,
      errorMaxLines: 2,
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
        borderSide: const BorderSide(color: PosColors.danger, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: PosColors.danger, width: 1.8),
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
            if (_generalError != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: PosColors.dangerSoft,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: PosColors.dangerBorder),
                ),
                child: Text(
                  _generalError!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: PosColors.danger,
                  ),
                ),
              ),
            ],
            _FieldLabel('Barcode Produk (opsional, otomatis jika kosong)'),
            const SizedBox(height: 5),
            TextFormField(
              key: const ValueKey('input_product_barcode'),
              controller: _barcodeCtrl,
              onChanged: (_) => _clearServerError(const ['barcode']),
              style: PosTheme.monoStyle(fontSize: 13),
              decoration: _fieldDecoration(
                hint: 'Scan barcode kemasan atau kosongkan untuk otomatis',
                errorText: _firstServerError(const ['barcode']),
              ),
            ),
            const SizedBox(height: 12),

            _FieldLabel('Nama Produk *'),
            const SizedBox(height: 5),
            TextFormField(
              key: const ValueKey('input_product_name'),
              controller: _nameCtrl,
              onChanged: (_) => _clearServerError(const ['nama']),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nama produk wajib diisi' : null,
              style: const TextStyle(fontSize: 13.5),
              decoration: _fieldDecoration(
                hint: 'Contoh: Buncis Segar / Kecap Manis 275ml',
                errorText: _firstServerError(const ['nama']),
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
                        isExpanded: true,
                        decoration: _fieldDecoration(hint: ''),
                        items: const [
                          DropdownMenuItem(
                            value: 'sayur',
                            child: Text(
                              'Sayur Segar',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'buah-umbi',
                            child: Text(
                              'Buah & Umbi',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'lauk',
                            child: Text(
                              'Lauk & Segar',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'sembako',
                            child: Text(
                              'Sembako & Retail',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'minuman',
                            child: Text(
                              'Minuman & Lainnya',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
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
                        isExpanded: true,
                        decoration: _fieldDecoration(hint: ''),
                        items: const [
                          DropdownMenuItem(
                            value: SaleType.unit,
                            child: Text(
                              'Satuan (pcs / ikat)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: SaleType.weight,
                            child: Text(
                              'Timbangan (per kg)',
                              overflow: TextOverflow.ellipsis,
                            ),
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
                        key: const ValueKey('input_product_unit'),
                        controller: _unitCtrl,
                        readOnly: _saleType == SaleType.weight,
                        onChanged: (_) => _clearServerError(
                          const ['satuan_kecil', 'satuan_besar'],
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                        style: const TextStyle(fontSize: 13.5),
                        decoration: _fieldDecoration(
                          hint: 'pcs / ikat / kg',
                          errorText: _firstServerError(
                            const ['satuan_kecil', 'satuan_besar'],
                          ),
                        ),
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
                        key: const ValueKey('input_product_price'),
                        controller: _priceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          signed: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[-0-9]')),
                        ],
                        onChanged: (_) => _clearServerError(
                          const ['harga_ritel', 'harga_grosir', 'harga_beli'],
                        ),
                        validator: (v) {
                          final raw = v?.trim() ?? '';
                          if (raw.isEmpty) return 'Harga wajib diisi';
                          final n = int.tryParse(raw);
                          if (n == null) return 'Masukkan angka harga yang valid';
                          if (n < 0) return 'Harga tidak boleh negatif';
                          if (n < 100) return 'Minimal Rp 100';
                          return null;
                        },
                        style: PosTheme.numStyle(fontSize: 13.5),
                        decoration: _fieldDecoration(
                          hint: '12000',
                          errorText: _firstServerError(
                            const ['harga_ritel', 'harga_grosir', 'harga_beli'],
                          ),
                        ),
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

            // Optional Photo Uploader (Local File OR URL)
            _FieldLabel('Foto Produk (Opsional — Unggah File atau URL)'),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: PosColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: PosColors.borderStrong),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ListenableBuilder(
                    listenable: Listenable.merge([_nameCtrl, _photoUrlCtrl]),
                    builder: (_, _) => ProductAvatar(
                      name: _nameCtrl.text.trim().isEmpty
                          ? 'PR'
                          : _nameCtrl.text.trim(),
                      category: _category,
                      imageUrl: _effectiveImage,
                      size: 64,
                      borderRadius: 12,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            PosSecondaryBtn(
                              label: _pickingFile
                                  ? 'Membuka...'
                                  : 'Unggah Foto',
                              icon: Icons.upload_rounded,
                              onTap: _pickingFile ? null : _pickImageFile,
                            ),
                            ListenableBuilder(
                              listenable: _photoUrlCtrl,
                              builder: (_, _) {
                                if (_effectiveImage.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                return PosGhostBtn(
                                  label: 'Hapus Foto',
                                  onTap: _clearPhoto,
                                );
                              },
                            ),
                          ],
                        ),
                        if (_localFilePath.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: PosColors.primarySoft,
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: PosColors.primaryBorder,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.image_outlined,
                                  size: 13.5,
                                  color: PosColors.primary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _fileBasename(_localFilePath),
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: PosColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 7),
                        TextFormField(
                          controller: _photoUrlCtrl,
                          onChanged: (val) {
                            if (val.trim().isNotEmpty &&
                                _localFilePath.isNotEmpty) {
                              setState(() => _localFilePath = '');
                            }
                          },
                          style: const TextStyle(fontSize: 12),
                          decoration: _fieldDecoration(
                            hint: 'Atau tempel tautan URL foto (opsional)',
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
      ),
      footerActions: [
        PosGhostBtn(
          label: 'Batal',
          onTap: _saving ? null : () => Navigator.of(context).pop(),
        ),
        PosPrimaryBtn(
          label: _saving
              ? 'Menyimpan...'
              : (_isEditing ? 'Simpan Perubahan' : 'Simpan Produk'),
          onTap: _saving ? null : _submit,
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
