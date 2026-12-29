import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';
import '../widgets/modals/modal_shell.dart';
import '../widgets/modals/server_settings_modal.dart';

class LoginScreen extends StatefulWidget {
  final PosController controller;

  const LoginScreen({super.key, required this.controller});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _userCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final FocusNode _userFocus = FocusNode();
  final FocusNode _passFocus = FocusNode();

  bool _obscurePassword = true;
  bool _submitting = false;
  bool _loginBtnHovered = false;
  String? _errorMsg;
  Map<String, String> _fieldErrors = {};
  bool _blockedByRole = false;

  // Per-email 429 Retry-After lockout timestamps (matches backend commit 9f0e9c7)
  final Map<String, DateTime> _lockedUntilByEmail = {};
  Timer? _countdownTimer;

  String get _currentEmailKey => _userCtrl.text.trim().toLowerCase();

  int get _remainingLockSeconds {
    final until = _lockedUntilByEmail[_currentEmailKey];
    if (until == null) return 0;
    final diff = until.difference(DateTime.now()).inMilliseconds;
    if (diff <= 0) return 0;
    return (diff / 1000).ceil();
  }

  String get _formattedLockRemaining {
    final sec = _remainingLockSeconds;
    final m = sec ~/ 60;
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _startLockCountdown(int seconds) {
    final key = _currentEmailKey;
    if (key.isEmpty) return;
    _lockedUntilByEmail[key] =
        DateTime.now().add(Duration(seconds: seconds.clamp(1, 3600)));
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        _countdownTimer?.cancel();
        return;
      }
      final now = DateTime.now();
      _lockedUntilByEmail.removeWhere((_, until) => !until.isAfter(now));
      if (_lockedUntilByEmail.isEmpty) {
        _countdownTimer?.cancel();
        _countdownTimer = null;
      }
      setState(() {
        if (_remainingLockSeconds == 0 &&
            _errorMsg != null &&
            _errorMsg!.contains('Terlalu banyak')) {
          _errorMsg = null;
        }
      });
    });
  }

  @override
  void initState() {
    super.initState();
    _userCtrl.addListener(_onEmailChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _userFocus.requestFocus();
    });
  }

  void _onEmailChanged() {
    if (_lockedUntilByEmail.isNotEmpty && mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _userCtrl.removeListener(_onEmailChanged);
    _userCtrl.dispose();
    _passCtrl.dispose();
    _userFocus.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  void _onConnectionPillTap() {
    if (widget.controller.isDemoMode) {
      final isOffline =
          widget.controller.connectionStatus == ConnectionStatus.offline;
      widget.controller.setConnectionStatus(
        isOffline ? ConnectionStatus.online : ConnectionStatus.offline,
      );
      if (isOffline && _errorMsg != null && _errorMsg!.contains('koneksi')) {
        setState(() => _errorMsg = null);
      }
      return;
    }
    widget.controller.checkServerConnection();
  }

  void _selectRecentAccount(RecentLoginAccount account) {
    setState(() {
      _userCtrl.text = account.identifier;
      _passCtrl.clear();
      _errorMsg = null;
      _fieldErrors = {};
      _blockedByRole = false;
    });
    _passFocus.requestFocus();
  }

  void _openServerSettings() {
    showPosModal<void>(
      context: context,
      builder: (_) => ServerSettingsModal(controller: widget.controller),
    );
  }

  Future<void> _submitLogin() async {
    if (_submitting || _remainingLockSeconds > 0) return;
    if (widget.controller.isDemoMode &&
        widget.controller.connectionStatus == ConnectionStatus.offline) {
      setState(() {
        _blockedByRole = false;
        _errorMsg =
            'Tidak terhubung ke server & jaringan (Disconnected). Periksa koneksi lalu coba lagi.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errorMsg = null;
      _fieldErrors = {};
      _blockedByRole = false;
    });

    final result = await widget.controller.loginAsync(
      username: _userCtrl.text,
      password: _passCtrl.text,
    );

    if (!mounted) return;
    if (!result.success) {
      if (result.retryAfterSeconds != null && result.retryAfterSeconds! > 0) {
        _startLockCountdown(result.retryAfterSeconds!);
      }
      setState(() {
        _submitting = false;
        _fieldErrors = Map<String, String>.from(result.fieldErrors);
        _errorMsg = result.errorMessage;
        _blockedByRole = result.blockedByRole;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final isConnected = ctrl.connectionStatus != ConnectionStatus.offline;

    return Scaffold(
      backgroundColor: PosColors.chrome,
      body: Column(
        children: [
          // Minimal Top Chrome Strip: Brand Logo + Connected / Disconnected Status Pill
          Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            color: PosColors.chrome,
            child: Row(
              children: [
                Image.asset(
                  'assets/images/logo-sayur-segar.png',
                  height: 36,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                ),
                const Spacer(),
                if (!ctrl.isDemoMode) ...[
                  Tooltip(
                    message: 'Pengaturan Server API',
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _openServerSettings,
                        child: Container(
                          key: const ValueKey('btn_login_server_settings'),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: PosColors.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: PosColors.border),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.settings_outlined,
                            size: 17,
                            color: PosColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Tooltip(
                  message: ctrl.isDemoMode
                      ? (isConnected
                          ? 'Terhubung ke API & jaringan (klik untuk simulasi Disconnected)'
                          : 'Tidak terhubung ke API & jaringan (klik untuk simulasi Connected)')
                      : (isConnected
                          ? 'Terhubung ke server API (klik untuk cek ulang koneksi)'
                          : 'Server tidak terjangkau (klik untuk cek ulang koneksi)'),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _onConnectionPillTap,
                      child: AnimatedContainer(
                        key: const ValueKey('btn_login_connection_status'),
                        duration: const Duration(milliseconds: 160),
                        height: 34,
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        decoration: BoxDecoration(
                          color: isConnected
                              ? PosColors.surface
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
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: isConnected
                                    ? PosColors.emeraldLive
                                    : PosColors.danger,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              isConnected ? 'Connected' : 'Disconnected',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isConnected
                                    ? PosColors.primaryDark
                                    : PosColors.danger,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Main Rounded Split Canvas
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              decoration: BoxDecoration(
                color: PosColors.bg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: PosColors.borderStrong),
              ),
              clipBehavior: Clip.hardEdge,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final showHero = constraints.maxWidth >= 880;
                  return Row(
                    children: [
                      // Left Showcase Panel (Rich Emerald Gradient + Decorative Pattern + Glass POS Preview)
                      if (showHero)
                        Expanded(
                          flex: 11,
                          child: RepaintBoundary(
                            child: _LoginHeroShowcase(isConnected: isConnected),
                          ),
                        ),

                      // Right Login Panel (Soft Decorative Backdrop + Modern Elevated Card)
                      Expanded(
                        flex: 11,
                        child: Stack(
                          children: [
                            // Subtle modern dot grid + ambient emerald wash
                            const Positioned.fill(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: _RightCanvasPatternPainter(),
                                ),
                              ),
                            ),

                            Center(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 32,
                                  vertical: 28,
                                ),
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 428),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Main Elevated Login Card
                                      Container(
                                        padding: const EdgeInsets.fromLTRB(
                                          30,
                                          28,
                                          30,
                                          28,
                                        ),
                                        decoration: BoxDecoration(
                                          color: PosColors.surface,
                                          borderRadius:
                                              BorderRadius.circular(22),
                                          border: Border.all(
                                            color: PosColors.border
                                                .withValues(alpha: 0.9),
                                          ),
                                          boxShadow: const [
                                            BoxShadow(
                                              color: Color(0x1216211B),
                                              blurRadius: 32,
                                              offset: Offset(0, 14),
                                            ),
                                            BoxShadow(
                                              color: Color(0x081B6B4A),
                                              blurRadius: 10,
                                              offset: Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            // Brand Emblem + Title Header
                                            Row(
                                              children: [
                                                Container(
                                                  width: 50,
                                                  height: 50,
                                                  padding:
                                                      const EdgeInsets.all(7),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        PosColors.primarySoft,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      14,
                                                    ),
                                                    border: Border.all(
                                                      color: PosColors
                                                          .primaryBorder,
                                                    ),
                                                  ),
                                                  child: Image.asset(
                                                    'assets/images/icon-sayur-segar.png',
                                                    fit: BoxFit.contain,
                                                    filterQuality:
                                                        FilterQuality.medium,
                                                  ),
                                                ),
                                                const SizedBox(width: 14),
                                                const Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        'Masuk ke Kasir Kios',
                                                        style: TextStyle(
                                                          fontSize: 20,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: PosColors.text,
                                                          letterSpacing: -0.3,
                                                        ),
                                                      ),
                                                      SizedBox(height: 2),
                                                      Text(
                                                        'Silakan login dengan akun pegawai Anda',
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          color: PosColors
                                                              .textSecondary,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 20),

                                            // Recent Login History (click account -> fill username & focus password)
                                            if (ctrl.recentLogins.isNotEmpty) ...[
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  const Text(
                                                    'Login Terakhir',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: PosColors
                                                          .textSecondary,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  const Flexible(
                                                    child: Text(
                                                      'Pilih akun lalu isi password',
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        color:
                                                            PosColors.textMuted,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              ...ctrl.recentLogins.take(3).map(
                                                (acc) {
                                                  final isSelected = _userCtrl
                                                          .text
                                                          .trim()
                                                          .toLowerCase() ==
                                                      acc.identifier
                                                          .toLowerCase();
                                                  return Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                      bottom: 7,
                                                    ),
                                                    child: _RecentLoginTile(
                                                      account: acc,
                                                      selected: isSelected,
                                                      onTap: () =>
                                                          _selectRecentAccount(
                                                        acc,
                                                      ),
                                                      onRemove: () => ctrl
                                                          .removeRecentLogin(
                                                        acc.identifier,
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                              const SizedBox(height: 10),
                                            ],

                                            // Offline Warning Strip inside card
                                            if (!isConnected) ...[
                                              Container(
                                                padding:
                                                    const EdgeInsets.all(11),
                                                margin: const EdgeInsets.only(
                                                  bottom: 14,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: PosColors.dangerSoft,
                                                  borderRadius:
                                                      BorderRadius.circular(11),
                                                  border: Border.all(
                                                    color:
                                                        PosColors.dangerBorder,
                                                  ),
                                                ),
                                                child: const Row(
                                                  children: [
                                                    Icon(
                                                      Icons.wifi_off_rounded,
                                                      size: 17,
                                                      color: PosColors.danger,
                                                    ),
                                                    SizedBox(width: 9),
                                                    Expanded(
                                                      child: Text(
                                                        'Status jaringan Disconnected. Pastikan koneksi aktif sebelum masuk.',
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color:
                                                              PosColors.danger,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],

                                            // 429 Rate-limit Countdown Banner OR Error / Role-Guard Alert Banner
                                            if (_remainingLockSeconds > 0) ...[
                                              Container(
                                                key: const ValueKey(
                                                  'banner_login_rate_limit',
                                                ),
                                                padding:
                                                    const EdgeInsets.all(12),
                                                margin: const EdgeInsets.only(
                                                  bottom: 16,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: PosColors.dangerSoft,
                                                  borderRadius:
                                                      BorderRadius.circular(11),
                                                  border: Border.all(
                                                    color:
                                                        PosColors.dangerBorder,
                                                  ),
                                                ),
                                                child: Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    const Icon(
                                                      Icons.timer_outlined,
                                                      size: 18,
                                                      color: PosColors.danger,
                                                    ),
                                                    const SizedBox(width: 9),
                                                    Expanded(
                                                      child: Text(
                                                        'Terlalu banyak percobaan masuk. Coba lagi dalam $_formattedLockRemaining.',
                                                        style: const TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          height: 1.4,
                                                          color:
                                                              PosColors.danger,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ] else if (_errorMsg != null &&
                                                _fieldErrors.isEmpty) ...[
                                              Container(
                                                padding:
                                                    const EdgeInsets.all(12),
                                                margin: const EdgeInsets.only(
                                                  bottom: 16,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: _blockedByRole
                                                      ? PosColors.amberSoft
                                                      : PosColors.dangerSoft,
                                                  borderRadius:
                                                      BorderRadius.circular(11),
                                                  border: Border.all(
                                                    color: _blockedByRole
                                                        ? PosColors.amberBorder
                                                        : PosColors
                                                            .dangerBorder,
                                                  ),
                                                ),
                                                child: Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Icon(
                                                      _blockedByRole
                                                          ? Icons
                                                              .gpp_bad_outlined
                                                          : Icons
                                                              .error_outline_rounded,
                                                      size: 18,
                                                      color: _blockedByRole
                                                          ? PosColors.amber
                                                          : PosColors.danger,
                                                    ),
                                                    const SizedBox(width: 9),
                                                    Expanded(
                                                      child: Text(
                                                        _errorMsg!,
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          height: 1.4,
                                                          color: _blockedByRole
                                                              ? PosColors.amber
                                                              : PosColors
                                                                  .danger,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],

                                            // Username Input
                                            const Text(
                                              'Username / Email',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: PosColors.textSecondary,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            TextField(
                                              key: const ValueKey(
                                                'input_login_user',
                                              ),
                                              controller: _userCtrl,
                                              focusNode: _userFocus,
                                              textInputAction:
                                                  TextInputAction.next,
                                              onChanged: (_) {
                                                if (_fieldErrors
                                                    .containsKey('email')) {
                                                  setState(
                                                    () => _fieldErrors
                                                        .remove('email'),
                                                  );
                                                }
                                              },
                                              onSubmitted: (_) =>
                                                  _passFocus.requestFocus(),
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: PosColors.text,
                                              ),
                                              decoration: InputDecoration(
                                                prefixIcon: const Icon(
                                                  Icons.person_outline_rounded,
                                                  size: 19,
                                                  color: PosColors.textMuted,
                                                ),
                                                hintText:
                                                    'Masukkan username pegawai',
                                                hintStyle: const TextStyle(
                                                  color: PosColors.textMuted,
                                                  fontWeight: FontWeight.w400,
                                                ),
                                                errorText:
                                                    _fieldErrors['email'],
                                                errorMaxLines: 2,
                                                filled: true,
                                                fillColor:
                                                    PosColors.surfaceSubtle,
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 14,
                                                  vertical: 14,
                                                ),
                                                enabledBorder:
                                                    OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  borderSide: const BorderSide(
                                                    color: PosColors.border,
                                                  ),
                                                ),
                                                focusedBorder:
                                                    OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  borderSide: const BorderSide(
                                                    color: PosColors.primary,
                                                    width: 1.8,
                                                  ),
                                                ),
                                                errorBorder: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  borderSide: const BorderSide(
                                                    color: PosColors.danger,
                                                    width: 1.5,
                                                  ),
                                                ),
                                                focusedErrorBorder:
                                                    OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  borderSide: const BorderSide(
                                                    color: PosColors.danger,
                                                    width: 1.8,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 15),

                                            // Password Input
                                            const Text(
                                              'Password',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: PosColors.textSecondary,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            TextField(
                                              key: const ValueKey(
                                                'input_login_pass',
                                              ),
                                              controller: _passCtrl,
                                              focusNode: _passFocus,
                                              obscureText: _obscurePassword,
                                              onChanged: (_) {
                                                if (_fieldErrors
                                                    .containsKey('password')) {
                                                  setState(
                                                    () => _fieldErrors
                                                        .remove('password'),
                                                  );
                                                }
                                              },
                                              onSubmitted: (_) =>
                                                  _submitLogin(),
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: PosColors.text,
                                              ),
                                              decoration: InputDecoration(
                                                prefixIcon: const Icon(
                                                  Icons.lock_outline_rounded,
                                                  size: 19,
                                                  color: PosColors.textMuted,
                                                ),
                                                suffixIcon: IconButton(
                                                  onPressed: () => setState(
                                                    () => _obscurePassword =
                                                        !_obscurePassword,
                                                  ),
                                                  icon: Icon(
                                                    _obscurePassword
                                                        ? Icons
                                                            .visibility_outlined
                                                        : Icons
                                                            .visibility_off_outlined,
                                                    size: 18,
                                                    color: PosColors.textMuted,
                                                  ),
                                                ),
                                                hintText: 'Masukkan password',
                                                hintStyle: const TextStyle(
                                                  color: PosColors.textMuted,
                                                  fontWeight: FontWeight.w400,
                                                ),
                                                errorText:
                                                    _fieldErrors['password'],
                                                errorMaxLines: 2,
                                                filled: true,
                                                fillColor:
                                                    PosColors.surfaceSubtle,
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 14,
                                                  vertical: 14,
                                                ),
                                                enabledBorder:
                                                    OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  borderSide: const BorderSide(
                                                    color: PosColors.border,
                                                  ),
                                                ),
                                                focusedBorder:
                                                    OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  borderSide: const BorderSide(
                                                    color: PosColors.primary,
                                                    width: 1.8,
                                                  ),
                                                ),
                                                errorBorder: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  borderSide: const BorderSide(
                                                    color: PosColors.danger,
                                                    width: 1.5,
                                                  ),
                                                ),
                                                focusedErrorBorder:
                                                    OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  borderSide: const BorderSide(
                                                    color: PosColors.danger,
                                                    width: 1.8,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 22),

                                            // Primary Gradient Login CTA Button
                                            MouseRegion(
                                              cursor: SystemMouseCursors.click,
                                              onEnter: (_) => setState(
                                                () => _loginBtnHovered = true,
                                              ),
                                              onExit: (_) => setState(
                                                () => _loginBtnHovered = false,
                                              ),
                                              child: GestureDetector(
                                                key: const ValueKey(
                                                  'btn_login_submit',
                                                ),
                                                onTap: (_submitting ||
                                                        _remainingLockSeconds >
                                                            0)
                                                    ? null
                                                    : _submitLogin,
                                                child: AnimatedContainer(
                                                  duration: const Duration(
                                                    milliseconds: 140,
                                                  ),
                                                  height: 48,
                                                  decoration: BoxDecoration(
                                                    gradient: LinearGradient(
                                                      begin: Alignment.topLeft,
                                                      end:
                                                          Alignment.bottomRight,
                                                      colors: _remainingLockSeconds >
                                                              0
                                                          ? [
                                                              PosColors
                                                                  .textMuted,
                                                              PosColors
                                                                  .textMuted,
                                                            ]
                                                          : (_loginBtnHovered
                                                              ? const [
                                                                  PosColors
                                                                      .primaryHover,
                                                                  PosColors
                                                                      .primaryDark,
                                                                ]
                                                              : const [
                                                                  PosColors
                                                                      .primary,
                                                                  PosColors
                                                                      .primaryDark,
                                                                ]),
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      12,
                                                    ),
                                                    boxShadow: _remainingLockSeconds >
                                                            0
                                                        ? const []
                                                        : [
                                                            BoxShadow(
                                                              color: PosColors
                                                                  .primary
                                                                  .withValues(
                                                                alpha: _loginBtnHovered
                                                                    ? 0.32
                                                                    : 0.22,
                                                              ),
                                                              blurRadius: 16,
                                                              offset:
                                                                  const Offset(
                                                                0,
                                                                6,
                                                              ),
                                                            ),
                                                          ],
                                                  ),
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: _submitting
                                                        ? const [
                                                            SizedBox(
                                                              width: 17,
                                                              height: 17,
                                                              child:
                                                                  CircularProgressIndicator(
                                                                strokeWidth:
                                                                    2.2,
                                                                color: Colors
                                                                    .white,
                                                              ),
                                                            ),
                                                            SizedBox(width: 10),
                                                            Text(
                                                              'Memverifikasi...',
                                                              style: TextStyle(
                                                                fontSize: 14.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: Colors
                                                                    .white,
                                                              ),
                                                            ),
                                                          ]
                                                        : (_remainingLockSeconds >
                                                                0
                                                            ? [
                                                                const Icon(
                                                                  Icons
                                                                      .timer_outlined,
                                                                  size: 18,
                                                                  color: Colors
                                                                      .white,
                                                                ),
                                                                const SizedBox(
                                                                  width: 8,
                                                                ),
                                                                Text(
                                                                  'Tunggu $_formattedLockRemaining',
                                                                  style: PosTheme
                                                                      .numStyle(
                                                                    fontSize:
                                                                        14.5,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    color: Colors
                                                                        .white,
                                                                  ),
                                                                ),
                                                              ]
                                                            : const [
                                                                Icon(
                                                                  Icons
                                                                      .login_rounded,
                                                                  size: 18,
                                                                  color: Colors
                                                                      .white,
                                                                ),
                                                                SizedBox(
                                                                  width: 8,
                                                                ),
                                                                Text(
                                                                  'Masuk Kasir',
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        14.5,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    color: Colors
                                                                        .white,
                                                                  ),
                                                                ),
                                                              ]),
                                                  ),
                                                ),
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
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),

          // Footer Bar (Powered By BomiDev & Build Version 1.0.0)
          Container(
            height: 28,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text.rich(
                  TextSpan(
                    text: 'Powered By ',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: PosColors.textMuted,
                    ),
                    children: [
                      TextSpan(
                        text: 'BomiDev',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: PosColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  'Build Version 1.0.0',
                  style: PosTheme.monoStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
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

class _LoginHeroShowcase extends StatelessWidget {
  final bool isConnected;

  const _LoginHeroShowcase({required this.isConnected});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Deep Emerald Rich Gradient + Organic Leaf/Circle Glows
        Positioned.fill(
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF1F7A54),
                  Color(0xFF155B3E),
                  Color(0xFF0E3E2A),
                ],
              ),
            ),
          ),
        ),
        const Positioned.fill(
          child: CustomPaint(painter: _HeroBackdropPainter()),
        ),

        // Foreground Content
        LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(40, 28, 40, 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 52).clamp(0.0, double.infinity),
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Spacer(),

                    // Headline
                    const Text(
                      'Kasir Modern untuk\nKios Sayur Segar.',
                      style: TextStyle(
                        fontSize: 33,
                        fontWeight: FontWeight.w800,
                        height: 1.16,
                        letterSpacing: -0.5,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Transaksi ritel & timbangan digital lebih cepat dengan barcode scanner, pemantauan stok gudang, dan laporan harian otomatis.',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.55,
                        color: Colors.white.withValues(alpha: 0.82),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Modern Floating Glass POS Preview Visual Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Column(
                        children: [
                          // Mini Preview Header
                          Row(
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Image.asset(
                                  'assets/images/icon-sayur-segar.png',
                                  fit: BoxFit.contain,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Kios Sayur Segar',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      'Barcode • Timbangan • Multi-Kios',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color:
                                            Colors.white.withValues(alpha: 0.72),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: (isConnected
                                          ? const Color(0xFF22C55E)
                                          : const Color(0xFFEF4444))
                                      .withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: (isConnected
                                            ? const Color(0xFF86EFAC)
                                            : const Color(0xFFFCA5A5))
                                        .withValues(alpha: 0.45),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: isConnected
                                            ? const Color(0xFF4ADE80)
                                            : const Color(0xFFF87171),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      isConnected ? 'Connected' : 'Disconnected',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Mini Interactive-Look Preview Tiles
                          const Row(
                            children: [
                              Expanded(
                                child: _GlassMiniStat(
                                  icon: Icons.scale_rounded,
                                  accent: Color(0xFFFBBF24),
                                  label: 'Timbang & Nominal',
                                  value: 'Kg / Gram / Rp',
                                ),
                              ),
                              SizedBox(width: 9),
                              Expanded(
                                child: _GlassMiniStat(
                                  icon: Icons.warehouse_outlined,
                                  accent: Color(0xFF86EFAC),
                                  label: 'Stok Gudang',
                                  value: 'Pantau & Minta',
                                ),
                              ),
                              SizedBox(width: 9),
                              Expanded(
                                child: _GlassMiniStat(
                                  icon: Icons.keyboard_alt_outlined,
                                  accent: Color(0xFF93C5FD),
                                  label: 'Shortcut Kasir',
                                  value: 'F1 – F12 Siap',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Compact 2x2 Feature Highlights
                    const Row(
                      children: [
                        Expanded(
                          child: _HeroCheckPill(
                            icon: Icons.qr_code_scanner_rounded,
                            label: 'Auto Scan Barcode',
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: _HeroCheckPill(
                            icon: Icons.receipt_long_rounded,
                            label: 'Struk Thermal 80mm',
                          ),
                        ),
                      ],
                    ),

                    const Spacer(),
                    const SizedBox(height: 12),

                    Text(
                      'Desktop POS Application • Windows & macOS',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GlassMiniStat extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String label;
  final String value;

  const _GlassMiniStat({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: accent),
          const SizedBox(height: 7),
          Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroCheckPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeroCheckPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: const Color(0xFF86EFAC)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroBackdropPainter extends CustomPainter {
  const _HeroBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Soft ambient circles
    final glow1 = Paint()..color = Colors.white.withValues(alpha: 0.06);
    final glow2 = Paint()..color = const Color(0xFF4ADE80).withValues(alpha: 0.08);
    final ring = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.14),
      150,
      glow2,
    );
    canvas.drawCircle(
      Offset(size.width * 0.12, size.height * 0.86),
      190,
      glow1,
    );
    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.14),
      210,
      ring,
    );
    canvas.drawCircle(
      Offset(size.width * 0.12, size.height * 0.86),
      250,
      ring,
    );

    // Subtle geometric dot matrix in top-right corner
    final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.09);
    for (var row = 0; row < 6; row++) {
      for (var col = 0; col < 8; col++) {
        final dx = size.width - 150 + col * 16.0;
        final dy = 36 + row * 16.0;
        canvas.drawCircle(Offset(dx, dy), 1.4, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RightCanvasPatternPainter extends CustomPainter {
  const _RightCanvasPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle soft emerald & warm blobs behind login card
    final softEmerald = Paint()
      ..color = const Color(0xFF1B6B4A).withValues(alpha: 0.045);
    final softAmber = Paint()
      ..color = const Color(0xFFD97706).withValues(alpha: 0.035);

    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.18),
      180,
      softEmerald,
    );
    canvas.drawCircle(
      Offset(size.width * 0.16, size.height * 0.84),
      170,
      softAmber,
    );

    // Subtle light dot pattern
    final dot = Paint()..color = const Color(0xFF16211B).withValues(alpha: 0.045);
    const step = 28.0;
    for (double y = 16; y < size.height; y += step) {
      for (double x = 16; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.1, dot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RecentLoginTile extends StatefulWidget {
  final RecentLoginAccount account;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _RecentLoginTile({
    required this.account,
    required this.selected,
    required this.onTap,
    required this.onRemove,
  });

  @override
  State<_RecentLoginTile> createState() => _RecentLoginTileState();
}

class _RecentLoginTileState extends State<_RecentLoginTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final acc = widget.account;
    final active = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          key: ValueKey('recent_login_${acc.identifier}'),
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: active
                ? PosColors.primarySoft
                : (_hovered ? PosColors.surfaceHover : PosColors.surfaceSubtle),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: active
                  ? PosColors.primary
                  : (_hovered ? PosColors.borderStrong : PosColors.border),
              width: active ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: active ? PosColors.primary : PosColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  getInitials(acc.name),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: active ? Colors.white : PosColors.primaryDark,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            acc.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: PosColors.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: PosColors.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: PosColors.border),
                          ),
                          child: Text(
                            acc.roleLabel,
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: PosColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      acc.identifier,
                      overflow: TextOverflow.ellipsis,
                      style: PosTheme.monoStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: PosColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: 'Hapus dari riwayat login',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onRemove,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.close_rounded,
                      size: 15,
                      color: PosColors.textMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
