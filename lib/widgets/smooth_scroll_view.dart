import 'package:material_ui/material_ui.dart';

/// Desktop-optimized [ScrollController] that smoothly interpolates discrete
/// Windows mouse-wheel notches at 60fps+ instead of Flutter's default abrupt
/// [jumpTo], while keeping macOS trackpad small-delta gestures and scrollbar
/// dragging 100% native and instant.
class SmoothDesktopScrollController extends ScrollController {
  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return _SmoothDesktopScrollPosition(
      physics: physics,
      context: context,
      initialPixels: initialScrollOffset,
      keepScrollOffset: keepScrollOffset,
      oldPosition: oldPosition,
      debugLabel: debugLabel,
    );
  }
}

class _SmoothDesktopScrollPosition extends ScrollPositionWithSingleContext {
  _SmoothDesktopScrollPosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  double? _wheelTarget;

  @override
  void pointerScroll(double delta) {
    if (delta == 0.0) return;

    // Small fine-grained deltas (e.g. macOS trackpad / high-res precision wheel)
    // already arrive at 60-120Hz, so let Flutter apply them directly.
    if (delta.abs() < 24.0) {
      _wheelTarget = null;
      super.pointerScroll(delta);
      return;
    }

    final base = _wheelTarget ?? pixels;
    final target = (base + delta * 1.1).clamp(minScrollExtent, maxScrollExtent);
    if ((target - pixels).abs() < 0.5) {
      _wheelTarget = null;
      return;
    }

    _wheelTarget = target;
    animateTo(
      target,
      duration: const Duration(milliseconds: 130),
      curve: Curves.easeOutCubic,
    ).whenComplete(() {
      if (_wheelTarget != null && (pixels - _wheelTarget!).abs() < 1.0) {
        _wheelTarget = null;
      }
    });
  }

  @override
  void jumpTo(double value) {
    _wheelTarget = null;
    super.jumpTo(value);
  }
}

class SmoothWheelScroll extends StatefulWidget {
  final ScrollController? controller;
  final Widget Function(BuildContext context, ScrollController controller)
      builder;

  const SmoothWheelScroll({
    super.key,
    this.controller,
    required this.builder,
  });

  @override
  State<SmoothWheelScroll> createState() => _SmoothWheelScrollState();
}

class _SmoothWheelScrollState extends State<SmoothWheelScroll> {
  SmoothDesktopScrollController? _internalController;

  ScrollController get _effectiveController =>
      widget.controller ??
      (_internalController ??= SmoothDesktopScrollController());

  @override
  void dispose() {
    _internalController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _effectiveController;
    return RepaintBoundary(
      child: Scrollbar(
        controller: ctrl,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: widget.builder(context, ctrl),
        ),
      ),
    );
  }
}
