import 'package:material_ui/material_ui.dart';
import '../config/api_config.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';
import 'modals/modal_shell.dart';
import 'modals/server_settings_modal.dart';

class ConnectionStatusPill extends StatefulWidget {
  final ConnectionStatus status;
  final bool compact;
  final int pendingCount;
  final int failedCount;
  final VoidCallback onTap;

  const ConnectionStatusPill({
    super.key,
    required this.status,
    this.compact = false,
    this.pendingCount = 0,
    this.failedCount = 0,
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

    final totalQueue = widget.pendingCount + widget.failedCount;
    final tooltipText = totalQueue > 0
        ? 'Status API: $label • $totalQueue transaksi dalam antrean sinkronisasi'
        : 'Status koneksi API & jadwal refresh master ($label). Klik untuk detail sinkronisasi.';

    return Tooltip(
      message: tooltipText,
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
                if (totalQueue > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    key: const ValueKey('badge_sync_queue_count'),
                    height: 18,
                    constraints: const BoxConstraints(minWidth: 18),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: widget.failedCount > 0
                          ? PosColors.danger
                          : PosColors.amber,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$totalQueue',
                      style: PosTheme.numStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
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
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final status = controller.connectionStatus;
        final isConnected = status != ConnectionStatus.offline;
        final queue = controller.pendingTransactions;
        final pendingCount = controller.pendingTransactionCount;
        final failedCount = controller.failedTransactionCount;
        final lastSync = controller.lastMasterRefreshAt;
        final intervalMin = controller.masterRefreshMinutes;

        return PosModalShell(
          maxWidth: 560,
          titleWidget: const PosModalTitle(
            title: 'Status Koneksi & Sinkronisasi Offline',
            subtitle:
                'Antrean transaksi lokal, refresh data master berkala, dan koneksi server API',
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Server Status & URL Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: PosColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: PosColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Status API Server',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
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
                                status == ConnectionStatus.loading
                                    ? 'Syncing...'
                                    : (isConnected
                                        ? 'Connected'
                                        : 'Disconnected'),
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
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.dns_outlined,
                          size: 15,
                          color: PosColors.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            controller.serverUrl,
                            overflow: TextOverflow.ellipsis,
                            style: PosTheme.monoStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: PosColors.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () {
                              showPosModal<void>(
                                context: context,
                                builder: (_) => ServerSettingsModal(
                                  controller: controller,
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: PosColors.surface,
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(color: PosColors.borderStrong),
                              ),
                              child: const Text(
                                'Ubah URL',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: PosColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 2. Local Master Data Cache & Auto-Refresh Schedule
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: PosColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: PosColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.storage_rounded,
                          size: 16,
                          color: PosColors.primary,
                        ),
                        const SizedBox(width: 7),
                        const Expanded(
                          child: Text(
                            'Cache Data Master Lokal & Auto-Refresh',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: PosColors.text,
                            ),
                          ),
                        ),
                        PosSecondaryBtn(
                          label: 'Segarkan',
                          icon: Icons.refresh_rounded,
                          onTap: controller.isSyncing
                              ? null
                              : () => controller.refreshMasterDataNow(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      lastSync != null
                          ? 'Terakhir diperbarui: ${formatReceiptDate(lastSync)} • ${controller.products.length} produk, ${controller.customers.length} customer, ${controller.paymentMethods.length} metode bayar'
                          : 'Menggunakan cache lokal (${controller.products.length} produk, ${controller.customers.length} customer)',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: PosColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Interval Refresh Master Otomatis:',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: PosColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: ApiConfig.allowedRefreshIntervals.map((mins) {
                        final active = intervalMin == mins;
                        return MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () => controller.setMasterRefreshMinutes(mins),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? PosColors.primary
                                    : PosColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: active
                                      ? PosColors.primary
                                      : PosColors.border,
                                ),
                              ),
                              child: Text(
                                '$mins mnt',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: active
                                      ? Colors.white
                                      : PosColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 3. Offline Transaction Queue Section
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: PosColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: failedCount > 0
                        ? PosColors.dangerBorder
                        : (pendingCount > 0
                            ? PosColors.amberBorder
                            : PosColors.border),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          queue.isEmpty
                              ? Icons.cloud_done_outlined
                              : Icons.cloud_upload_outlined,
                          size: 16,
                          color: queue.isEmpty
                              ? PosColors.primary
                              : (failedCount > 0
                                  ? PosColors.danger
                                  : PosColors.amber),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            queue.isEmpty
                                ? 'Antrean Transaksi Offline (Kosong)'
                                : 'Antrean Transaksi Offline ($pendingCount menunggu, $failedCount gagal)',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: PosColors.text,
                            ),
                          ),
                        ),
                        if (queue.isNotEmpty)
                          PosPrimaryBtn(
                            label: 'Kirim Sekarang',
                            icon: Icons.sync_rounded,
                            onTap: controller.isSyncing
                                ? null
                                : () => controller.syncPendingQueueNow(),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (queue.isEmpty)
                      const Text(
                        'Semua transaksi kasir telah tersinkron dengan server backend.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: PosColors.textSecondary,
                        ),
                      )
                    else ...[
                      const SizedBox(height: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 160),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: queue.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            final tx = queue[idx];
                            final isFailed =
                                tx.syncStatus == TransactionSyncStatus.failed;
                            final localKey = tx.localId ?? tx.id;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isFailed
                                    ? PosColors.dangerSoft
                                    : PosColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: isFailed
                                      ? PosColors.dangerBorder
                                      : PosColors.border,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              tx.id,
                                              style: PosTheme.monoStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              formatRupiah(tx.total),
                                              style: PosTheme.numStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: PosColors.primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Text(
                                          isFailed && tx.syncError != null
                                              ? tx.syncError!
                                              : '${tx.syncStatus.label} • ${formatTimeId(tx.timestamp)} • ${tx.items.length} item',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: isFailed
                                                ? PosColors.danger
                                                : PosColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isFailed) ...[
                                    const SizedBox(width: 6),
                                    PosSecondaryBtn(
                                      label: 'Ulangi',
                                      onTap: () => controller
                                          .retryFailedTransaction(localKey),
                                    ),
                                    const SizedBox(width: 4),
                                    PosGhostBtn(
                                      label: 'Hapus',
                                      onTap: () => controller
                                          .discardQueuedTransaction(localKey),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // 4. Demo / Simulation Controls (only shown in Demo/Test mode)
              if (controller.isDemoMode) ...[
                const SizedBox(height: 14),
                const Text(
                  'Simulasi Tampilan Status (Mode Demo)',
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
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          footerActions: [
            PosPrimaryBtn(
              label: 'Tutup',
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }
}
