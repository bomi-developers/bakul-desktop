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

  /// Extracts the web origin (`scheme://host[:port]`) from an API base URL
  /// such as `https://example.com/api/v1` -> `https://example.com`.
  static String webOriginFromApiBase(String? apiBaseUrl) {
    final base = normalizeBaseUrl(apiBaseUrl ?? defaultBaseUrl);
    final uri = Uri.tryParse(base);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'https://gainful-mistyrose-rail-90.hostingersite.com';
    }
    final portPart = uri.hasPort &&
            !((uri.scheme == 'http' && uri.port == 80) ||
                (uri.scheme == 'https' && uri.port == 443))
        ? ':${uri.port}'
        : '';
    return '${uri.scheme}://${uri.host}$portPart';
  }

  static bool _isLocalHost(String host) {
    final h = host.trim().toLowerCase();
    return h == 'localhost' || h == '127.0.0.1' || h == '0.0.0.0' || h == '::1';
  }

  /// Normalizes a product/media `gambar_url` returned by `bakul-backend-web`
  /// (`asset('storage/'.$gambar)`) against the active desktop [apiBaseUrl].
  ///
  /// Handles:
  /// - Full HTTPS/HTTP URLs from the web backend
  /// - Relative storage paths (`/storage/barang/...`, `storage/barang/...`, `barang/...`)
  /// - Misconfigured backend `APP_URL=http://localhost` when Desktop targets a remote server
  /// - Local desktop filesystem paths (left untouched for local image picker previews)
  static String resolveAssetUrl(String? rawUrl, {String? apiBaseUrl}) {
    final trimmed = (rawUrl ?? '').trim();
    if (trimmed.isEmpty) return '';

    final origin = webOriginFromApiBase(apiBaseUrl);
    final originUri = Uri.tryParse(origin);

    // Full HTTP(S) URL
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      final parsed = Uri.tryParse(trimmed);
      if (parsed == null || originUri == null) return trimmed;

      // Rewrite localhost/127.0.0.1 backend URLs to active remote server origin
      if (_isLocalHost(parsed.host) && !_isLocalHost(originUri.host)) {
        return Uri(
          scheme: originUri.scheme,
          host: originUri.host,
          port: originUri.hasPort ? originUri.port : null,
          path: parsed.path,
          query: parsed.hasQuery ? parsed.query : null,
          fragment: parsed.hasFragment ? parsed.fragment : null,
        ).toString();
      }

      // Upgrade http -> https when targeting the same https API host
      if (parsed.scheme == 'http' &&
          originUri.scheme == 'https' &&
          parsed.host.toLowerCase() == originUri.host.toLowerCase()) {
        return Uri(
          scheme: 'https',
          host: parsed.host,
          port: (parsed.hasPort && parsed.port != 80) ? parsed.port : null,
          path: parsed.path,
          query: parsed.hasQuery ? parsed.query : null,
          fragment: parsed.hasFragment ? parsed.fragment : null,
        ).toString();
      }

      return trimmed;
    }

    // Relative storage paths emitted by Laravel backend
    if (lower.startsWith('/storage/')) {
      return '$origin$trimmed';
    }
    if (lower.startsWith('storage/')) {
      return '$origin/$trimmed';
    }
    if (lower.startsWith('barang/') ||
        lower.startsWith('pegawai/') ||
        lower.startsWith('lokasi/')) {
      return '$origin/storage/$trimmed';
    }

    // Otherwise assume local desktop file path (e.g. /Users/... or C:\...)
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
