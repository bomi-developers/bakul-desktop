import 'package:material_ui/material_ui.dart';
import '../theme/pos_theme.dart';
import '../utils/formatters.dart';

class ProductAvatar extends StatelessWidget {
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

  @override
  Widget build(BuildContext context) {
    final style = PosTheme.categoryStyle(category);
    final initials = getInitials(name);
    final hasImage = imageUrl.trim().isNotEmpty;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: hasImage ? PosColors.surfaceSubtle : style.bg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: hasImage
              ? PosColors.border
              : PosColors.text.withValues(alpha: 0.06),
        ),
      ),
      alignment: Alignment.center,
      child: hasImage
          ? ClipRRect(
              borderRadius: BorderRadius.circular(borderRadius - 1),
              child: Image.network(
                imageUrl.trim(),
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _Monogram(
                  initials: initials,
                  color: style.fg,
                  fontSize: fontSize,
                ),
              ),
            )
          : _Monogram(
              initials: initials,
              color: style.fg,
              fontSize: fontSize,
            ),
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
