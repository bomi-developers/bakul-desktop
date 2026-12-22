import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';

class ApiConfig {
  static const String defaultBaseUrl = 'https://gainful-mistyrose-rail-90.hostingersite.com/api/v1';
  static const int defaultMasterRefreshMinutes = 5;
  static const List<int> allowedRefreshIntervals = [1, 5, 10, 15, 30];
  static const Duration connectTimeout = Duration(seconds: 8);
  static const Duration receiveTimeout = Duration(seconds: 15);
  static const Duration sendTimeout = Duration(seconds: 15);
  static const Duration syncRetryInterval = Duration(seconds: 15);

  static String normalizeBaseUrl(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) return defaultBaseUrl;
    return trimmed;
  }

  static String get deviceName {
    if (kIsWeb) return 'bakul-desktop-web';
    if (Platform.isMacOS) return 'bakul-desktop-macos';
    if (Platform.isWindows) return 'bakul-desktop-windows';
    if (Platform.isLinux) return 'bakul-desktop-linux';
    return 'bakul-desktop';
  }
}
