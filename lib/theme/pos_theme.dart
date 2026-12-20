import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

class PosColors {
  PosColors._();

  static const Color bg = Color(0xFFF4F6F2);
  static const Color chrome = Color(0xFFE7EFE9);
  static const Color chromeHover = Color(0xFFDBE6DE);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF8FAF7);
  static const Color surfaceHover = Color(0xFFEFF5F0);
  static const Color border = Color(0xFFE2E8E2);
  static const Color borderStrong = Color(0xFFCDD7CE);

  static const Color text = Color(0xFF16211B);
  static const Color textSecondary = Color(0xFF526359);
  static const Color textMuted = Color(0xFF78887E);

  static const Color primary = Color(0xFF1A6B49);
  static const Color primaryDark = Color(0xFF134F35);
  static const Color primaryHover = Color(0xFF14553A);
  static const Color primarySoft = Color(0xFFE7F4EE);
  static const Color primarySoftHover = Color(0xFFD8EDE3);
  static const Color primaryBorder = Color(0xFFB8DFCC);

  static const Color emeraldLive = Color(0xFF16A34A);
  static const Color greenDot = Color(0xFF22C55E);

  static const Color amber = Color(0xFFB45309);
  static const Color amberSoft = Color(0xFFFEF3C7);
  static const Color amberBorder = Color(0xFFFDE68A);

  static const Color danger = Color(0xFFC53030);
  static const Color dangerSoft = Color(0xFFFEF2F2);
  static const Color dangerBorder = Color(0xFFFECACA);
  static const Color dangerDark = Color(0xFF7F1D1D);

  static const Color receiptBackdrop = Color(0xFFEEF1EC);
}

class CategoryStyle {
  final Color bg;
  final Color fg;

  const CategoryStyle({required this.bg, required this.fg});
}

class PosTheme {
  PosTheme._();

  static String get monoFontFamily {
    if (kIsWeb) return 'monospace';
    if (Platform.isMacOS) return 'Menlo';
    return 'Consolas';
  }

  static const List<BoxShadow> shadowSm = [
    BoxShadow(
      color: Color(0x0D16211B),
      blurRadius: 3,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> shadowMd = [
    BoxShadow(
      color: Color(0x1416211B),
      blurRadius: 20,
      offset: Offset(0, 8),
    ),
  ];

  static const List<BoxShadow> shadowLg = [
    BoxShadow(
      color: Color(0x2916211B),
      blurRadius: 40,
      offset: Offset(0, 18),
    ),
  ];

  static CategoryStyle categoryStyle(String categoryId) {
    switch (categoryId) {
      case 'sayur':
        return const CategoryStyle(bg: Color(0xFFE6F5EC), fg: Color(0xFF166534));
      case 'buah-umbi':
        return const CategoryStyle(bg: Color(0xFFFEF3E2), fg: Color(0xFFB45309));
      case 'lauk':
        return const CategoryStyle(bg: Color(0xFFFCECEC), fg: Color(0xFFB91C1C));
      case 'sembako':
        return const CategoryStyle(bg: Color(0xFFEBF0FF), fg: Color(0xFF1D4ED8));
      case 'minuman':
        return const CategoryStyle(bg: Color(0xFFE6F6FB), fg: Color(0xFF0369A1));
      default:
        return const CategoryStyle(bg: Color(0xFFEBF0FF), fg: Color(0xFF1D4ED8));
    }
  }

  static TextStyle monoStyle({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w600,
    Color color = PosColors.text,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: monoFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle numStyle({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w700,
    Color color = PosColors.text,
  }) {
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static ThemeData build() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: PosColors.bg,
      colorScheme: const ColorScheme.light(
        primary: PosColors.primary,
        onPrimary: Colors.white,
        secondary: PosColors.primarySoft,
        onSecondary: PosColors.primary,
        surface: PosColors.surface,
        onSurface: PosColors.text,
        error: PosColors.danger,
        onError: Colors.white,
        outline: PosColors.border,
      ),
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: PosColors.text,
        displayColor: PosColors.text,
      ),
      dividerColor: PosColors.border,
      splashFactory: InkRipple.splashFactory,
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.all(6),
        radius: const Radius.circular(999),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered)) {
            return PosColors.textMuted.withValues(alpha: 0.65);
          }
          return PosColors.borderStrong.withValues(alpha: 0.8);
        }),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: PosColors.text,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
        waitDuration: const Duration(milliseconds: 450),
      ),
    );
  }
}
