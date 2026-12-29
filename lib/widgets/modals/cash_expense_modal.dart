import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import '../smooth_scroll_view.dart';
import 'modal_shell.dart';

class CashExpenseModal extends StatefulWidget {
  final PosController controller;

  const CashExpenseModal({super.key, required this.controller});

  @override
  State<CashExpenseModal> createState() => _CashExpenseModalState();
}

class _CashExpenseModalState extends State<CashExpenseModal> {
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();

  int _tab = 0; // 0 = Catat Pengeluaran, 1 = Daftar Pengeluaran
  String? _selectedCategoryId;
  String? _selectedMethodId;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final ctrl = widget.controller;
    if (ctrl.expenseCategories.isNotEmpty) {
      _selectedCategoryId = ctrl.expenseCategories.first.id;
    }
    final cashMethod = ctrl.paymentMethods.firstWhere(
      (m) => m.isCash,
      orElse: () => ctrl.paymentMethods.first,
    );
    _selectedMethodId = cashMethod.id;
    ctrl.refreshCashExpenses();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final amount = int.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      setState(() => _error = 'Masukkan nominal pengeluaran yang valid.');
      return;
    }
    final catId =
        _selectedCategoryId != null ? int.tryParse(_selectedCategoryId!) : null;
    final methodId =
        _selectedMethodId != null ? int.tryParse(_selectedMethodId!) : null;

    if (catId == null && !widget.controller.isDemoMode) {
      setState(() => _error = 'Pilih kategori biaya terlebih dahulu.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.controller.createCashExpenseAsync(
        date: DateTime.now(),
        categoryId: catId ?? 1,
        amount: amount,
        description: _descCtrl.text.trim(),
        paymentMethodId: methodId ?? 1,
      );
      if (!mounted) return;
      _amountCtrl.clear();
      _descCtrl.clear();
      setState(() {
        _submitting = false;
        _tab = 1;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error =
            e.toString().replaceFirst(RegExp(r'^ApiException\(\d*\):\s*'), '');
      });
    }
  }

  Future<void> _cancelExpense(CashExpenseRecord exp) async {
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Batalkan Pengeluaran?',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: reasonCtrl,
          decoration: const InputDecoration(
            hintText: 'Alasan pembatalan *',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          PosGhostBtn(
            label: 'Batal',
            onTap: () => Navigator.of(ctx).pop(),
          ),
          PosDangerBtn(
            label: 'Batalkan Biaya',
            icon: Icons.cancel_outlined,
            onTap: () {
              if (reasonCtrl.text.trim().isNotEmpty) {
                Navigator.of(ctx).pop(reasonCtrl.text.trim());
              }
            },
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
    if (reason != null && reason.isNotEmpty) {
      try {
        await widget.controller.cancelCashExpenseAsync(exp.id, reason: reason);
      } catch (e) {
        if (!mounted) return;
        setState(
          () => _error = e
              .toString()
              .replaceFirst(RegExp(r'^ApiException\(\d*\):\s*'), ''),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final categories = ctrl.expenseCategories;
        final isCashOnly = ctrl.requiresOpenShift;
        final allowedMethods = isCashOnly
            ? ctrl.paymentMethods.where((m) => m.isCash).toList()
            : ctrl.paymentMethods;

        return PosModalShell(
          maxWidth: 560,
          titleWidget: PosModalTitle(
            title: 'Pengeluaran Laci Kasir',
            subtitle: isCashOnly
                ? 'Catat biaya operasional tunai dari laci shift aktif'
                : 'Catat & pantau biaya operasional kios',
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: PosColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: PosColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _ExpTab(
                        label: 'Catat Pengeluaran',
                        active: _tab == 0,
                        onTap: () => setState(() => _tab = 0),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _ExpTab(
                        label: 'Daftar (${ctrl.cashExpenses.length})',
                        active: _tab == 1,
                        onTap: () {
                          setState(() => _tab = 1);
                          ctrl.refreshCashExpenses();
                        },
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null)
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: PosColors.dangerSoft,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: PosColors.dangerBorder),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: PosColors.danger,
                    ),
                  ),
                ),
              if (_tab == 0)
                _buildForm(categories, allowedMethods, isCashOnly)
              else
                _buildList(ctrl.cashExpenses, ctrl.canCancelExpense),
            ],
          ),
          footerActions: [
            PosGhostBtn(
              label: 'Tutup',
              onTap: () => Navigator.of(context).pop(),
            ),
            if (_tab == 0)
              PosPrimaryBtn(
                label: _submitting ? 'Menyimpan...' : 'Simpan Pengeluaran',
                icon: Icons.check_rounded,
                onTap: _submitting ? null : _submit,
              ),
          ],
        );
      },
    );
  }

  Widget _buildForm(
    List<ExpenseCategory> categories,
    List<PaymentMethodOption> methods,
    bool isCashOnly,
  ) {
    final effectiveCat =
        categories.any((c) => c.id == _selectedCategoryId)
            ? _selectedCategoryId
            : (categories.isNotEmpty ? categories.first.id : null);
    final effectiveMethod =
        methods.any((m) => m.id == _selectedMethodId)
            ? _selectedMethodId
            : (methods.isNotEmpty ? methods.first.id : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Kategori Biaya *',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: PosColors.textSecondary,
          ),
        ),
        const SizedBox(height: 5),
        DropdownButtonFormField<String>(
          initialValue: effectiveCat,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: PosColors.surfaceSubtle,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: PosColors.borderStrong),
            ),
          ),
          items: categories
              .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
              .toList(),
          onChanged: (v) => setState(() => _selectedCategoryId = v),
        ),
        const SizedBox(height: 11),
        const Text(
          'Nominal (Rp) *',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: PosColors.textSecondary,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          key: const ValueKey('input_expense_amount'),
          controller: _amountCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: PosTheme.numStyle(fontSize: 18, fontWeight: FontWeight.w800),
          decoration: InputDecoration(
            prefixText: 'Rp ',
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
              borderSide: const BorderSide(color: PosColors.primary, width: 1.6),
            ),
          ),
        ),
        const SizedBox(height: 11),
        const Text(
          'Metode Pembayaran',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: PosColors.textSecondary,
          ),
        ),
        const SizedBox(height: 5),
        DropdownButtonFormField<String>(
          initialValue: effectiveMethod,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: PosColors.surfaceSubtle,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: PosColors.borderStrong),
            ),
          ),
          items: methods
              .map((m) => DropdownMenuItem(value: m.id, child: Text(m.name)))
              .toList(),
          onChanged: isCashOnly
              ? null
              : (v) => setState(() => _selectedMethodId = v),
        ),
        const SizedBox(height: 11),
        const Text(
          'Keterangan (Opsional)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: PosColors.textSecondary,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: _descCtrl,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Contoh: Beli plastik kresek & es batu',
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
          ),
        ),
      ],
    );
  }

  Widget _buildList(List<CashExpenseRecord> list, bool canCancel) {
    if (list.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 34),
        child: Center(
          child: Text(
            'Belum ada catatan pengeluaran',
            style: TextStyle(fontSize: 13, color: PosColors.textSecondary),
          ),
        ),
      );
    }
    return SizedBox(
      height: 290,
      child: SmoothWheelScroll(
        builder: (context, scrollCtrl) => ListView.separated(
          controller: scrollCtrl,
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, idx) {
            final exp = list[idx];
            return Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: exp.isCancelled
                    ? PosColors.dangerSoft.withValues(alpha: 0.45)
                    : PosColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: exp.isCancelled
                      ? PosColors.dangerBorder
                      : PosColors.border,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              exp.categoryName,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (exp.isCancelled) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: PosColors.dangerSoft,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'Dibatalkan',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.danger,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          '${exp.date} • ${exp.paymentMethodName} • ${exp.userName}${exp.description.isNotEmpty ? ' • ${exp.description}' : ''}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: PosColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatRupiah(exp.amount),
                    style: PosTheme.numStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: exp.isCancelled
                          ? PosColors.textMuted
                          : PosColors.danger,
                    ),
                  ),
                  if (canCancel && exp.canCancel && !exp.isCancelled) ...[
                    const SizedBox(width: 6),
                    PosGhostBtn(
                      label: 'Batal',
                      onTap: () => _cancelExpense(exp),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ExpTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ExpTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 34,
          decoration: BoxDecoration(
            color: active ? PosColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : PosColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
