import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import 'modal_shell.dart';

class ServerSettingsModal extends StatefulWidget {
  final PosController controller;

  const ServerSettingsModal({super.key, required this.controller});

  @override
  State<ServerSettingsModal> createState() => _ServerSettingsModalState();
}

class _ServerSettingsModalState extends State<ServerSettingsModal> {
  late final TextEditingController _urlCtrl;
  bool _testing = false;
  bool? _testSuccess;
  String? _testMessage;
  Timer? _testTimer;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.controller.serverUrl);
  }

  @override
  void dispose() {
    _testTimer?.cancel();
    _urlCtrl.dispose();
    super.dispose();
  }

  bool _isValidUrl(String raw) {
    final trimmed = raw.trim();
    final uri = Uri.tryParse(trimmed);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  void _runSimulatedPing() {
    final raw = _urlCtrl.text.trim();
    if (!_isValidUrl(raw)) {
      setState(() {
        _testing = false;
        _testSuccess = false;
        _testMessage = 'Format URL tidak valid. Contoh: http://192.168.1.10:8000/api/v1';
      });
      return;
    }

    setState(() {
      _testing = true;
      _testSuccess = null;
      _testMessage = 'Menguji koneksi ke server...';
    });

    _testTimer?.cancel();
    _testTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      final isSimulatedOffline = raw.toLowerCase().contains('offline') ||
          raw.toLowerCase().contains('error');
      setState(() {
        _testing = false;
        _testSuccess = !isSimulatedOffline;
        _testMessage = isSimulatedOffline
            ? 'Server tidak merespons (simulasi timeout). Periksa alamat IP & port.'
            : 'Koneksi server siap (200 OK • 18 ms • Mode UI Prototipe).';
      });
    });
  }

  void _save() {
    final raw = _urlCtrl.text.trim();
    if (!_isValidUrl(raw)) {
      setState(() {
        _testSuccess = false;
        _testMessage = 'URL harus diawali http:// atau https://';
      });
      return;
    }
    widget.controller.setServerUrl(raw);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PosModalShell(
      maxWidth: 480,
      titleWidget: const PosModalTitle(
        title: 'Pengaturan Server URL',
        subtitle: 'Atur alamat backend API v1 bakul-backend-web (tampilan UI)',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Alamat Base URL API',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: PosColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _urlCtrl,
            onSubmitted: (_) => _save(),
            style: PosTheme.monoStyle(fontSize: 13, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              prefixIcon: const Icon(
                Icons.dns_outlined,
                size: 18,
                color: PosColors.textMuted,
              ),
              hintText: 'http://localhost:8000/api/v1',
              hintStyle: const TextStyle(color: PosColors.textMuted),
              filled: true,
              fillColor: PosColors.surfaceSubtle,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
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
          const SizedBox(height: 10),

          // Quick URL Presets
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PosQuickChip(
                label: 'Localhost :8000',
                onTap: () => setState(
                  () => _urlCtrl.text = 'http://localhost:8000/api/v1',
                ),
              ),
              PosQuickChip(
                label: 'LAN Kios (192.168.1.10)',
                onTap: () => setState(
                  () => _urlCtrl.text = 'http://192.168.1.10:8000/api/v1',
                ),
              ),
              PosQuickChip(
                label: 'Production Cloud',
                onTap: () => setState(
                  () => _urlCtrl.text = 'https://api.sayursegar.id/api/v1',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (_testMessage != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _testing
                    ? PosColors.surfaceSubtle
                    : (_testSuccess == true
                        ? PosColors.primarySoft
                        : PosColors.dangerSoft),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _testing
                      ? PosColors.border
                      : (_testSuccess == true
                          ? PosColors.primaryBorder
                          : PosColors.dangerBorder),
                ),
              ),
              child: Row(
                children: [
                  if (_testing)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: PosColors.primary,
                      ),
                    )
                  else
                    Icon(
                      _testSuccess == true
                          ? Icons.check_circle_rounded
                          : Icons.error_outline_rounded,
                      size: 18,
                      color: _testSuccess == true
                          ? PosColors.primary
                          : PosColors.danger,
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _testMessage!,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _testing
                            ? PosColors.textSecondary
                            : (_testSuccess == true
                                ? PosColors.primaryDark
                                : PosColors.danger),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      footerActions: [
        PosSecondaryBtn(
          label: _testing ? 'Menguji...' : 'Tes Koneksi',
          icon: Icons.wifi_tethering_rounded,
          onTap: _testing ? null : _runSimulatedPing,
        ),
        PosGhostBtn(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(),
        ),
        PosPrimaryBtn(
          label: 'Simpan URL',
          icon: Icons.check_rounded,
          onTap: _save,
        ),
      ],
    );
  }
}
