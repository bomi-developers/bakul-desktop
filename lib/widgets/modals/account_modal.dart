import 'package:material_ui/material_ui.dart';
import '../../models/pos_models.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import 'modal_shell.dart';

class AccountModal extends StatefulWidget {
  final PosController controller;
  final VoidCallback onChangeKios;

  const AccountModal({
    super.key,
    required this.controller,
    required this.onChangeKios,
  });

  @override
  State<AccountModal> createState() => _AccountModalState();
}

class _AccountModalState extends State<AccountModal> {
  int _tab = 0; // 0 = Info Pegawai, 1 = Ganti Password
  final TextEditingController _oldPassCtrl = TextEditingController();
  final TextEditingController _newPassCtrl = TextEditingController();
  final TextEditingController _confirmPassCtrl = TextEditingController();
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _savingPassword = false;
  String? _passError;
  String? _passSuccess;

  @override
  void dispose() {
    _oldPassCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitPassword() async {
    if (_savingPassword) return;
    setState(() {
      _savingPassword = true;
      _passError = null;
      _passSuccess = null;
    });
    final err = await widget.controller.changePasswordAsync(
      oldPassword: _oldPassCtrl.text,
      newPassword: _newPassCtrl.text,
      confirmPassword: _confirmPassCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _savingPassword = false;
      _passError = err;
      _passSuccess = err == null ? 'Password berhasil diubah.' : null;
      if (err == null) {
        _oldPassCtrl.clear();
        _newPassCtrl.clear();
        _confirmPassCtrl.clear();
      }
    });
  }

