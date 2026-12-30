import 'package:material_ui/material_ui.dart';
import '../../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';
import 'modals/modal_shell.dart';
import 'smooth_scroll_view.dart';

class WarehouseRequestsPage extends StatefulWidget {
  final PosController controller;
  final VoidCallback onCreateRequest;
  final VoidCallback onCreateCriticalRequest;

  const WarehouseRequestsPage({
    super.key,
    required this.controller,
    required this.onCreateRequest,
    required this.onCreateCriticalRequest,
  });

  @override
  State<WarehouseRequestsPage> createState() => _WarehouseRequestsPageState();
}

class _WarehouseRequestsPageState extends State<WarehouseRequestsPage> {
  String _statusFilter = 'all'; // 'all' | 'pending' | 'shipped' | 'received'

  @override
  void initState() {
    super.initState();
    widget.controller.refreshWarehouseRequests();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final allRequests = ctrl.warehouseRequests;
    final criticalProducts = ctrl.products
        .where((p) => p.isActive && p.stockStatus != StockStatus.safe)
        .toList();

    final pendingCount =
        allRequests.where((r) => r.status == RequestStatus.pending).length;
    final shippedCount =
        allRequests.where((r) => r.status == RequestStatus.shipped).length;
    final receivedCount =
        allRequests.where((r) => r.status == RequestStatus.received).length;

    final filtered = allRequests.where((r) {
      if (_statusFilter == 'pending') return r.status == RequestStatus.pending;
      if (_statusFilter == 'shipped') return r.status == RequestStatus.shipped;
      if (_statusFilter == 'received') {
        return r.status == RequestStatus.received;
      }
      return true;
    }).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 4 KPI Cards
          Row(
            children: [
              Expanded(
                child: _ReqKpiCard(
                  icon: Icons.warning_amber_rounded,
                  iconBg: PosColors.dangerSoft,
                  iconColor: PosColors.danger,
                  label: 'Stok Toko Kritis',
                  value: '${criticalProducts.length} produk',
                  sub: 'Habis / di bawah minimum',
                  valueColor:
                      criticalProducts.isNotEmpty ? PosColors.danger : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ReqKpiCard(
                  icon: Icons.hourglass_top_rounded,
                  iconBg: PosColors.amberSoft,
                  iconColor: PosColors.amber,
                  label: 'Menunggu Gudang',
                  value: '$pendingCount permintaan',
                  sub: 'Belum diproses gudang',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ReqKpiCard(
                  icon: Icons.local_shipping_outlined,
                  iconBg: const Color(0xFFEBF0FF),
                  iconColor: const Color(0xFF1D4ED8),
                  label: 'Dalam Pengiriman',
                  value: '$shippedCount pengiriman',
                  sub: 'Siap diterima di toko',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ReqKpiCard(
                  icon: Icons.check_circle_outline_rounded,
                  iconBg: PosColors.primarySoft,
                  iconColor: PosColors.primary,
                  label: 'Selesai Diterima',
                  value: '$receivedCount selesai',
                  sub: 'Sudah masuk stok toko',
                ),
              ),
            ],
          ),

          // Smart Critical Stock Suggestion Strip
          if (criticalProducts.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(
                color: PosColors.amberSoft.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: PosColors.amberBorder),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: PosColors.amber,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.notifications_active_outlined,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${criticalProducts.length} produk di toko sedang habis / menipis',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: PosColors.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          criticalProducts
                              .take(5)
                              .map((p) =>
                                  '${p.name} (${formatCleanDecimal(p.stock)} ${p.unit})')
                              .join(' • '),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: PosColors.amber,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  PosPrimaryBtn(
                    label: 'Minta Barang Kritis',
                    icon: Icons.bolt_rounded,
                    onTap: widget.onCreateCriticalRequest,
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          // Main Requests Panel
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: PosColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: PosColors.border),
              ),
              clipBehavior: Clip.hardEdge,
              child: Column(
                children: [
                  // Toolbar
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: PosColors.border),
                      ),
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _FilterChip(
                              label: 'Semua (${allRequests.length})',
                              active: _statusFilter == 'all',
                              onTap: () =>
                                  setState(() => _statusFilter = 'all'),
                            ),
                            _FilterChip(
                              label: 'Menunggu ($pendingCount)',
                              active: _statusFilter == 'pending',
                              onTap: () =>
                                  setState(() => _statusFilter = 'pending'),
                            ),
                            _FilterChip(
                              label: 'Dikirim ($shippedCount)',
                              active: _statusFilter == 'shipped',
                              onTap: () =>
                                  setState(() => _statusFilter = 'shipped'),
                            ),
                            _FilterChip(
                              label: 'Diterima ($receivedCount)',
                              active: _statusFilter == 'received',
                              onTap: () =>
                                  setState(() => _statusFilter = 'received'),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PosSecondaryBtn(
                              label: 'Segarkan',
                              icon: Icons.refresh_rounded,
                              onTap: () => ctrl.refreshWarehouseRequests(),
                            ),
                            const SizedBox(width: 8),
                            PosPrimaryBtn(
                              label: 'Buat Permintaan',
                              icon: Icons.add_rounded,
                              onTap: widget.onCreateRequest,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Request List
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'Belum ada permintaan barang untuk status ini',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: PosColors.textSecondary,
                              ),
                            ),
                          )
                        : SmoothWheelScroll(
                            builder: (context, scrollCtrl) => ListView.builder(
                              controller: scrollCtrl,
                              scrollCacheExtent:
                                  const ScrollCacheExtent.pixels(500),
                              padding: const EdgeInsets.all(14),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) {
                                final req = filtered[index];
                                return _RequestCard(
                                  request: req,
                                  isDemoMode: ctrl.isDemoMode,
                                  onMarkShipped: () =>
                                      ctrl.markRequestShipped(req.id),
                                  onReceive: () =>
                                      ctrl.receiveWarehouseRequest(req.id),
                                  onCancel: () =>
                                      ctrl.cancelWarehouseRequest(req.id),
                                );
                              },
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  final WarehouseRequest request;
  final bool isDemoMode;
  final VoidCallback onMarkShipped;
  final VoidCallback onReceive;
  final VoidCallback onCancel;

  const _RequestCard({
    required this.request,
    required this.isDemoMode,
    required this.onMarkShipped,
    required this.onReceive,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final req = request;

    Color statusBg;
    Color statusFg;
    switch (req.status) {
      case RequestStatus.pending:
        statusBg = PosColors.amberSoft;
        statusFg = PosColors.amber;
        break;
      case RequestStatus.shipped:
        statusBg = const Color(0xFFEBF0FF);
        statusFg = const Color(0xFF1D4ED8);
        break;
      case RequestStatus.received:
        statusBg = PosColors.primarySoft;
        statusFg = PosColors.primary;
        break;
      case RequestStatus.rejected:
      case RequestStatus.cancelled:
        statusBg = PosColors.dangerSoft;
        statusFg = PosColors.danger;
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: PosColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PosColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                req.id,
                style: PosTheme.monoStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  req.status.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: statusFg,
                  ),
                ),
              ),
              if (req.isPendingSync) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: PosColors.amberSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: PosColors.amberBorder),
                  ),
                  child: const Text(
                    'Antrean Offline',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: PosColors.amber,
                    ),
                  ),
                ),
              ],
              if (req.priority == RequestPriority.urgent) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: PosColors.dangerSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: PosColors.dangerBorder),
                  ),
                  child: const Text(
                    'Mendesak',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: PosColors.danger,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${formatReceiptDate(req.createdAt)} • Diminta oleh ${req.requestedBy}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: PosColors.textMuted,
                  ),
                ),
              ),

              // Workflow Action Buttons
              if (req.status == RequestStatus.pending) ...[
                if (isDemoMode) ...[
                  PosSecondaryBtn(
                    label: 'Tandai Dikirim',
                    icon: Icons.local_shipping_outlined,
                    onTap: onMarkShipped,
                  ),
                  const SizedBox(width: 6),
                ],
                PosGhostBtn(label: 'Batalkan', onTap: onCancel),
              ] else if (req.status == RequestStatus.shipped && isDemoMode) ...[
                PosPrimaryBtn(
                  label: 'Terima Barang ke Toko',
                  icon: Icons.check_circle_outline_rounded,
                  onTap: onReceive,
                ),
              ] else if (req.status == RequestStatus.received) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.verified_rounded,
                      size: 16,
                      color: PosColors.primary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      req.mutasiNo != null
                          ? 'Dikirim (${req.mutasiNo})'
                          : 'Sudah Masuk Stok Toko',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PosColors.primary,
                      ),
                    ),
                  ],
                ),
              ] else if (req.status == RequestStatus.rejected ||
                  req.status == RequestStatus.cancelled) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      req.status == RequestStatus.rejected
                          ? Icons.cancel_outlined
                          : Icons.block_rounded,
                      size: 15,
                      color: PosColors.danger,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      req.status == RequestStatus.rejected
                          ? 'Ditolak Gudang'
                          : 'Dibatalkan',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PosColors.danger,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),

          // Requested Item Pills
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: req.items.map((item) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: PosColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: PosColors.border),
                ),
                child: Text.rich(
                  TextSpan(
                    text: '${item.productName}  ',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: PosColors.text,
                    ),
                    children: [
                      TextSpan(
                        text: '${formatCleanDecimal(item.qty)} ${item.unit}',
                        style: PosTheme.numStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: PosColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),

          if (req.reason != null && req.reason!.trim().isNotEmpty) ...[
            const SizedBox(height: 9),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: PosColors.dangerSoft,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: PosColors.dangerBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1.5),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 14.5,
                      color: PosColors.danger,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: req.status == RequestStatus.rejected
                            ? 'Alasan penolakan: '
                            : (req.status == RequestStatus.cancelled
                                ? 'Alasan pembatalan: '
                                : 'Alasan: '),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: PosColors.danger,
                          height: 1.35,
                        ),
                        children: [
                          TextSpan(
                            text: req.reason!.trim(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              color: PosColors.danger,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (req.note.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                text: 'Catatan: ',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: PosColors.textSecondary,
                ),
                children: [
                  TextSpan(
                    text: req.note.trim(),
                    style: const TextStyle(
                      fontWeight: FontWeight.w400,
                      color: PosColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReqKpiCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final String sub;
  final Color? valueColor;

  const _ReqKpiCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.sub,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PosColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PosColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 21, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: PosColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: PosTheme.numStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    color: valueColor ?? PosColors.text,
                  ),
                ),
                Text(
                  sub,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: PosColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? PosColors.primary : PosColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? PosColors.primary : PosColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : PosColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
