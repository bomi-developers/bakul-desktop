import '../models/pos_models.dart';

String formatRupiah(num amount) {
  final rounded = amount.round();
  final isNegative = rounded < 0;
  final absStr = rounded.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < absStr.length; i++) {
    if (i > 0 && (absStr.length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(absStr[i]);
  }
  return '${isNegative ? '-' : ''}Rp ${buffer.toString()}';
}

String formatCleanDecimal(double value, {int maxDecimals = 3}) {
  final fixed = value.toStringAsFixed(maxDecimals);
  if (!fixed.contains('.')) return fixed;
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}

String formatWeight(double kg) {
  final safeKg = kg.isNaN || kg < 0 ? 0.0 : kg;
  final grams = (safeKg * 1000).round();
  return '${formatCleanDecimal(safeKg)} kg ($grams g)';
}

String formatShortQty(CartItem item) {
  if (item.isWeighted) {
    return '${formatCleanDecimal(item.qty)} kg';
  }
  return '${item.qty.round()} ${item.unit}';
}

String formatCardCartPill(CartItem item) {
  if (item.isWeighted) {
    return '${formatCleanDecimal(item.qty, maxDecimals: 2)} kg';
  }
  return '${item.qty.round()}x';
}

String getInitials(String name) {
  final cleaned = name.replaceAll(RegExp(r'[^a-zA-Z0-9\s]'), ' ').trim();
  if (cleaned.isEmpty) return 'PR';
  final words = cleaned.split(RegExp(r'\s+'));
  if (words.length == 1) {
    final w = words.first;
    return (w.length >= 2 ? w.substring(0, 2) : w).toUpperCase();
  }
  return '${words[0][0]}${words[1][0]}'.toUpperCase();
}

const List<String> _weekdaysShort = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const List<String> _weekdaysLong = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];
const List<String> _monthsShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
const List<String> _monthsLong = [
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

String formatTimeId(DateTime dt) {
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}

String formatClockChip(DateTime dt) {
  final dayName = _weekdaysShort[dt.weekday - 1];
  final monthName = _monthsShort[dt.month - 1];
  return '$dayName, ${dt.day} $monthName, ${formatTimeId(dt)}';
}

String formatReceiptDate(DateTime dt) {
  final day = dt.day.toString().padLeft(2, '0');
  final month = _monthsShort[dt.month - 1];
  return '$day $month ${dt.year} ${formatTimeId(dt)}';
}

String formatFullDateId(DateTime dt) {
  final dayName = _weekdaysLong[dt.weekday - 1];
  final monthName = _monthsLong[dt.month - 1];
  return '$dayName, ${dt.day} $monthName ${dt.year}';
}
