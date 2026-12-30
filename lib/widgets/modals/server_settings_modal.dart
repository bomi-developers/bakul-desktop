import 'package:material_ui/material_ui.dart';
import '../../services/product_image_cache_service.dart';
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
  final TextEditingController _saEmailCtrl = TextEditingController();
  final TextEditingController _saPassCtrl = TextEditingController();

  bool _unlocked = false;
  bool _verifyOnSave = false;
  bool _obscureSaPass = true;
  bool _verifying = false;
  bool _saving = false;
  bool _testing = false;
  bool? _testSuccess;
  String? _testMessage;
  String? _unlockError;
  String? _unlockNotice;
  ImageCacheStats? _cacheStats;
  bool _clearingCache = false;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.controller.serverUrl);
    if (widget.controller.isSuperAdmin) {
      _unlocked = true;
      _unlockNotice =
          'Terverifikasi sebagai Super Admin (${widget.controller.cashierName}).';
    }
    _loadCacheStats();
  }

  Future<void> _loadCacheStats() async {
    final stats = await ProductImageCacheService.instance.getCacheStats();
    if (!mounted) return;
    setState(() => _cacheStats = stats);
  }

  Future<void> _clearImageCache() async {
    if (_clearingCache) return;
    setState(() => _clearingCache = true);
    await widget.controller.clearProductImageCacheAsync();
    final stats = await ProductImageCacheService.instance.getCacheStats();
    if (!mounted) return;
    setState(() {
      _clearingCache = false;
      _cacheStats = stats;
    });
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _saEmailCtrl.dispose();
    _saPassCtrl.dispose();
    super.dispose();
  }

  bool _isValidUrl(String raw) {
    final trimmed = raw.trim();
    final uri = Uri.tryParse(trimmed);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  Future<void> _unlockWithSuperAdmin() async {
    if (_verifying) return;
    final email = _saEmailCtrl.text.trim();
    final pass = _saPassCtrl.text;
    if (email.isEmpty || pass.isEmpty) {
      setState(() {
        _unlockError = 'Email dan password Super Admin wajib diisi.';
      });
      return;
    }

    setState(() {
      _verifying = true;
      _unlockError = null;
      _unlockNotice = null;
    });

    final res = await widget.controller.verifySuperAdminCredentials(
      email: email,
      password: pass,
    );

    if (!mounted) return;
    if (res.ok) {
      setState(() {
        _verifying = false;
        _unlocked = true;
        _verifyOnSave = false;
        _unlockNotice = res.message;
      });
      return;
    }

    if (res.isNetworkError) {
      // Current server URL is unreachable (e.g. fresh install or moved IP):
      // allow editing the new URL, and strictly verify Super Admin on the NEW server upon Save.
      setState(() {
        _verifying = false;
        _unlocked = true;
        _verifyOnSave = true;
        _unlockNotice =
            'Server saat ini tidak terjangkau. Ubah Base URL lalu klik Simpan URL untuk verifikasi Super Admin pada server tujuan.';
      });
      return;
    }

    setState(() {
      _verifying = false;
      _unlockError = res.message;
    });
  }

  Future<void> _runRealPing() async {
    final raw = _urlCtrl.text.trim();
    if (!_isValidUrl(raw)) {
      setState(() {
        _testing = false;
        _testSuccess = false;
        _testMessage =
            'Format URL tidak valid. Contoh: http://localhost:8080/api/v1';
      });
      return;
    }

    setState(() {
      _testing = true;
      _testSuccess = null;
      _testMessage = 'Menguji koneksi ke server...';
    });

    final res = await widget.controller.testServerConnection(raw);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testSuccess = res.ok;
      _testMessage = res.message;
    });
  }

  Future<void> _save() async {
    if (!_unlocked || _saving) return;
    final raw = _urlCtrl.text.trim();
    if (!_isValidUrl(raw)) {
      setState(() {
        _testSuccess = false;
        _testMessage = 'URL harus diawali http:// atau https://';
      });
      return;
    }

    if (_verifyOnSave) {
      setState(() {
        _saving = true;
        _unlockError = null;
      });
      final verifyRes = await widget.controller.verifySuperAdminCredentials(
        email: _saEmailCtrl.text.trim(),
        password: _saPassCtrl.text,
        customBaseUrl: raw,
      );
      if (!mounted) return;
      if (!verifyRes.ok) {
        setState(() {
          _saving = false;
          _unlockError = verifyRes.message;
        });
        return;
      }
    }

    await widget.controller.setServerUrl(raw);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PosModalShell(
      maxWidth: 490,
      titleWidget: const PosModalTitle(
        title: 'Pengaturan Server URL',
        subtitle: 'Alamat Base URL bersifat read-only dan hanya dapat diubah oleh Super Admin',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Alamat Base URL API',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: PosColors.textSecondary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _unlocked
                      ? PosColors.primarySoft
                      : PosColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: _unlocked
                        ? PosColors.primaryBorder
                        : PosColors.borderStrong,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _unlocked
                          ? Icons.lock_open_rounded
                          : Icons.lock_outline_rounded,
                      size: 12,
                      color: _unlocked
                          ? PosColors.primary
                          : PosColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _unlocked ? 'Terbuka (Super Admin)' : 'Read-only',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _unlocked
                            ? PosColors.primaryDark
                            : PosColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            key: const ValueKey('input_server_url'),
            controller: _urlCtrl,
            readOnly: !_unlocked,
            onSubmitted: (_) => _save(),
            style: PosTheme.monoStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _unlocked ? PosColors.text : PosColors.textSecondary,
            ),
            decoration: InputDecoration(
              prefixIcon: Icon(
                _unlocked ? Icons.dns_outlined : Icons.lock_outline_rounded,
                size: 18,
                color: _unlocked ? PosColors.primary : PosColors.textMuted,
              ),
              hintText: 'http://localhost:8080/api/v1',
              hintStyle: const TextStyle(color: PosColors.textMuted),
              filled: true,
              fillColor: _unlocked
                  ? PosColors.surface
                  : PosColors.surfaceSubtle,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: _unlocked ? PosColors.primaryBorder : PosColors.border,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: _unlocked ? PosColors.primary : PosColors.borderStrong,
                  width: _unlocked ? 1.6 : 1.2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Super Admin Verification Box (when locked)
          if (!_unlocked) ...[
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
                  const Row(
                    children: [
                      Icon(
                        Icons.admin_panel_settings_outlined,
                        size: 17,
                        color: PosColors.primary,
                      ),
                      SizedBox(width: 7),
                      Text(
                        'Buka Kunci dengan Akun Super Admin',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: PosColors.text,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Masukkan kredensial Super Admin untuk mengizinkan perubahan alamat Base URL.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: PosColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('input_superadmin_email'),
                    controller: _saEmailCtrl,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      isDense: true,
                      prefixIcon: const Icon(
                        Icons.person_outline_rounded,
                        size: 17,
                        color: PosColors.textMuted,
                      ),
                      hintText: 'Email Super Admin',
                      hintStyle: const TextStyle(
                        color: PosColors.textMuted,
                        fontSize: 12.5,
                      ),
                      filled: true,
                      fillColor: PosColors.surface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: const BorderSide(color: PosColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: const BorderSide(
                          color: PosColors.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('input_superadmin_pass'),
                    controller: _saPassCtrl,
                    obscureText: _obscureSaPass,
                    onSubmitted: (_) => _unlockWithSuperAdmin(),
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      isDense: true,
                      prefixIcon: const Icon(
                        Icons.lock_outline_rounded,
                        size: 17,
                        color: PosColors.textMuted,
                      ),
                      suffixIcon: IconButton(
                        onPressed: () => setState(
                          () => _obscureSaPass = !_obscureSaPass,
                        ),
                        icon: Icon(
                          _obscureSaPass
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 17,
                          color: PosColors.textMuted,
                        ),
                      ),
                      hintText: 'Password Super Admin',
                      hintStyle: const TextStyle(
                        color: PosColors.textMuted,
                        fontSize: 12.5,
                      ),
                      filled: true,
                      fillColor: PosColors.surface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: const BorderSide(color: PosColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: const BorderSide(
                          color: PosColors.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: PosPrimaryBtn(
                      key: const ValueKey('btn_unlock_server_url'),
                      label: _verifying
                          ? 'Memverifikasi...'
                          : 'Verifikasi Super Admin',
                      icon: Icons.verified_user_outlined,
                      onTap: _verifying ? null : _unlockWithSuperAdmin,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          if (_unlockError != null) ...[
            Container(
              padding: const EdgeInsets.all(11),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: PosColors.dangerSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: PosColors.dangerBorder),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.gpp_bad_outlined,
                    size: 17,
                    color: PosColors.danger,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _unlockError!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: PosColors.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (_unlockNotice != null) ...[
            Container(
              padding: const EdgeInsets.all(11),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: _verifyOnSave
                    ? PosColors.amberSoft
                    : PosColors.primarySoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _verifyOnSave
                      ? PosColors.amberBorder
                      : PosColors.primaryBorder,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _verifyOnSave
                        ? Icons.info_outline_rounded
                        : Icons.verified_user_rounded,
                    size: 17,
                    color: _verifyOnSave ? PosColors.amber : PosColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _unlockNotice!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _verifyOnSave
                            ? PosColors.amber
                            : PosColors.primaryDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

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

          const SizedBox(height: 14),
          // Persistent Disk Storage & Image Cache Info Card
          Container(
            key: const ValueKey('card_persistent_disk_cache'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: PosColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(11),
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
                        'Penyimpanan Cache Disk Lokal',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: PosColors.text,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: PosColors.primarySoft,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: PosColors.primaryBorder),
                      ),
                      child: const Text(
                        'Persisten (Anti Hilang)',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: PosColors.primaryDark,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _cacheStats == null
                      ? 'Memeriksa ukuran cache disk...'
                      : 'Foto produk di disk: ${_cacheStats!.fileCount} file (${_cacheStats!.formattedSize}) · Maks 150 MB',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: PosColors.textSecondary,
                  ),
                ),
                if (widget.controller.localStorageDirectoryPath.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    widget.controller.localStorageDirectoryPath,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosTheme.monoStyle(
                      fontSize: 10.5,
                      color: PosColors.textMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Hanya membersihkan cache foto produk; antrean offline, keranjang, & sesi tetap aman.',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: PosColors.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PosSecondaryBtn(
                      key: const ValueKey('btn_clear_image_cache'),
                      label: _clearingCache ? 'Membersihkan...' : 'Bersihkan Foto',
                      icon: Icons.cleaning_services_outlined,
                      onTap: _clearingCache ? null : _clearImageCache,
                    ),
                  ],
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
          onTap: _testing ? null : _runRealPing,
        ),
        PosGhostBtn(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(),
        ),
        PosPrimaryBtn(
          key: const ValueKey('btn_save_server_url'),
          label: _saving ? 'Menyimpan...' : 'Simpan URL',
          icon: Icons.check_rounded,
          onTap: (_unlocked && !_saving) ? _save : null,
        ),
      ],
    );
  }
}
