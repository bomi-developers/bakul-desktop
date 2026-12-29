import 'package:material_ui/material_ui.dart';
import '../../models/pos_models.dart';
import '../../services/api_exception.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import '../smooth_scroll_view.dart';
import 'modal_shell.dart';

class CustomerPickerModal extends StatefulWidget {
  final PosController controller;

  const CustomerPickerModal({super.key, required this.controller});

  @override
  State<CustomerPickerModal> createState() => _CustomerPickerModalState();
}

class _CustomerPickerModalState extends State<CustomerPickerModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _addressCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  String _query = '';
  bool _formMode = false;
  bool _saving = false;
  Customer? _editingCustomer;
  String? _formError;
  Map<String, String> _fieldErrors = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _openForm({Customer? edit}) {
    setState(() {
      _formMode = true;
      _editingCustomer = edit;
      _formError = null;
      _fieldErrors = {};
      _nameCtrl.text = edit?.name ?? '';
      _phoneCtrl.text = edit?.phone ?? '';
      _addressCtrl.text = edit?.address ?? '';
      _noteCtrl.text = edit?.note ?? '';
    });
  }

  void _closeForm() {
    setState(() {
      _formMode = false;
      _editingCustomer = null;
      _formError = null;
      _fieldErrors = {};
    });
  }

  Future<void> _saveCustomer() async {
    if (_saving) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() {
        _formError = null;
        _fieldErrors = {'nama': 'Nama customer wajib diisi.'};
      });
      return;
    }

    setState(() {
      _saving = true;
      _formError = null;
      _fieldErrors = {};
    });
    try {
      await widget.controller.saveCustomerAsync(
        editId: _editingCustomer?.id,
        name: name,
        phone: _phoneCtrl.text,
        address: _addressCtrl.text,
        note: _noteCtrl.text,
        selectAfterSave: true,
      );
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      final errs = e.flatFieldErrors;
      setState(() {
        _saving = false;
        _fieldErrors = Map<String, String>.from(errs);
        _formError = errs.isEmpty ? e.detailedMessage : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _formError = e.toString().replaceFirst(RegExp(r'^ApiException\(\d*\):\s*'), '').trim();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final selectedId = ctrl.selectedCustomer?.id;
    final q = _query.trim().toLowerCase();
    final filtered = ctrl.customers.where((c) {
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.phone.toLowerCase().contains(q) ||
          c.address.toLowerCase().contains(q);
    }).toList();

    return PosModalShell(
      maxWidth: 560,
      titleWidget: PosModalTitle(
        title: _formMode
            ? (_editingCustomer == null
                ? 'Tambah Customer Baru'
                : 'Edit Data Customer')
            : 'Pilih & Kelola Customer',
        subtitle: _formMode
            ? 'Data customer ritel untuk pencatatan transaksi (in-memory UI)'
            : 'Opsional saat checkout — Pelanggan Umum tetap menjadi default',
      ),
      body: _formMode
          ? _buildFormBody()
          : _buildListBody(ctrl, filtered, selectedId),
      footerActions: _formMode
          ? [
              PosGhostBtn(
                label: 'Kembali ke Daftar',
                onTap: _saving ? null : _closeForm,
              ),
              PosPrimaryBtn(
                label: _saving
                    ? 'Menyimpan...'
                    : (_editingCustomer == null
                        ? 'Simpan & Pilih Customer'
                        : 'Simpan Perubahan'),
                icon: Icons.check_rounded,
                onTap: _saving ? null : _saveCustomer,
              ),
            ]
          : [
              PosGhostBtn(
                label: 'Tutup',
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
    );
  }

  Widget _buildListBody(
    PosController ctrl,
    List<Customer> filtered,
    String? selectedId,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Search + Add Button Row
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 40,
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: PosColors.textMuted,
                    ),
                    hintText: 'Cari nama, no. HP, atau alamat customer...',
                    hintStyle: const TextStyle(
                      color: PosColors.textMuted,
                      fontSize: 12.5,
                    ),
                    filled: true,
                    fillColor: PosColors.surfaceSubtle,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: PosColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: PosColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            PosPrimaryBtn(
              label: 'Tambah',
              icon: Icons.person_add_alt_1_rounded,
              onTap: () => _openForm(),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Default Walk-in Option: Pelanggan Umum
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              ctrl.selectCustomer(null);
              Navigator.of(context).pop();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              decoration: BoxDecoration(
                color: selectedId == null
                    ? PosColors.primarySoft
                    : PosColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: selectedId == null
                      ? PosColors.primary
                      : PosColors.border,
                  width: selectedId == null ? 1.6 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: selectedId == null
                          ? PosColors.primary
                          : PosColors.surface,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.groups_2_outlined,
                      size: 18,
                      color: selectedId == null
                          ? Colors.white
                          : PosColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pelanggan Umum (Default)',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: PosColors.text,
                          ),
                        ),
                        Text(
                          'Checkout cepat tanpa memilih data customer terdaftar',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: PosColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selectedId == null)
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 19,
                      color: PosColors.primary,
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Registered Customers List
        Container(
          height: 264,
          decoration: BoxDecoration(
            color: PosColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: PosColors.border),
          ),
          clipBehavior: Clip.hardEdge,
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Customer tidak ditemukan',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: PosColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      PosSecondaryBtn(
                        label: 'Tambah Customer Baru',
                        icon: Icons.add_rounded,
                        onTap: () => _openForm(),
                      ),
                    ],
                  ),
                )
              : SmoothWheelScroll(
                  builder: (context, scrollCtrl) => ListView.builder(
                    controller: scrollCtrl,
                    itemExtent: 66,
                    addAutomaticKeepAlives: false,
                    addSemanticIndexes: false,
                    scrollCacheExtent: const ScrollCacheExtent.pixels(140),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final cust = filtered[index];
                      final isSelected = selectedId == cust.id;
                      return DecoratedBox(
                        decoration: BoxDecoration(
                          color: isSelected
                              ? PosColors.primarySoft.withValues(alpha: 0.6)
                              : PosColors.surface,
                          border: const Border(
                            bottom: BorderSide(color: PosColors.border),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      ctrl.selectCustomer(cust);
                                      Navigator.of(context).pop();
                                    },
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? PosColors.primary
                                                : PosColors.primarySoft,
                                            borderRadius:
                                                BorderRadius.circular(9),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            getInitials(cust.name),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: isSelected
                                                  ? Colors.white
                                                  : PosColors.primary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                cust.name,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: PosColors.text,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                [
                                                  if (cust.phone.isNotEmpty)
                                                    cust.phone,
                                                  if (cust.address.isNotEmpty)
                                                    cust.address,
                                                ].join(' • '),
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  color:
                                                      PosColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Tooltip(
                                message: 'Edit data customer',
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _openForm(edit: cust),
                                    child: Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: PosColors.surfaceSubtle,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: PosColors.border,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.edit_outlined,
                                        size: 15,
                                        color: PosColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (ctrl.canDeleteCustomer) ...[
                                const SizedBox(width: 5),
                                Tooltip(
                                  message: 'Hapus customer',
                                  child: MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () async {
                                        final ok = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const Text(
                                              'Hapus Customer?',
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            content: Text(
                                              'Hapus "${cust.name}" dari master customer?',
                                            ),
                                            actions: [
                                              PosGhostBtn(
                                                label: 'Batal',
                                                onTap: () =>
                                                    Navigator.of(ctx).pop(false),
                                              ),
                                              PosDangerBtn(
                                                label: 'Hapus',
                                                icon: Icons.delete_outline_rounded,
                                                onTap: () =>
                                                    Navigator.of(ctx).pop(true),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (ok == true) {
                                          await ctrl.deleteCustomerAsync(cust);
                                          if (mounted) setState(() {});
                                        }
                                      },
                                      child: Container(
                                        width: 30,
                                        height: 30,
                                        decoration: BoxDecoration(
                                          color: PosColors.dangerSoft,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: PosColors.dangerBorder,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 15,
                                          color: PosColors.danger,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildFormBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_formError != null) ...[
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: PosColors.dangerSoft,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: PosColors.dangerBorder),
            ),
            child: Text(
              _formError!,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: PosColors.danger,
              ),
            ),
          ),
        ],
        _CustomerInput(
          key: const ValueKey('input_customer_name'),
          label: 'Nama Customer *',
          hint: 'Contoh: Ibu Dewi / Warung Padang Sederhana',
          controller: _nameCtrl,
          errorText: _fieldErrors['nama'],
          onChanged: (_) {
            if (_fieldErrors.containsKey('nama')) {
              setState(() => _fieldErrors.remove('nama'));
            }
          },
        ),
        const SizedBox(height: 11),
        _CustomerInput(
          key: const ValueKey('input_customer_phone'),
          label: 'No. HP / WhatsApp',
          hint: 'Contoh: 0812-3456-7890',
          controller: _phoneCtrl,
          errorText: _fieldErrors['no_hp'],
          onChanged: (_) {
            if (_fieldErrors.containsKey('no_hp')) {
              setState(() => _fieldErrors.remove('no_hp'));
            }
          },
        ),
        const SizedBox(height: 11),
        _CustomerInput(
          key: const ValueKey('input_customer_address'),
          label: 'Alamat',
          hint: 'Contoh: Jl. Pasar Baru No. 25',
          controller: _addressCtrl,
          errorText: _fieldErrors['alamat'],
          onChanged: (_) {
            if (_fieldErrors.containsKey('alamat')) {
              setState(() => _fieldErrors.remove('alamat'));
            }
          },
        ),
        const SizedBox(height: 11),
        _CustomerInput(
          key: const ValueKey('input_customer_note'),
          label: 'Catatan (Opsional)',
          hint: 'Contoh: Pelanggan tetap harian',
          controller: _noteCtrl,
          errorText: _fieldErrors['catatan'],
          onChanged: (_) {
            if (_fieldErrors.containsKey('catatan')) {
              setState(() => _fieldErrors.remove('catatan'));
            }
          },
          onSubmitted: _saveCustomer,
        ),
      ],
    );
  }
}

class _CustomerInput extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;

  const _CustomerInput({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.errorText,
    this.onChanged,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: PosColors.textSecondary,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          onChanged: onChanged,
          onSubmitted: onSubmitted != null ? (_) => onSubmitted!() : null,
          style: const TextStyle(fontSize: 13.5),
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            hintStyle: const TextStyle(
              color: PosColors.textMuted,
              fontSize: 12.5,
            ),
            errorText: errorText,
            errorMaxLines: 2,
            filled: true,
            fillColor: PosColors.surfaceSubtle,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: PosColors.borderStrong),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: PosColors.primary,
                width: 1.6,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: PosColors.danger,
                width: 1.5,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: PosColors.danger,
                width: 1.8,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