  Future<void> _logout() async {
    final hasCart = widget.controller.cart.isNotEmpty;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, size: 20, color: PosColors.danger),
            SizedBox(width: 8),
            Text(
              'Keluar dari Akun?',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ],
        ),
        content: Text(
          hasCart
              ? 'Masih ada item di keranjang belanja yang belum dibayar. Yakin ingin keluar dari sesi kasir sekarang?'
              : 'Sesi login Anda pada perangkat ini akan diakhiri. Antrean transaksi offline lokal tetap tersimpan aman.',
          style: const TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: PosColors.textSecondary,
          ),
        ),
        actions: [
          PosGhostBtn(
            label: 'Batal',
            onTap: () => Navigator.of(ctx).pop(false),
          ),
          PosDangerBtn(
            key: const ValueKey('btn_confirm_logout'),
            label: 'Ya, Keluar',
            icon: Icons.logout_rounded,
            onTap: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    Navigator.of(context).pop();
    widget.controller.logout();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final user = ctrl.currentUser;
    if (user == null) return const SizedBox.shrink();

    final isAdmin = user.role == UserRole.admin;
    final roleBg = isAdmin ? const Color(0xFFEBF0FF) : PosColors.primarySoft;
    final roleFg = isAdmin ? const Color(0xFF1D4ED8) : PosColors.primary;

    return PosModalShell(
      maxWidth: 500,
      titleWidget: const PosModalTitle(
        title: 'Akun Saya',
        subtitle: 'Informasi pegawai aktif, keamanan akun, dan sesi login',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Profile Summary Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PosColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PosColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: PosColors.primary,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    getInitials(user.name),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              user.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: PosColors.text,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: roleBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              user.role.label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: roleFg,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '@${user.username} • ${user.email}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: PosColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Inner Tab Switcher: Info Pegawai | Ganti Password
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: PosColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: PosColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _AccountTabBtn(
                    label: 'Info Pegawai',
                    icon: Icons.badge_outlined,
                    active: _tab == 0,
                    onTap: () => setState(() => _tab = 0),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _AccountTabBtn(
                    label: 'Ganti Password',
                    icon: Icons.lock_reset_rounded,
                    active: _tab == 1,
                    onTap: () => setState(() => _tab = 1),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (_tab == 0) ...[
            _InfoRow(
              icon: ctrl.isBoundToGudang
                  ? Icons.warehouse_outlined
                  : Icons.storefront_outlined,
              label: ctrl.isBoundToGudang ? 'Gudang Aktif' : 'Kios Aktif',
              value: ctrl.isUnassignedLocation
                  ? 'Belum ditempatkan (hubungi admin)'
                  : (ctrl.activeKios != null
                      ? '${ctrl.activeKios!.name} (${ctrl.activeKios!.code})'
                      : 'Belum dipilih'),
              badgeLabel: !ctrl.canSwitchKios
                  ? (ctrl.isUnassignedLocation ? 'Belum Diatur' : 'Terkunci')
                  : null,
              actionLabel: ctrl.canSwitchKios ? 'Ganti' : null,
              onAction: ctrl.canSwitchKios
                  ? () {
                      Navigator.of(context).pop();
                      widget.onChangeKios();
                    }
                  : null,
            ),
            const SizedBox(height: 8),
            _InfoRow(
              icon: Icons.phone_outlined,
              label: 'No. Telepon',
              value: user.phone,
            ),
            const SizedBox(height: 8),
            _InfoRow(
              icon: Icons.access_time_rounded,
              label: 'Waktu Login',
              value: ctrl.loggedInAt != null
                  ? formatReceiptDate(ctrl.loggedInAt!)
                  : '-',
            ),
            const SizedBox(height: 8),
            _InfoRow(
              icon: Icons.wifi_rounded,
              label: 'Status Koneksi',
              value: ctrl.connectionStatus == ConnectionStatus.offline
                  ? 'Disconnected'
                  : 'Connected',
            ),
          ] else ...[
            if (_passError != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: PosColors.dangerSoft,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: PosColors.dangerBorder),
                ),
                child: Text(
                  _passError!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: PosColors.danger,
                  ),
                ),
              ),
            ],
            if (_passSuccess != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: PosColors.primarySoft,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: PosColors.primaryBorder),
                ),
                child: Text(
                  _passSuccess!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: PosColors.primary,
                  ),
                ),
              ),
            ],
            _PasswordField(
              label: 'Password Lama',
              controller: _oldPassCtrl,
              obscure: _obscureOld,
              onToggleObscure: () =>
                  setState(() => _obscureOld = !_obscureOld),
            ),
            const SizedBox(height: 10),
            _PasswordField(
              label: 'Password Baru',
              controller: _newPassCtrl,
              obscure: _obscureNew,
              onToggleObscure: () =>
                  setState(() => _obscureNew = !_obscureNew),
            ),
            const SizedBox(height: 10),
            _PasswordField(
              label: 'Konfirmasi Password Baru',
              controller: _confirmPassCtrl,
              obscure: _obscureNew,
              onToggleObscure: () =>
                  setState(() => _obscureNew = !_obscureNew),
              onSubmitted: _submitPassword,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: PosPrimaryBtn(
                label: _savingPassword ? 'Menyimpan...' : 'Simpan Password Baru',
                icon: Icons.check_rounded,
                onTap: _savingPassword ? null : _submitPassword,
              ),
            ),
          ],
        ],
      ),
      footerActions: [
        OutlinedButton.icon(
          key: const ValueKey('btn_account_logout'),
          onPressed: _logout,
          style: OutlinedButton.styleFrom(
            backgroundColor: PosColors.dangerSoft,
            foregroundColor: PosColors.danger,
            side: const BorderSide(color: PosColors.dangerBorder),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            minimumSize: const Size(0, 40),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: const Icon(Icons.logout_rounded, size: 16),
          label: const Text(
            'Logout',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
        ),
        PosGhostBtn(
          label: 'Tutup',
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _AccountTabBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _AccountTabBtn({
    required this.label,
    required this.icon,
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
          height: 36,
          decoration: BoxDecoration(
            color: active ? PosColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: active ? Colors.white : PosColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : PosColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? badgeLabel;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.badgeLabel,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: PosColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: PosColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: PosColors.textMuted),
          const SizedBox(width: 10),
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: PosColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: PosColors.text,
              ),
            ),
          ),
          if (badgeLabel != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: PosColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: PosColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 12,
                    color: PosColors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    badgeLabel!,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: PosColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ] else if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 8),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: onAction,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: PosColors.primarySoft,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: PosColors.primaryBorder),
                  ),
                  child: Text(
                    actionLabel!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: PosColors.primary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PasswordField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool obscure;
  final VoidCallback onToggleObscure;
  final VoidCallback? onSubmitted;

  const _PasswordField({
    required this.label,
    required this.controller,
    required this.obscure,
    required this.onToggleObscure,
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
          obscureText: obscure,
          onSubmitted: onSubmitted != null ? (_) => onSubmitted!() : null,
          style: const TextStyle(fontSize: 13.5),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: PosColors.surfaceSubtle,
            suffixIcon: IconButton(
              onPressed: onToggleObscure,
              icon: Icon(
                obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 17,
                color: PosColors.textMuted,
              ),
            ),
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
          ),
        ),
      ],
    );
  }
}
