import 'package:material_ui/material_ui.dart';

/// A glyph whose meaning follows the reading direction, such as a back arrow or
/// a forward chevron.
///
/// Phosphor glyphs do not mirror by themselves, so in a right-to-left layout
/// this widget flips the glyph horizontally. Arabic users then see «back»
/// pointing toward the start of the reading direction and a «next» chevron
/// pointing the same way the text flows. Neutral glyphs (close, play, settings)
/// must use a plain [Icon] instead.
class AppDirectionalIcon extends StatelessWidget {
  const AppDirectionalIcon(this.icon, {super.key, this.size, this.color});

  final IconData icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final Widget glyph = Icon(icon, size: size, color: color);
    if (Directionality.of(context) != TextDirection.rtl) return glyph;
    return Transform.flip(flipX: true, child: glyph);
  }
}
