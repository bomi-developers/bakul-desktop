import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../models/shortcut_config.dart';
import '../../state/pos_controller.dart';
import '../../theme/pos_theme.dart';
import '../smooth_scroll_view.dart';
import 'modal_shell.dart';

class ShortcutsModal extends StatefulWidget {
  final PosController controller;

  const ShortcutsModal({super.key, required this.controller});

  @override
  State<ShortcutsModal> createState() => _ShortcutsModalState();
}

class _ShortcutsModalState extends State<ShortcutsModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  ShortcutGroup? _groupFilter;
  PosShortcutAction? _recordingAction;
  String? _conflictError;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onRecordKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onRecordKey);
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _onRecordKey(KeyEvent event) {
    if (_recordingAction == null) return false;
    if (event is! KeyDownEvent) return false;
    if (!mounted) return false;

    final key = event.logicalKey;

    // Esc cancels recording without closing the modal
    if (key == LogicalKeyboardKey.escape) {
      setState(() {
        _recordingAction = null;
        _conflictError = null;
      });
      return true;
    }

    // Ignore modifier-only presses while user holds Ctrl / Alt / Shift
    if (ShortcutCombo.isModifierOnlyKey(key)) return true;

    final hw = HardwareKeyboard.instance;
    final combo = ShortcutCombo(
      key,
      ctrl: hw.isControlPressed || hw.isMetaPressed,
      alt: hw.isAltPressed,
      shift: hw.isShiftPressed,
    );

    final action = _recordingAction!;
    final error = widget.controller.updateShortcut(action, combo);
    setState(() {
      if (error != null) {
        _conflictError = error;
      } else {
        _conflictError = null;
        _recordingAction = null;
      }
    });
    return true;
  }

  void _startRecording(PosShortcutAction action) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _recordingAction = action;
      _conflictError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final q = _query.trim().toLowerCase();

        final actions = PosShortcutAction.values.where((a) {
          if (_groupFilter != null && a.group != _groupFilter) return false;
          if (q.isNotEmpty) {
            final keyText = ctrl.shortcutLabel(a).toLowerCase();
            return a.label.toLowerCase().contains(q) ||
                a.description.toLowerCase().contains(q) ||
                keyText.contains(q);
          }
          return true;
        }).toList();

        final customCount = ctrl.customizedShortcutCount;

        return PosModalShell(
          maxWidth: 700,
          titleWidget: PosModalTitle(
            title: 'Pengaturan Pintasan Keyboard POS',
            subtitle: customCount > 0
                ? 'Klik tombol shortcut untuk mengubah langsung • $customCount pintasan dikustomisasi'
                : 'Klik tombol shortcut di kanan atau tombol Ubah untuk menyesuaikan tombol kasir',
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Live Recording Banner
              if (_recordingAction != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: _conflictError != null
                        ? PosColors.dangerSoft
                        : PosColors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _conflictError != null
                          ? PosColors.dangerBorder
                          : PosColors.primary,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _conflictError != null
                            ? Icons.warning_amber_rounded
                            : Icons.keyboard_alt_rounded,
                        size: 19,
                        color: _conflictError != null
                            ? PosColors.danger
                            : PosColors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Merekam shortcut untuk "${_recordingAction!.label}"',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: _conflictError != null
                                    ? PosColors.danger
                                    : PosColors.primary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _conflictError ??
                                  'Tekan tombol atau kombinasi baru di keyboard (misal F3, Alt+K, Ctrl+B). Tekan Esc untuk batal.',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _conflictError != null
                                    ? PosColors.danger
                                    : PosColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      PosGhostBtn(
                        label: 'Batal',
                        onTap: () => setState(() {
                          _recordingAction = null;
                          _conflictError = null;
                        }),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Search & Group Filters
              SizedBox(
                height: 38,
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 17,
                      color: PosColors.textMuted,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 15),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                    hintText: 'Cari fungsi atau tombol (misal: Bayar, Diskon, F2)...',
                    hintStyle: const TextStyle(
                      color: PosColors.textMuted,
                      fontSize: 12.5,
                    ),
                    filled: true,
                    fillColor: PosColors.surfaceSubtle,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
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
              ),
              const SizedBox(height: 10),

              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _GroupPill(
                      label: 'Semua (${PosShortcutAction.values.length})',
                      active: _groupFilter == null,
                      onTap: () => setState(() => _groupFilter = null),
                    ),
                    ...ShortcutGroup.values.map((g) {
                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: _GroupPill(
                          label: g.label,
                          active: _groupFilter == g,
                          onTap: () => setState(() => _groupFilter = g),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Shortcuts List
              Container(
                height: 350,
                decoration: BoxDecoration(
                  color: PosColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: PosColors.border),
                ),
                clipBehavior: Clip.hardEdge,
                child: actions.isEmpty
                    ? const Center(
                        child: Text(
                          'Tidak ada pintasan yang cocok dengan pencarian',
                          style: TextStyle(
                            fontSize: 13,
                            color: PosColors.textSecondary,
                          ),
                        ),
                      )
                    : SmoothWheelScroll(
                        builder: (context, scrollCtrl) => ListView.builder(
                          controller: scrollCtrl,
                          itemExtent: 58,
                          itemCount: actions.length,
                          itemBuilder: (context, index) {
                            final action = actions[index];
                            final label = ctrl.shortcutLabel(action);
                            final isRecording = _recordingAction == action;
                            final isCustomized =
                                ctrl.isShortcutCustomized(action);

                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              decoration: BoxDecoration(
                                color: isRecording
                                    ? PosColors.primarySoft
                                    : PosColors.surface,
                                border: const Border(
                                  bottom: BorderSide(
                                    color: PosColors.border,
                                    width: 1,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                action.label,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: PosColors.text,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: PosColors.surfaceSubtle,
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                                border: Border.all(
                                                  color: PosColors.border,
                                                ),
                                              ),
                                              child: Text(
                                                action.group.label,
                                                style: const TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: PosColors.textMuted,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          action.description,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: PosColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),

                                  // Keybinding Badge (click directly to record)
                                  MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: GestureDetector(
                                      onTap: () => _startRecording(action),
                                      child: Container(
                                        constraints: const BoxConstraints(
                                          minWidth: 74,
                                        ),
                                        height: 30,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isRecording
                                              ? PosColors.primary
                                              : (isCustomized
                                                  ? PosColors.amberSoft
                                                  : PosColors.surfaceSubtle),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: isRecording
                                                ? PosColors.primary
                                                : (isCustomized
                                                    ? PosColors.amberBorder
                                                    : PosColors.borderStrong),
                                            width: isRecording ? 1.5 : 1,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          isRecording ? 'Tekan...' : label,
                                          style: PosTheme.monoStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: isRecording
                                                ? Colors.white
                                                : (isCustomized
                                                    ? PosColors.amber
                                                    : PosColors.primary),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                  const SizedBox(width: 6),

                                  // Reset single binding button
                                  SizedBox(
                                    width: 28,
                                    child: isCustomized
                                        ? Tooltip(
                                            message: 'Reset ke default',
                                            child: InkWell(
                                              onTap: () =>
                                                  ctrl.resetShortcut(action),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              child: const SizedBox(
                                                width: 28,
                                                height: 28,
                                                child: Icon(
                                                  Icons.restart_alt_rounded,
                                                  size: 16,
                                                  color: PosColors.textMuted,
                                                ),
                                              ),
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
              ),

              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: PosColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: PosColors.border),
                ),
                child: const Text(
                  'Navigasi tetap aktif: Panah ↑↓←→ pindah produk, Alt+↑/↓ pindah item keranjang, Esc tutup modal/batal, dan Alt+1/2/3 + F1 (Uang Pas) di Modal Pembayaran.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: PosColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          footerActions: [
            if (customCount > 0)
              PosGhostBtn(
                label: 'Reset Semua Default',
                onTap: () {
                  setState(() {
                    _recordingAction = null;
                    _conflictError = null;
                  });
                  ctrl.resetAllShortcuts();
                },
              ),
            PosPrimaryBtn(
              label: 'Selesai',
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }
}

class _GroupPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _GroupPill({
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : PosColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
