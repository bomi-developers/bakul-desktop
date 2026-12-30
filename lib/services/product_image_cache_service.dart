import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';
import '../config/api_config.dart';

/// Snapshot of persistent product image disk cache usage.
class ImageCacheStats {
  final int fileCount;
  final int totalBytes;
  final int maxBytes;
  final int maxFiles;
  final String directoryPath;

  const ImageCacheStats({
    required this.fileCount,
    required this.totalBytes,
    required this.maxBytes,
    required this.maxFiles,
    required this.directoryPath,
  });

  String get formattedSize {
    if (totalBytes < 1024) return '$totalBytes B';
    if (totalBytes < 1024 * 1024) {
      return '${(totalBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(totalBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class _DiskImageMeta {
  final String fileName;
  final String url;
  final int sizeBytes;
  int lastAccessedMs;

  _DiskImageMeta({
    required this.fileName,
    required this.url,
    required this.sizeBytes,
    required this.lastAccessedMs,
  });

  Map<String, dynamic> toJson() => {
        'fileName': fileName,
        'url': url,
        'sizeBytes': sizeBytes,
        'lastAccessedMs': lastAccessedMs,
      };

  static _DiskImageMeta? fromJson(Map<String, dynamic> json) {
    final fileName = (json['fileName'] ?? '').toString();
    if (fileName.isEmpty) return null;
    return _DiskImageMeta(
      fileName: fileName,
      url: (json['url'] ?? '').toString(),
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      lastAccessedMs: (json['lastAccessedMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Offline-first persistent disk cache for product images fetched from `bakul-backend-web`.
///
/// Storage design for Windows & Desktop:
/// 1. **Persistent Disk Primary Store**: Every downloaded product image is persisted to
///    `<ApplicationSupportDirectory>/bakul_pos_cache/image_cache/` with Windows-safe atomic
///    writes (`.tmp` -> `.bak` -> swap) and a durable `index.json` manifest so images survive
///    Windows shutdown, restart, and power loss.
/// 2. **Bounded RAM L1 Cache**: Keeps only a small LRU map (`maxMemoryEntries`, default 80)
///    in RAM so memory usage never grows unbounded while still allowing frame-1 lookup.
/// 3. **Bounded Disk Quota (LRU Pruning)**: Automatically trims least-recently-used image
///    files when exceeding `maxDiskBytes` (default 150 MB) or `maxDiskFiles` (default 1,500).
/// 4. **Integrity Protection**: Validates raster image magic bytes (PNG/JPEG/WebP/GIF) so
///    HTML error pages or truncated payloads are never cached.
class ProductImageCacheService extends ChangeNotifier {
  static final ProductImageCacheService instance = ProductImageCacheService._();

  static const int defaultMaxMemoryEntries = 80;
  static const int defaultMaxDiskBytes = 150 * 1024 * 1024; // 150 MB
  static const int defaultMaxDiskFiles = 1500;
  static const String _manifestFileName = 'index.json';

  ProductImageCacheService._();

  Dio _dio = _buildDefaultDio();
  Directory? _cacheDir;
  bool _initialized = false;
  Future<void>? _initFuture;
  bool _isOffline = false;
  String _apiBaseUrl = ApiConfig.defaultBaseUrl;
  int _reconnectEpoch = 0;

  int _maxMemoryEntries = defaultMaxMemoryEntries;
  int _maxDiskBytes = defaultMaxDiskBytes;
  int _maxDiskFiles = defaultMaxDiskFiles;

  // Bounded LRU RAM L1 cache (URL -> File handle)
  final LinkedHashMap<String, File> _memoryCache = LinkedHashMap<String, File>();
  // Disk file index (fileName -> File) populated from persistent disk on init
  final Map<String, File> _diskFileIndex = {};
  // Durable disk metadata (fileName -> size & lastAccessedMs) persisted to index.json
  final Map<String, _DiskImageMeta> _diskMeta = {};
  final Map<String, Future<File?>> _inFlight = {};
  Timer? _manifestFlushTimer;
  bool _manifestDirty = false;

  static Dio _buildDefaultDio() => Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 12),
          sendTimeout: const Duration(seconds: 8),
          headers: const {
            'Accept': 'image/webp,image/png,image/jpeg,image/*;q=0.8,*/*;q=0.5',
          },
        ),
      );

  bool get isOffline => _isOffline;
  String get apiBaseUrl => _apiBaseUrl;
  int get reconnectEpoch => _reconnectEpoch;
  int get memoryCacheCount => _memoryCache.length;
  int get diskCacheCount => _diskFileIndex.length;
  String get cacheDirectoryPath => _cacheDir?.path ?? '';

  void setApiBaseUrl(String baseUrl) {
    final normalized = ApiConfig.normalizeBaseUrl(baseUrl);
    if (_apiBaseUrl != normalized) {
      _apiBaseUrl = normalized;
      notifyListeners();
    }
  }

  void setOffline(bool offline) {
    if (_isOffline == offline) return;
    final restored = _isOffline && !offline;
    _isOffline = offline;
    if (restored) {
      _reconnectEpoch++;
    }
    notifyListeners();
  }

  void notifyNetworkRestored() {
    _isOffline = false;
    _reconnectEpoch++;
    notifyListeners();
  }

  /// Resolves a raw product `gambar_url` against the configured web/API origin.
  String resolveUrl(String rawUrl) =>
      ApiConfig.resolveAssetUrl(rawUrl, apiBaseUrl: _apiBaseUrl);

  /// True when [rawUrl] refers to a remote web/API image (full URL or Laravel storage path).
  static bool isRemoteImageSource(String rawUrl) {
    final lower = rawUrl.trim().toLowerCase();
    if (lower.isEmpty) return false;
    return lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('/storage/') ||
        lower.startsWith('storage/') ||
        lower.startsWith('barang/') ||
        lower.startsWith('pegawai/') ||
        lower.startsWith('lokasi/');
  }

  Future<void> init({Directory? customDirectory, Dio? dio}) {
    if (dio != null) {
      _dio = dio;
    }
    if (customDirectory != null) {
      _cacheDir = null;
      _initialized = false;
      _initFuture = null;
      _memoryCache.clear();
      _diskFileIndex.clear();
      _diskMeta.clear();
    }
    if (_initialized) return Future.value();
    return _initFuture ??= _doInit(customDirectory: customDirectory);
  }

  Future<void> _doInit({Directory? customDirectory}) async {
    if (kIsWeb) {
      _initialized = true;
      return;
    }
    try {
      final base = customDirectory ?? await getApplicationSupportDirectory();
      final dir = Directory(
        '${base.path}${Platform.pathSeparator}bakul_pos_cache${Platform.pathSeparator}image_cache',
      );
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _cacheDir = dir;
      _diskFileIndex.clear();
      _diskMeta.clear();

      // Load durable manifest (with .bak recovery if power loss corrupted primary)
      final loadedMeta = await _loadManifestFromDisk(dir);

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = _baseName(entity.path);

        // Clean orphan temp files left behind after an abrupt Windows power loss
        if (name.endsWith('.tmp')) {
          try {
            await entity.delete();
          } catch (_) {}
          continue;
        }
        if (name == _manifestFileName ||
            name == '$_manifestFileName.bak' ||
            name.endsWith('.bak')) {
          continue;
        }

        try {
          final length = await entity.length();
          if (length <= 0) {
            await entity.delete();
            continue;
          }
          _diskFileIndex[name] = entity;
          final existing = loadedMeta[name];
          if (existing != null) {
            _diskMeta[name] = _DiskImageMeta(
              fileName: name,
              url: existing.url,
              sizeBytes: length,
              lastAccessedMs: existing.lastAccessedMs > 0
                  ? existing.lastAccessedMs
                  : nowMs,
            );
          } else {
            int modifiedMs = nowMs;
            try {
              modifiedMs = (await entity.lastModified()).millisecondsSinceEpoch;
            } catch (_) {}
            _diskMeta[name] = _DiskImageMeta(
              fileName: name,
              url: '',
              sizeBytes: length,
              lastAccessedMs: modifiedMs,
            );
          }
        } catch (_) {}
      }

      await _pruneDiskCacheIfNeeded();
      await _persistManifestNow();
      _initialized = true;
    } catch (_) {
      _initialized = true;
    }
  }

  static String _baseName(String path) {
    final normalized = path.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    return idx == -1 ? normalized : normalized.substring(idx + 1);
  }

  void _rememberInBoundedRam(String url, File file) {
    _memoryCache.remove(url);
    _memoryCache[url] = file;
    while (_memoryCache.length > _maxMemoryEntries) {
      _memoryCache.remove(_memoryCache.keys.first);
    }
  }

  void _touchDiskAccess(String fileName, {String? url, int? sizeBytes}) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final current = _diskMeta[fileName];
    if (current != null) {
      current.lastAccessedMs = nowMs;
      if (sizeBytes != null && sizeBytes > 0 && current.sizeBytes != sizeBytes) {
        _diskMeta[fileName] = _DiskImageMeta(
          fileName: fileName,
          url: (url != null && url.isNotEmpty) ? url : current.url,
          sizeBytes: sizeBytes,
          lastAccessedMs: nowMs,
        );
      }
    } else {
      _diskMeta[fileName] = _DiskImageMeta(
        fileName: fileName,
        url: url ?? '',
        sizeBytes: sizeBytes ?? 0,
        lastAccessedMs: nowMs,
      );
    }
    _scheduleManifestFlush();
  }

  void _scheduleManifestFlush() {
    if (kIsWeb || _cacheDir == null) return;
    _manifestDirty = true;
    _manifestFlushTimer ??= Timer(const Duration(seconds: 2), () {
      _manifestFlushTimer = null;
      if (_manifestDirty) {
        unawaited(_persistManifestNow());
      }
    });
  }

  Future<Map<String, _DiskImageMeta>> _loadManifestFromDisk(
    Directory dir,
  ) async {
    final primary = File('${dir.path}${Platform.pathSeparator}$_manifestFileName');
    final backup = File('${primary.path}.bak');
    for (final candidate in [primary, backup]) {
      try {
        if (!await candidate.exists()) continue;
        final raw = await candidate.readAsString();
        if (raw.trim().isEmpty) continue;
        final decoded = jsonDecode(raw);
        if (decoded is! Map) continue;
        final entries = decoded['entries'];
        if (entries is! List) continue;
        final result = <String, _DiskImageMeta>{};
        for (final item in entries) {
          if (item is! Map) continue;
          final meta = _DiskImageMeta.fromJson(Map<String, dynamic>.from(item));
          if (meta != null) {
            result[meta.fileName] = meta;
          }
        }
        return result;
      } catch (_) {
        // Try backup on parse error
      }
    }
    return {};
  }

  Future<void> _persistManifestNow() async {
    final dir = _cacheDir;
    if (kIsWeb || dir == null) return;
    _manifestDirty = false;
    try {
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final payload = jsonEncode({
        'version': 1,
        'updatedAt': DateTime.now().toIso8601String(),
        'entries': _diskMeta.values.map((e) => e.toJson()).toList(),
      });
      final target = File('${dir.path}${Platform.pathSeparator}$_manifestFileName');
      await _atomicWriteBytes(target, utf8.encode(payload));
    } catch (_) {}
  }

  /// Windows-safe atomic file write:
  /// 1. Write complete payload to `.tmp` with `flush: true`.
  /// 2. If `target` exists, preserve previous good copy at `.bak` before replacing.
  /// 3. Rename `.tmp` into `target` (deleting target first on Windows if rename fails).
  /// 4. Remove `.bak` once `target` is safely committed.
  Future<void> _atomicWriteBytes(File target, List<int> bytes) async {
    final tmp = File('${target.path}.tmp');
    final bak = File('${target.path}.bak');

    await tmp.writeAsBytes(bytes, flush: true);

    if (await target.exists()) {
      try {
        if (await bak.exists()) {
          await bak.delete();
        }
        await target.copy(bak.path);
      } catch (_) {}

      try {
        await tmp.rename(target.path);
      } catch (_) {
        // Windows NTFS does not overwrite an existing destination on rename()
        try {
          if (await target.exists()) {
            await target.delete();
          }
          await tmp.rename(target.path);
        } catch (_) {
          await target.writeAsBytes(bytes, flush: true);
          if (await tmp.exists()) {
            try {
              await tmp.delete();
            } catch (_) {}
          }
        }
      }

      if (await bak.exists()) {
        try {
          await bak.delete();
        } catch (_) {}
      }
    } else {
      await tmp.rename(target.path);
    }
  }

  /// Enforces persistent disk LRU quota (`_maxDiskBytes` and `_maxDiskFiles`).
  Future<void> _pruneDiskCacheIfNeeded() async {
    if (kIsWeb || _diskMeta.isEmpty) return;

    var totalBytes = _diskMeta.values.fold<int>(0, (sum, e) => sum + e.sizeBytes);
    if (totalBytes <= _maxDiskBytes && _diskMeta.length <= _maxDiskFiles) {
      return;
    }

    final sorted = _diskMeta.values.toList()
      ..sort((a, b) => a.lastAccessedMs.compareTo(b.lastAccessedMs));

    for (final entry in sorted) {
      if (totalBytes <= _maxDiskBytes && _diskMeta.length <= _maxDiskFiles) {
        break;
      }
      final file = _diskFileIndex.remove(entry.fileName);
      _diskMeta.remove(entry.fileName);
      if (entry.url.isNotEmpty) {
        _memoryCache.remove(entry.url);
      }
      totalBytes -= entry.sizeBytes;
      if (file != null) {
        try {
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }
    }
  }

  /// Synchronous lookup for an already-cached image file on disk.
  /// Enables instant zero-flicker rendering both online and offline while keeping RAM bounded.
  File? getCachedFileSync(String rawUrl) {
    if (kIsWeb) return null;
    final url = resolveUrl(rawUrl);
    if (url.isEmpty || !isRemoteImageSource(url)) return null;

    final fileName = cacheFileNameForUrl(url);

    final mem = _memoryCache[url];
    if (mem != null) {
      try {
        if (mem.existsSync() && mem.lengthSync() > 0) {
          _rememberInBoundedRam(url, mem);
          _touchDiskAccess(fileName, url: url);
          return mem;
        }
      } catch (_) {}
      _memoryCache.remove(url);
    }

    final indexed = _diskFileIndex[fileName];
    if (indexed != null) {
      try {
        final len = indexed.lengthSync();
        if (indexed.existsSync() && len > 0) {
          _rememberInBoundedRam(url, indexed);
          _touchDiskAccess(fileName, url: url, sizeBytes: len);
          return indexed;
        }
      } catch (_) {}
      _diskFileIndex.remove(fileName);
      _diskMeta.remove(fileName);
    }

    final dir = _cacheDir;
    if (dir != null) {
      final candidate = File('${dir.path}${Platform.pathSeparator}$fileName');
      try {
        if (candidate.existsSync()) {
          final len = candidate.lengthSync();
          if (len > 0) {
            _diskFileIndex[fileName] = candidate;
            _rememberInBoundedRam(url, candidate);
            _touchDiskAccess(fileName, url: url, sizeBytes: len);
            return candidate;
          }
        }
      } catch (_) {}
    }

    return null;
  }

  bool isInFlight(String rawUrl) {
    final url = resolveUrl(rawUrl);
    return _inFlight.containsKey(url);
  }

  /// Returns the cached image [File] if available on disk; otherwise downloads & persists it
  /// to disk when online ([allowNetwork] defaults to `!isOffline`). Returns `null` when
  /// offline and not yet cached, or when download fails.
  Future<File?> getOrFetchImage(
    String rawUrl, {
    bool? allowNetwork,
  }) async {
    if (kIsWeb) return null;
    final url = resolveUrl(rawUrl);
    if (url.isEmpty || !isRemoteImageSource(url)) return null;

    if (!_initialized) {
      await init();
    }

    final existing = getCachedFileSync(url);
    if (existing != null) return existing;

    final canUseNetwork = allowNetwork ?? !_isOffline;
    if (!canUseNetwork) return null;

    final pending = _inFlight[url];
    if (pending != null) return pending;

    final future = _downloadAndCache(url);
    _inFlight[url] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(url);
    }
  }

  Future<File?> _downloadAndCache(String url) async {
    try {
      final response = await _dio.get<List<int>>(
        url,
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: true,
          validateStatus: (status) => status != null && status == 200,
        ),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty || !isValidImageBytes(bytes)) {
        return null;
      }

      final dir = _cacheDir;
      if (dir == null) return null;
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final fileName = cacheFileNameForUrl(url);
      final target = File('${dir.path}${Platform.pathSeparator}$fileName');

      await _atomicWriteBytes(target, bytes);

      _diskFileIndex[fileName] = target;
      _diskMeta[fileName] = _DiskImageMeta(
        fileName: fileName,
        url: url,
        sizeBytes: bytes.length,
        lastAccessedMs: DateTime.now().millisecondsSinceEpoch,
      );
      _rememberInBoundedRam(url, target);

      await _pruneDiskCacheIfNeeded();
      await _persistManifestNow();
      notifyListeners();
      return target;
    } catch (_) {
      return null;
    }
  }

  /// Proactively downloads and persists product images to disk in background with bounded
  /// concurrency so product photos remain visible after Windows shutdown/restart or offline.
  Future<void> prefetchUrls(
    Iterable<String> rawUrls, {
    int maxConcurrent = 4,
  }) async {
    if (kIsWeb || _isOffline) return;
    if (!_initialized) {
      await init();
    }

    final toFetch = <String>[];
    final seen = <String>{};
    for (final raw in rawUrls) {
      final resolved = resolveUrl(raw);
      if (resolved.isEmpty || !isRemoteImageSource(resolved)) continue;
      if (!seen.add(resolved)) continue;
      if (getCachedFileSync(resolved) != null) continue;
      toFetch.add(resolved);
    }

    if (toFetch.isEmpty) return;

    var cursor = 0;
    final workerCount = maxConcurrent.clamp(1, toFetch.length);
    Future<void> worker() async {
      while (cursor < toFetch.length && !_isOffline) {
        final idx = cursor++;
        await getOrFetchImage(toFetch[idx], allowNetwork: true);
      }
    }

    await Future.wait(List.generate(workerCount, (_) => worker()));
  }

  /// Evicts a cached URL from RAM & persistent disk (e.g. after uploading a replacement photo).
  Future<void> evictUrl(String rawUrl) async {
    final url = resolveUrl(rawUrl);
    if (url.isEmpty) return;
    final fileName = cacheFileNameForUrl(url);
    final file = _memoryCache.remove(url) ?? _diskFileIndex.remove(fileName);
    _diskFileIndex.remove(fileName);
    _diskMeta.remove(fileName);
    if (file != null) {
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
    await _persistManifestNow();
    notifyListeners();
  }

  /// Returns persistent disk cache statistics (file count, byte size, folder path).
  Future<ImageCacheStats> getCacheStats() async {
    if (!kIsWeb && !_initialized) {
      await init();
    }
    var count = 0;
    var totalBytes = 0;
    final dir = _cacheDir;
    if (!kIsWeb && dir != null && await dir.exists()) {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = _baseName(entity.path);
        if (name == _manifestFileName ||
            name.endsWith('.tmp') ||
            name.endsWith('.bak')) {
          continue;
        }
        try {
          final len = await entity.length();
          if (len > 0) {
            count++;
            totalBytes += len;
          }
        } catch (_) {}
      }
    }
    return ImageCacheStats(
      fileCount: count,
      totalBytes: totalBytes,
      maxBytes: _maxDiskBytes,
      maxFiles: _maxDiskFiles,
      directoryPath: dir?.path ?? '',
    );
  }

  /// Clears ONLY cached product image files on disk + RAM image cache.
  /// Never touches offline transaction queues, session, or master data files.
  Future<int> clearDiskCache() async {
    _manifestFlushTimer?.cancel();
    _manifestFlushTimer = null;
    _manifestDirty = false;
    _memoryCache.clear();
    _diskFileIndex.clear();
    _diskMeta.clear();
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    } catch (_) {}

    var removed = 0;
    final dir = _cacheDir;
    if (!kIsWeb && dir != null && await dir.exists()) {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = _baseName(entity.path);
        try {
          await entity.delete();
          if (name != _manifestFileName &&
              !name.endsWith('.tmp') &&
              !name.endsWith('.bak')) {
            removed++;
          }
        } catch (_) {}
      }
    }
    notifyListeners();
    return removed;
  }

  /// Deterministic safe filename derived from URL using dual FNV-1a 32-bit hashes.
  static String cacheFileNameForUrl(String url) {
    var h1 = 0x811c9dc5;
    var h2 = 0x9e3779b9;
    for (final unit in url.codeUnits) {
      h1 ^= unit;
      h1 = (h1 * 0x01000193) & 0xffffffff;
      h2 ^= (unit + 31);
      h2 = (h2 * 0x85ebca6b) & 0xffffffff;
    }
    final hex1 = h1.toRadixString(16).padLeft(8, '0');
    final hex2 = h2.toRadixString(16).padLeft(8, '0');
    final ext = _extractImageExtension(url);
    return 'img_${hex1}_${hex2}_${url.length}$ext';
  }

  static String _extractImageExtension(String url) {
    final uri = Uri.tryParse(url);
    final path = (uri?.path ?? url).toLowerCase();
    for (final ext in const ['.jpg', '.jpeg', '.png', '.webp', '.gif']) {
      if (path.endsWith(ext)) return ext;
    }
    return '.img';
  }

  /// Validates common raster image signatures (PNG, JPEG, WebP, GIF) so HTML error pages
  /// or empty bodies are never stored as cached images.
  static bool isValidImageBytes(List<int> bytes) {
    if (bytes.length < 12) return false;
    // PNG: 89 50 4E 47 0D 0A 1A 0A
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return true;
    }
    // JPEG: FF D8 FF
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return true;
    }
    // WebP: RIFF....WEBP
    if (bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return true;
    }
    // GIF: GIF87a / GIF89a
    if (bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38) {
      return true;
    }
    return false;
  }

  @visibleForTesting
  Future<void> resetForTest({
    Directory? customDirectory,
    Dio? dio,
    bool offline = false,
    String? apiBaseUrl,
    int maxMemoryEntries = defaultMaxMemoryEntries,
    int maxDiskBytes = defaultMaxDiskBytes,
    int maxDiskFiles = defaultMaxDiskFiles,
  }) async {
    _manifestFlushTimer?.cancel();
    _manifestFlushTimer = null;
    _manifestDirty = false;
    _inFlight.clear();
    _memoryCache.clear();
    _diskFileIndex.clear();
    _diskMeta.clear();
    _isOffline = offline;
    _reconnectEpoch = 0;
    _maxMemoryEntries = maxMemoryEntries;
    _maxDiskBytes = maxDiskBytes;
    _maxDiskFiles = maxDiskFiles;
    _apiBaseUrl = ApiConfig.normalizeBaseUrl(apiBaseUrl ?? ApiConfig.defaultBaseUrl);
    _dio = dio ?? _buildDefaultDio();
    _cacheDir = null;
    _initialized = false;
    _initFuture = null;
    if (customDirectory != null) {
      await init(customDirectory: customDirectory, dio: _dio);
    }
  }
}
