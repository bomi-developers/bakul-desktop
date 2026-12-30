import 'dart:async';
import 'dart:io' show File;
import 'dart:ui' show ImageFilter;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import '../services/product_image_cache_service.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';

class ProductAvatar extends StatefulWidget {
  final String name;
  final String category;
  final String imageUrl;
  final double size;
  final double borderRadius;
  final double fontSize;

  const ProductAvatar({
    super.key,
    required this.name,
    required this.category,
    this.imageUrl = '',
    this.size = 50,
    this.borderRadius = 12,
    this.fontSize = 14.5,
  });

  static bool isNetworkUrl(String src) =>
      ProductImageCacheService.isRemoteImageSource(src);

  @override
  State<ProductAvatar> createState() => _ProductAvatarState();
}

class _ProductAvatarState extends State<ProductAvatar> {
  final ProductImageCacheService _cache = ProductImageCacheService.instance;

  File? _cachedFile;
  bool _isLoading = false;
  bool _decodeFailed = false;
  String _resolvedUrl = '';
  int _lastReconnectEpoch = 0;

  @override
  void initState() {
    super.initState();
    _lastReconnectEpoch = _cache.reconnectEpoch;
    _cache.addListener(_onCacheUpdated);
    _syncSource(triggerFetch: true);
  }

  @override
  void didUpdateWidget(covariant ProductAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _decodeFailed = false;
      _syncSource(triggerFetch: true);
    }
  }

  @override
  void dispose() {
    _cache.removeListener(_onCacheUpdated);
    super.dispose();
  }

  void _onCacheUpdated() {
    if (!mounted) return;
    final src = widget.imageUrl.trim();
    if (src.isEmpty || !ProductAvatar.isNetworkUrl(src)) return;

    final nextResolved = _cache.resolveUrl(src);
    final urlChanged = nextResolved != _resolvedUrl;
    final reconnected = _cache.reconnectEpoch != _lastReconnectEpoch;
    _lastReconnectEpoch = _cache.reconnectEpoch;

    if (urlChanged) {
      _decodeFailed = false;
      _syncSource(triggerFetch: true);
      return;
    }

    // Pick up file if background prefetch just populated disk cache
    if (_cachedFile == null || _decodeFailed) {
      final hit = _cache.getCachedFileSync(_resolvedUrl);
      if (hit != null) {
        setState(() {
          _cachedFile = hit;
          _isLoading = false;
          _decodeFailed = false;
        });
        return;
      }
      if (reconnected && !_cache.isOffline && !_isLoading) {
        _decodeFailed = false;
        _fetchRemoteImage(_resolvedUrl);
      }
    }
  }

  void _syncSource({required bool triggerFetch}) {
    final src = widget.imageUrl.trim();
    if (src.isEmpty || !ProductAvatar.isNetworkUrl(src)) {
      _resolvedUrl = '';
      _cachedFile = null;
      _isLoading = false;
      return;
    }

    final resolved = _cache.resolveUrl(src);
    _resolvedUrl = resolved;

    if (kIsWeb) {
      _cachedFile = null;
      _isLoading = false;
      return;
    }

    final cached = _cache.getCachedFileSync(resolved);
    if (cached != null) {
      _cachedFile = cached;
      _isLoading = false;
      return;
    }

    _cachedFile = null;
    if (triggerFetch && !_cache.isOffline) {
      _fetchRemoteImage(resolved);
    } else {
      _isLoading = false;
    }
  }

  void _fetchRemoteImage(String targetUrl) {
    if (kIsWeb || targetUrl.isEmpty) return;
    if (mounted) {
      setState(() => _isLoading = true);
    } else {
      _isLoading = true;
    }
    unawaited(
      _cache.getOrFetchImage(targetUrl).then((file) {
        if (!mounted || targetUrl != _resolvedUrl) return;
        setState(() {
          _cachedFile = file;
          _isLoading = false;
          if (file != null) _decodeFailed = false;
        });
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = PosTheme.categoryStyle(widget.category);
    final initials = getInitials(widget.name);
    final src = widget.imageUrl.trim();
    final hasImage = src.isNotEmpty;
    final decodeSize = (widget.size * 2).round().clamp(64, 256);

    Widget buildMonogram() => _Monogram(
          initials: initials,
          color: style.fg,
          fontSize: widget.fontSize,
        );

    Widget buildBlurSkeleton() => _BlurBackdropSkeletonImage(
          key: const ValueKey('product_avatar_blur_skeleton'),
          bgColor: style.bg,
          accentColor: style.fg,
          size: widget.size,
          animatePulse: _isLoading,
        );

    Widget buildContent() {
      if (!hasImage) return buildMonogram();

      if (ProductAvatar.isNetworkUrl(src)) {
        if (kIsWeb) {
          return Image.network(
            _resolvedUrl,
            width: widget.size,
            height: widget.size,
            cacheWidth: decodeSize,
            fit: BoxFit.cover,
            loadingBuilder: (_, child, progress) =>
                progress == null ? child : buildBlurSkeleton(),
            errorBuilder: (_, _, _) => buildBlurSkeleton(),
          );
        }

        final file = _cachedFile;
        final Widget visual = (file != null && !_decodeFailed)
            ? Image.file(
                file,
                key: ValueKey('cached_img_${file.path}'),
                width: widget.size,
                height: widget.size,
                cacheWidth: decodeSize,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) {
                  // Corrupted cached file: evict and show blur skeleton
                  if (!_decodeFailed) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      unawaited(_cache.evictUrl(_resolvedUrl));
                      setState(() {
                        _cachedFile = null;
                        _decodeFailed = true;
                      });
                    });
                  }
                  return buildBlurSkeleton();
                },
              )
            : buildBlurSkeleton();

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: visual,
        );
      }

      // Local filesystem path (e.g. newly picked file in ProductFormModal)
      if (!kIsWeb) {
        return Image.file(
          File(src),
          width: widget.size,
          height: widget.size,
          cacheWidth: decodeSize,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => buildBlurSkeleton(),
        );
      }

      return buildMonogram();
    }

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: hasImage ? PosColors.surfaceSubtle : style.bg,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(
          color: hasImage
              ? PosColors.border
              : PosColors.text.withValues(alpha: 0.06),
        ),
      ),
      alignment: Alignment.center,
      child: hasImage
          ? ClipRRect(
              borderRadius: BorderRadius.circular(widget.borderRadius - 1),
              child: SizedBox(
                width: widget.size,
                height: widget.size,
                child: buildContent(),
              ),
            )
          : buildMonogram(),
    );
  }
}

