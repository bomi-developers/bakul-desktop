import 'package:material_ui/material_ui.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import 'modals/modal_shell.dart';

class ConnectionStatusPill extends StatefulWidget {
  final ConnectionStatus status;
  final bool compact;
  final VoidCallback onTap;

  const ConnectionStatusPill({
    super.key,
    required this.status,
    this.compact = false,
    required this.onTap,
  });

  @override
  State<ConnectionStatusPill> createState() => _ConnectionStatusPillState();
}

class _ConnectionStatusPillState extends State<ConnectionStatusPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color border, Color fg, Color dot) =
        switch (widget.status) {
      ConnectionStatus.online => (
          _hovered ? PosColors.primarySoft : PosColors.surface,
          PosColors.primaryBorder,
          PosColors.primaryDark,
          PosColors.emeraldLive,
        ),
      ConnectionStatus.loading => (
          const Color(0xFFEBF0FF),
          const Color(0xFFBFDBFE),
          const Color(0xFF1D4ED8),
          const Color(0xFF1D4ED8),
        ),
      ConnectionStatus.offline => (
          PosColors.dangerSoft,
          PosColors.dangerBorder,
          PosColors.danger,
          PosColors.danger,
        ),
      ConnectionStatus.sessionExpired => (
          PosColors.amberSoft,
          PosColors.amberBorder,
          PosColors.amber,
          PosColors.amber,
        ),
    };

    final label = switch (widget.status) {
      ConnectionStatus.online => 'Connected',
      ConnectionStatus.loading => 'Syncing...',
      ConnectionStatus.offline => 'Disconnected',
      ConnectionStatus.sessionExpired => 'Sesi 401',
    };

    return Tooltip(
      message: 'Status koneksi API & jaringan ($label). Klik untuk simulasi status.',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            key: const ValueKey('btn_connection_status'),
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.status == ConnectionStatus.loading)
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fg,
                    ),
                  )
                else
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: dot,
                      shape: BoxShape.circle,
                    ),
                  ),
                if (!widget.compact) ...[
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ConnectionStatusModal extends StatelessWidget {
  final PosController controller;

  const ConnectionStatusModal({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final status = controller.connectionStatus;
    final isConnected = status != ConnectionStatus.offline;
    return PosModalShell(
      maxWidth: 460,
      titleWidget: const PosModalTitle(
        title: 'Status Koneksi Jaringan & API',
        subtitle: 'Pantau status koneksi atau uji tampilan loading, terputus, dan sesi 401',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PosColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PosColors.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Status Saat Ini',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: PosColors.textSecondary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isConnected
                        ? PosColors.primarySoft
                        : PosColors.dangerSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isConnected
                          ? PosColors.primaryBorder
                          : PosColors.dangerBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: isConnected
                              ? PosColors.emeraldLive
                              : PosColors.danger,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isConnected ? 'Connected' : 'Disconnected',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isConnected
                              ? PosColors.primaryDark
                              : PosColors.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Simulasi Tampilan Status (Mode UI)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: PosColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PosSecondaryBtn(
                label: 'Connected',
                icon: Icons.wifi_rounded,
                onTap: () {
                  controller.setConnectionStatus(ConnectionStatus.online);
                  Navigator.of(context).pop();
                },
              ),
              PosSecondaryBtn(
                label: 'Loading / Sync',
                icon: Icons.sync_rounded,
                onTap: () {
                  Navigator.of(context).pop();
                  controller.simulateRefresh(
                    label: 'Sinkronisasi data kios selesai',
                  );
                },
              ),
              PosGhostBtn(
                label: 'Disconnected',
                onTap: () {
                  controller.setConnectionStatus(ConnectionStatus.offline);
                  Navigator.of(context).pop();
                },
              ),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  controller.triggerSessionExpired();
                },
                style: OutlinedButton.styleFrom(
                  backgroundColor: PosColors.dangerSoft,
                  foregroundColor: PosColors.danger,
                  side: const BorderSide(color: PosColors.dangerBorder),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  minimumSize: const Size(0, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.lock_clock_outlined, size: 15),
                label: const Text(
                  'Simulasi Sesi 401',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
      footerActions: [
        PosPrimaryBtn(
          label: 'Tutup',
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
