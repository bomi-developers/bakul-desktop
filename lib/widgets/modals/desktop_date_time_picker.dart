import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../theme/pos_theme.dart';
import '../../utils/formatters.dart';
import 'modal_shell.dart';

/// Shows a desktop-native calendar Date Picker (with Indonesian labels, quick
/// date presets, month/year dropdowns, direct date input, and optional 24h time
/// columns — replacing Android's Material DatePicker).
Future<DateTime?> showDesktopDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String title = 'Pilih Tanggal',
  bool showQuickPresets = true,
  bool includeTime = false,
}) {
  return showPosModal<DateTime>(
    context: context,
    builder: (_) => DesktopDatePickerModal(
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      title: title,
      showQuickPresets: showQuickPresets,
      includeTime: includeTime,
    ),
  );
}

/// Shows a desktop-native 24-hour Time Picker (with hour/minute columns,
/// direct `HH:MM` keyboard input, and quick presets — replacing Android's
/// radial clock TimePicker).
Future<TimeOfDay?> showDesktopTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  String title = 'Pilih Waktu',
}) {
  return showPosModal<TimeOfDay>(
    context: context,
    builder: (_) => DesktopTimePickerModal(
      initialTime: initialTime,
      title: title,
    ),
  );
}

class DesktopDatePickerModal extends StatefulWidget {
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final String title;
  final bool showQuickPresets;
  final bool includeTime;

  const DesktopDatePickerModal({
    super.key,
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
    this.title = 'Pilih Tanggal',
    this.showQuickPresets = true,
    this.includeTime = false,
  });

  @override
  State<DesktopDatePickerModal> createState() => _DesktopDatePickerModalState();
}

class _DesktopDatePickerModalState extends State<DesktopDatePickerModal> {
  static const List<String> _months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  static const List<String> _weekdays = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  late DateTime _firstDay;
  late DateTime _lastDay;
  late DateTime _selectedDate;
  late int _viewYear;
  late int _viewMonth;
  late int _hour;
  late int _minute;
  late final TextEditingController _dateInputCtrl;
  String? _inputError;

  DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    _firstDay = _dayOnly(widget.firstDate);
    _lastDay = _dayOnly(widget.lastDate);
    var initDay = _dayOnly(widget.initialDate);
    if (initDay.isBefore(_firstDay)) initDay = _firstDay;
    if (initDay.isAfter(_lastDay)) initDay = _lastDay;
    _selectedDate = initDay;
    _viewYear = initDay.year;
    _viewMonth = initDay.month;
    _hour = widget.initialDate.hour;
    _minute = widget.initialDate.minute;
    _dateInputCtrl = TextEditingController(text: _formatInputDate(initDay));
  }

  @override
  void dispose() {
    _dateInputCtrl.dispose();
    super.dispose();
  }

  String _formatInputDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  bool _isAllowed(DateTime day) {
    final clean = _dayOnly(day);
    return !clean.isBefore(_firstDay) && !clean.isAfter(_lastDay);
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _selectDay(DateTime day, {bool confirmImmediately = false}) {
    final clean = _dayOnly(day);
    if (!_isAllowed(clean)) return;
    setState(() {
      _selectedDate = clean;
      _viewYear = clean.year;
      _viewMonth = clean.month;
      _dateInputCtrl.text = _formatInputDate(clean);
      _inputError = null;
    });
    if (confirmImmediately && !widget.includeTime) {
      _confirm();
    }
  }

  void _shiftMonth(int delta) {
    final next = DateTime(_viewYear, _viewMonth + delta, 1);
    final minMonth = DateTime(_firstDay.year, _firstDay.month, 1);
    final maxMonth = DateTime(_lastDay.year, _lastDay.month, 1);
    if (next.isBefore(minMonth) || next.isAfter(maxMonth)) return;
    setState(() {
      _viewYear = next.year;
      _viewMonth = next.month;
    });
  }

  void _applyTypedDate(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return;

    DateTime? parsed;
    // Supports DD/MM/YYYY, DD-MM-YYYY, or YYYY-MM-DD
    final dmy = RegExp(r'^(\d{1,2})[/\-](\d{1,2})[/\-](\d{4})$').firstMatch(text);
    final ymd = RegExp(r'^(\d{4})[/\-](\d{1,2})[/\-](\d{1,2})$').firstMatch(text);
    if (dmy != null) {
      final d = int.tryParse(dmy.group(1)!);
      final m = int.tryParse(dmy.group(2)!);
      final y = int.tryParse(dmy.group(3)!);
      if (d != null && m != null && y != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        final candidate = DateTime(y, m, d);
        if (candidate.year == y && candidate.month == m && candidate.day == d) {
          parsed = candidate;
        }
      }
    } else if (ymd != null) {
      final y = int.tryParse(ymd.group(1)!);
      final m = int.tryParse(ymd.group(2)!);
      final d = int.tryParse(ymd.group(3)!);
      if (d != null && m != null && y != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        final candidate = DateTime(y, m, d);
        if (candidate.year == y && candidate.month == m && candidate.day == d) {
          parsed = candidate;
        }
      }
    }

    if (parsed == null) {
      setState(() => _inputError = 'Format tanggal: DD/MM/YYYY');
      return;
    }
    if (!_isAllowed(parsed)) {
      setState(() => _inputError = 'Tanggal di luar rentang yang diizinkan');
      return;
    }
    _selectDay(parsed);
  }

  void _confirm() {
    final result = widget.includeTime
        ? DateTime(
            _selectedDate.year,
            _selectedDate.month,
            _selectedDate.day,
            _hour,
            _minute,
          )
        : _selectedDate;
    Navigator.of(context).pop(result);
  }

  List<DateTime> _buildCalendarCells() {
    final firstOfMonth = DateTime(_viewYear, _viewMonth, 1);
    final leading = firstOfMonth.weekday - 1; // Monday = 1 -> 0 leading
    final start = firstOfMonth.subtract(Duration(days: leading));
    return List.generate(42, (i) => start.add(Duration(days: i)));
  }

  @override
  Widget build(BuildContext context) {
    final today = _dayOnly(DateTime.now());
    final cells = _buildCalendarCells();
    final minMonth = DateTime(_firstDay.year, _firstDay.month, 1);
    final maxMonth = DateTime(_lastDay.year, _lastDay.month, 1);
    final curMonth = DateTime(_viewYear, _viewMonth, 1);
    final canPrevMonth = curMonth.isAfter(minMonth);
    final canNextMonth = curMonth.isBefore(maxMonth);

    final years = <int>[
      for (int y = _firstDay.year; y <= _lastDay.year; y++) y,
    ];

    final presets = <({String label, DateTime date})>[
      (label: 'Hari Ini', date: today),
      (label: 'Kemarin', date: today.subtract(const Duration(days: 1))),
      (label: '3 Hari Lalu', date: today.subtract(const Duration(days: 3))),
      (label: '7 Hari Lalu', date: today.subtract(const Duration(days: 7))),
      (label: 'Awal Bulan', date: DateTime(today.year, today.month, 1)),
      (
        label: 'Akhir Bulan Lalu',
        date: DateTime(today.year, today.month, 0),
      ),
    ].where((p) => _isAllowed(p.date)).toList();

    final maxWidth = widget.includeTime
        ? (widget.showQuickPresets ? 640.0 : 500.0)
        : (widget.showQuickPresets ? 496.0 : 356.0);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
        const SingleActivator(LogicalKeyboardKey.enter): _confirm,
      },
      child: Focus(
        autofocus: true,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Material(
              color: Colors.transparent,
              child: Container(
                key: const ValueKey('modal_desktop_date_picker'),
                constraints: BoxConstraints(maxWidth: maxWidth),
                decoration: BoxDecoration(
                  color: PosColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: PosColors.borderStrong),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x2216211B),
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                clipBehavior: Clip.hardEdge,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Compact Desktop Header
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                      decoration: const BoxDecoration(
                        color: PosColors.surfaceSubtle,
                        border: Border(
                          bottom: BorderSide(color: PosColors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_month_rounded,
                            size: 17,
                            color: PosColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.title,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: PosColors.text,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => Navigator.of(context).pop(),
                            borderRadius: BorderRadius.circular(7),
                            child: Container(
                              width: 26,
                              height: 26,
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: PosColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Body: Quick Presets | Calendar Grid | Optional Time Column
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.showQuickPresets && presets.isNotEmpty)
                            Container(
                              width: 146,
                              padding: const EdgeInsets.all(10),
                              decoration: const BoxDecoration(
                                color: PosColors.surfaceSubtle,
                                border: Border(
                                  right: BorderSide(color: PosColors.border),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.fromLTRB(6, 2, 6, 6),
                                    child: Text(
                                      'PINTASAN',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.6,
                                        color: PosColors.textMuted,
                                      ),
                                    ),
                                  ),
                                  ...presets.map((p) {
                                    final active =
                                        _sameDay(p.date, _selectedDate);
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 3),
                                      child: _PresetTile(
                                        label: p.label,
                                        active: active,
                                        onTap: () => _selectDay(
                                          p.date,
                                          confirmImmediately:
                                              !widget.includeTime,
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),

                          // Calendar Grid
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Direct Date Text Input
                                  SizedBox(
                                    height: 34,
                                    child: TextField(
                                      key: const ValueKey(
                                        'input_desktop_date_text',
                                      ),
                                      controller: _dateInputCtrl,
                                      onSubmitted: _applyTypedDate,
                                      style: PosTheme.numStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        prefixIcon: const Icon(
                                          Icons.edit_calendar_outlined,
                                          size: 15,
                                          color: PosColors.textMuted,
                                        ),
                                        hintText: 'DD/MM/YYYY',
                                        hintStyle: const TextStyle(
                                          fontSize: 12,
                                          color: PosColors.textMuted,
                                        ),
                                        filled: true,
                                        fillColor: PosColors.surfaceSubtle,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 7,
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          borderSide: BorderSide(
                                            color: _inputError != null
                                                ? PosColors.danger
                                                : PosColors.border,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          borderSide: const BorderSide(
                                            color: PosColors.primary,
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (_inputError != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      _inputError!,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: PosColors.danger,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 10),

                                  // Month & Year Dropdowns + < > Arrows
                                  Row(
                                    children: [
                                      _MiniArrowBtn(
                                        icon: Icons.chevron_left_rounded,
                                        enabled: canPrevMonth,
                                        onTap: () => _shiftMonth(-1),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        flex: 3,
                                        child: _CompactDropdown<int>(
                                          value: _viewMonth,
                                          items: List.generate(
                                            12,
                                            (i) => DropdownMenuItem(
                                              value: i + 1,
                                              child: Text(_months[i]),
                                            ),
                                          ),
                                          onChanged: (m) {
                                            if (m == null) return;
                                            setState(() => _viewMonth = m);
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        flex: 2,
                                        child: _CompactDropdown<int>(
                                          value: years.contains(_viewYear)
                                              ? _viewYear
                                              : years.last,
                                          items: years
                                              .map(
                                                (y) => DropdownMenuItem(
                                                  value: y,
                                                  child: Text('$y'),
                                                ),
                                              )
                                              .toList(),
                                          onChanged: (y) {
                                            if (y == null) return;
                                            setState(() => _viewYear = y);
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      _MiniArrowBtn(
                                        icon: Icons.chevron_right_rounded,
                                        enabled: canNextMonth,
                                        onTap: () => _shiftMonth(1),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  // Weekday Headers
                                  Row(
                                    children: _weekdays.map((w) {
                                      return Expanded(
                                        child: Center(
                                          child: Text(
                                            w,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: PosColors.textMuted,
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                  const SizedBox(height: 6),

                                  // 6x7 Day Grid
                                  ...List.generate(6, (rowIdx) {
                                    final week =
                                        cells.sublist(rowIdx * 7, rowIdx * 7 + 7);
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 3),
                                      child: Row(
                                        children: week.map((day) {
                                          final inMonth =
                                              day.month == _viewMonth &&
                                                  day.year == _viewYear;
                                          final allowed = _isAllowed(day);
                                          final isSelected =
                                              _sameDay(day, _selectedDate);
                                          final isToday = _sameDay(day, today);
                                          return Expanded(
                                            child: _DayCell(
                                              day: day.day,
                                              inMonth: inMonth,
                                              enabled: allowed,
                                              selected: isSelected,
                                              isToday: isToday,
                                              onTap: () => _selectDay(day),
                                              onDoubleTap: () => _selectDay(
                                                day,
                                                confirmImmediately: true,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ),

                          if (widget.includeTime)
                            Container(
                              width: 152,
                              padding: const EdgeInsets.all(12),
                              decoration: const BoxDecoration(
                                color: PosColors.surfaceSubtle,
                                border: Border(
                                  left: BorderSide(color: PosColors.border),
                                ),
                              ),
                              child: _DesktopTimeColumns(
                                hour: _hour,
                                minute: _minute,
                                onChanged: (h, m) => setState(() {
                                  _hour = h;
                                  _minute = m;
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),

                    // Footer
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: const BoxDecoration(
                        color: PosColors.surfaceSubtle,
                        border: Border(
                          top: BorderSide(color: PosColors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              widget.includeTime
                                  ? '${formatFullDateId(_selectedDate)}, ${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}'
                                  : formatFullDateId(_selectedDate),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: PosColors.primaryDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          PosGhostBtn(
                            label: 'Batal',
                            onTap: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: 6),
                          PosPrimaryBtn(
                            key: const ValueKey('btn_desktop_date_confirm'),
                            label: 'Pilih',
                            onTap: _confirm,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DesktopTimePickerModal extends StatefulWidget {
  final TimeOfDay initialTime;
  final String title;

  const DesktopTimePickerModal({
    super.key,
    required this.initialTime,
    this.title = 'Pilih Waktu',
  });

  @override
  State<DesktopTimePickerModal> createState() => _DesktopTimePickerModalState();
}

class _DesktopTimePickerModalState extends State<DesktopTimePickerModal> {
  late int _hour;
  late int _minute;

  @override
  void initState() {
    super.initState();
    _hour = widget.initialTime.hour;
    _minute = widget.initialTime.minute;
  }

  void _confirm() {
    Navigator.of(context).pop(TimeOfDay(hour: _hour, minute: _minute));
  }

  @override
  Widget build(BuildContext context) {
    final now = TimeOfDay.now();
    final quickTimes = [
      (label: '08:00', h: 8, m: 0),
      (label: '12:00', h: 12, m: 0),
      (label: '14:00', h: 14, m: 0),
      (label: '18:00', h: 18, m: 0),
      (label: 'Sekarang', h: now.hour, m: now.minute),
    ];

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
        const SingleActivator(LogicalKeyboardKey.enter): _confirm,
      },
      child: Focus(
        autofocus: true,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Material(
              color: Colors.transparent,
              child: Container(
                key: const ValueKey('modal_desktop_time_picker'),
                constraints: const BoxConstraints(maxWidth: 320),
                decoration: BoxDecoration(
                  color: PosColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: PosColors.borderStrong),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x2216211B),
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                clipBehavior: Clip.hardEdge,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                      decoration: const BoxDecoration(
                        color: PosColors.surfaceSubtle,
                        border: Border(
                          bottom: BorderSide(color: PosColors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 17,
                            color: PosColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.title,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: PosColors.text,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => Navigator.of(context).pop(),
                            borderRadius: BorderRadius.circular(7),
                            child: Container(
                              width: 26,
                              height: 26,
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: PosColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 224,
                            child: _DesktopTimeColumns(
                              hour: _hour,
                              minute: _minute,
                              onChanged: (h, m) => setState(() {
                                _hour = h;
                                _minute = m;
                              }),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: quickTimes.map((qt) {
                              return MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () => setState(() {
                                    _hour = qt.h;
                                    _minute = qt.m;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: PosColors.surfaceSubtle,
                                      borderRadius: BorderRadius.circular(7),
                                      border: Border.all(
                                        color: PosColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      qt.label,
                                      style: PosTheme.numStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: PosColors.textSecondary,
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: const BoxDecoration(
                        color: PosColors.surfaceSubtle,
                        border: Border(
                          top: BorderSide(color: PosColors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          Text(
                            '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')} WIB',
                            style: PosTheme.numStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: PosColors.primaryDark,
                            ),
                          ),
                          const Spacer(),
                          PosGhostBtn(
                            label: 'Batal',
                            onTap: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: 6),
                          PosPrimaryBtn(
                            key: const ValueKey('btn_desktop_time_confirm'),
                            label: 'Pilih',
                            onTap: _confirm,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopTimeColumns extends StatefulWidget {
  final int hour;
  final int minute;
  final void Function(int hour, int minute) onChanged;

  const _DesktopTimeColumns({
    required this.hour,
    required this.minute,
    required this.onChanged,
  });

  @override
  State<_DesktopTimeColumns> createState() => _DesktopTimeColumnsState();
}

class _DesktopTimeColumnsState extends State<_DesktopTimeColumns> {
  late final TextEditingController _hourCtrl;
  late final TextEditingController _minCtrl;

  @override
  void initState() {
    super.initState();
    _hourCtrl =
        TextEditingController(text: widget.hour.toString().padLeft(2, '0'));
    _minCtrl =
        TextEditingController(text: widget.minute.toString().padLeft(2, '0'));
  }

  @override
  void didUpdateWidget(covariant _DesktopTimeColumns oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hStr = widget.hour.toString().padLeft(2, '0');
    final mStr = widget.minute.toString().padLeft(2, '0');
    if (_hourCtrl.text != hStr) _hourCtrl.text = hStr;
    if (_minCtrl.text != mStr) _minCtrl.text = mStr;
  }

  @override
  void dispose() {
    _hourCtrl.dispose();
    _minCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Direct HH : MM Desktop Input
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 32,
                child: TextField(
                  controller: _hourCtrl,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  onChanged: (v) {
                    final parsed = int.tryParse(v);
                    if (parsed != null && parsed >= 0 && parsed <= 23) {
                      widget.onChanged(parsed, widget.minute);
                    }
                  },
                  style: PosTheme.numStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: PosColors.surface,
                    contentPadding: const EdgeInsets.symmetric(vertical: 7),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(7),
                      borderSide: const BorderSide(color: PosColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(7),
                      borderSide: const BorderSide(
                        color: PosColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 5),
              child: Text(
                ':',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
              ),
            ),
            Expanded(
              child: SizedBox(
                height: 32,
                child: TextField(
                  controller: _minCtrl,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  onChanged: (v) {
                    final parsed = int.tryParse(v);
                    if (parsed != null && parsed >= 0 && parsed <= 59) {
                      widget.onChanged(widget.hour, parsed);
                    }
                  },
                  style: PosTheme.numStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: PosColors.surface,
                    contentPadding: const EdgeInsets.symmetric(vertical: 7),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(7),
                      borderSide: const BorderSide(color: PosColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(7),
                      borderSide: const BorderSide(
                        color: PosColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Row(
          children: [
            Expanded(
              child: Center(
                child: Text(
                  'JAM',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: PosColors.textMuted,
                  ),
                ),
              ),
            ),
            SizedBox(width: 6),
            Expanded(
              child: Center(
                child: Text(
                  'MENIT',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: PosColors.textMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: _TimeNumberList(
                  count: 24,
                  selected: widget.hour,
                  onSelect: (h) => widget.onChanged(h, widget.minute),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _TimeNumberList(
                  count: 60,
                  selected: widget.minute,
                  onSelect: (m) => widget.onChanged(widget.hour, m),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TimeNumberList extends StatelessWidget {
  final int count;
  final int selected;
  final ValueChanged<int> onSelect;

  const _TimeNumberList({
    required this.count,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: PosColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: PosColors.border),
      ),
      clipBehavior: Clip.hardEdge,
      child: ListView.builder(
        itemCount: count,
        itemExtent: 28,
        itemBuilder: (_, idx) {
          final active = idx == selected;
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(idx),
              child: Container(
                color: active ? PosColors.primary : Colors.transparent,
                alignment: Alignment.center,
                child: Text(
                  idx.toString().padLeft(2, '0'),
                  style: PosTheme.numStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    color: active ? Colors.white : PosColors.text,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PresetTile extends StatefulWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _PresetTile({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  State<_PresetTile> createState() => _PresetTileState();
}

class _PresetTileState extends State<_PresetTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(
            color: widget.active
                ? PosColors.primary
                : (_hovered ? PosColors.primarySoft : Colors.transparent),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            widget.label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: widget.active ? FontWeight.w700 : FontWeight.w600,
              color: widget.active
                  ? Colors.white
                  : (_hovered ? PosColors.primaryDark : PosColors.text),
            ),
          ),
        ),
      ),
    );
  }
}

class _DayCell extends StatefulWidget {
  final int day;
  final bool inMonth;
  final bool enabled;
  final bool selected;
  final bool isToday;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;

  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.enabled,
    required this.selected,
    required this.isToday,
    required this.onTap,
    required this.onDoubleTap,
  });

  @override
  State<_DayCell> createState() => _DayCellState();
}

class _DayCellState extends State<_DayCell> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    final selected = widget.selected;

    Color bg = Colors.transparent;
    if (selected) {
      bg = PosColors.primary;
    } else if (enabled && _hovered) {
      bg = PosColors.primarySoft;
    }

    Color fg;
    if (selected) {
      fg = Colors.white;
    } else if (!enabled) {
      fg = PosColors.textMuted.withValues(alpha: 0.35);
    } else if (!widget.inMonth) {
      fg = PosColors.textMuted.withValues(alpha: 0.65);
    } else if (widget.isToday) {
      fg = PosColors.primary;
    } else {
      fg = PosColors.text;
    }

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? widget.onTap : null,
        onDoubleTap: enabled ? widget.onDoubleTap : null,
        child: Container(
          height: 32,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: widget.isToday && !selected
                ? Border.all(color: PosColors.primary, width: 1.3)
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            '${widget.day}',
            style: PosTheme.numStyle(
              fontSize: 12.5,
              fontWeight: (selected || widget.isToday)
                  ? FontWeight.w800
                  : FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniArrowBtn extends StatefulWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _MiniArrowBtn({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  State<_MiniArrowBtn> createState() => _MiniArrowBtnState();
}

class _MiniArrowBtnState extends State<_MiniArrowBtn> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? widget.onTap : null,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: enabled && _hovered
                ? PosColors.primarySoft
                : PosColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color:
                  enabled && _hovered ? PosColors.primary : PosColors.border,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            widget.icon,
            size: 17,
            color: enabled
                ? (_hovered ? PosColors.primary : PosColors.text)
                : PosColors.textMuted.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }
}

class _CompactDropdown<T> extends StatelessWidget {
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  const _CompactDropdown({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: PosColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: PosColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 15,
            color: PosColors.textSecondary,
          ),
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: PosColors.text,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
