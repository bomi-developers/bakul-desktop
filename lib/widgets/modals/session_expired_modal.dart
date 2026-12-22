import 'package:material_ui/material_ui.dart';
import '../../theme/pos_theme.dart';
import 'modal_shell.dart';

class SessionExpiredModal extends StatelessWidget {
  final VoidCallback onRelogin;

  const SessionExpiredModal({super.key, required this.onRelogin});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: PosModalShell(
        maxWidth: 430,
        showCloseButton: false,
        titleWidget: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: PosColors.dangerSoft,
                borderRadius: BorderRadius.circular(11),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.lock_clock_rounded,
                size: 21,
                color: PosColors.danger,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: PosModalTitle(
                title: 'Sesi Berakhir (401)',
                subtitle: 'Token login tidak berlaku atau sesi telah kedaluwarsa',
              ),
            ),
          ],
        ),
        body: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: PosColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: PosColors.border),
          ),
          child: const Text(
            'Demi keamanan transaksi kios, sesi login Anda telah berakhir. Silakan login kembali untuk melanjutkan aktivitas kasir.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: PosColors.textSecondary,
            ),
          ),
        ),
        footerActions: [
          PosPrimaryBtn(
            label: 'Login Kembali',
            icon: Icons.login_rounded,
            onTap: () {
              Navigator.of(context).pop();
              onRelogin();
            },
          ),
        ],
      ),
    );
  }
}