/// Frosted blur-backdrop skeleton placeholder shown while a product image is
/// still being downloaded or when offline and not yet present in local disk cache.
class _BlurBackdropSkeletonImage extends StatefulWidget {
  final Color bgColor;
  final Color accentColor;
  final double size;
  final bool animatePulse;

  const _BlurBackdropSkeletonImage({
    super.key,
    required this.bgColor,
    required this.accentColor,
    required this.size,
    required this.animatePulse,
  });

  @override
  State<_BlurBackdropSkeletonImage> createState() =>
      _BlurBackdropSkeletonImageState();
}

class _BlurBackdropSkeletonImageState extends State<_BlurBackdropSkeletonImage>
    with SingleTickerProviderStateMixin {
  AnimationController? _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _BlurBackdropSkeletonImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animatePulse != widget.animatePulse) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    if (widget.animatePulse) {
      _pulseCtrl ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1100),
      )..repeat(reverse: true);
    } else {
      _pulseCtrl?.stop();
      _pulseCtrl?.dispose();
      _pulseCtrl = null;
    }
  }

  @override
  void dispose() {
    _pulseCtrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final iconSize = (s * 0.36).clamp(13.0, 24.0);

    // Abstract soft photo-like backdrop shapes blurred with Gaussian blur
    final blurredBackdrop = ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 6.5, sigmaY: 6.5),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  widget.bgColor,
                  widget.accentColor.withValues(alpha: 0.24),
                  PosColors.surfaceSubtle,
                ],
              ),
            ),
          ),
          Positioned(
            top: -s * 0.14,
            left: -s * 0.12,
            child: Container(
              width: s * 0.68,
              height: s * 0.68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.accentColor.withValues(alpha: 0.32),
              ),
            ),
          ),
          Positioned(
            bottom: -s * 0.18,
            right: -s * 0.12,
            child: Container(
              width: s * 0.72,
              height: s * 0.56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(s * 0.28),
                color: PosColors.primary.withValues(alpha: 0.22),
              ),
            ),
          ),
        ],
      ),
    );

    Widget buildFrostedLayer(double pulseT) {
      final frostAlpha = 0.34 + (pulseT * 0.18);
      final glyphAlpha = 0.52 + (pulseT * 0.22);
      return Stack(
        fit: StackFit.expand,
        children: [
          blurredBackdrop,
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: frostAlpha),
                  Colors.white.withValues(alpha: frostAlpha * 0.65),
                ],
              ),
            ),
          ),
          Center(
            child: Container(
              padding: EdgeInsets.all((s * 0.1).clamp(3.0, 7.0)),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.6),
                  width: 0.8,
                ),
              ),
              child: Icon(
                Icons.image_outlined,
                size: iconSize,
                color: widget.accentColor.withValues(alpha: glyphAlpha),
              ),
            ),
          ),
        ],
      );
    }

    final ctrl = _pulseCtrl;
    if (ctrl == null) {
      return buildFrostedLayer(0.0);
    }
    return AnimatedBuilder(
      animation: ctrl,
      builder: (_, _) => buildFrostedLayer(ctrl.value),
    );
  }
}

class _Monogram extends StatelessWidget {
  final String initials;
  final Color color;
  final double fontSize;

  const _Monogram({
    required this.initials,
    required this.color,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      initials,
      style: TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.5,
      ),
    );
  }
}
