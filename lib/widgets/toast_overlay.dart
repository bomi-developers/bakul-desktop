import 'package:material_ui/material_ui.dart';
import '../models/pos_models.dart';
import '../theme/pos_theme.dart';

class ToastOverlay extends StatelessWidget {
  final List<PosToastMessage> toasts;
  final ValueChanged<int> onDismiss;

  const ToastOverlay({
    super.key,
    required this.toasts,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    if (toasts.isEmpty) return const SizedBox.shrink();

    return Positioned(
      left: 0,
      right: 0,
      bottom: 22,
      child: IgnorePointer(
        ignoring: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: toasts.map((toast) {
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: toast.isError ? PosColors.dangerDark : PosColors.text,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: PosTheme.shadowMd,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        toast.isError
                            ? Icons.error_outline_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 16,
                        color: toast.isError
                            ? const Color(0xFFFCA5A5)
                            : const Color(0xFF86EFAC),
                      ),
                      const SizedBox(width: 9),
                      Flexible(
                        child: Text(
                          toast.message,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (toast.actionLabel != null &&
                          toast.onAction != null) ...[
                        const SizedBox(width: 12),
                        InkWell(
                          onTap: () {
                            onDismiss(toast.id);
                            toast.onAction!();
                          },
                          borderRadius: BorderRadius.circular(7),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              toast.actionLabel!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      Tooltip(
                        message: 'Tutup notifikasi',
                        child: InkWell(
                          key: ValueKey('btn_dismiss_toast_${toast.id}'),
                          onTap: () => onDismiss(toast.id),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              Icons.close_rounded,
                              size: 15,
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
