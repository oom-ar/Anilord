import 'package:anilord/core/theme/app_surfaces.dart';
import 'package:material_ui/material_ui.dart';

/// One hairline divider for lists, settings rows and sheets. It is thin,
/// low-contrast and indented by the same amount everywhere; colour and
/// thickness come from the shared surface tokens.
class AppDivider extends StatelessWidget {
  const AppDivider({this.indent = 0, this.endIndent = 0, super.key});

  final double indent;
  final double endIndent;

  @override
  Widget build(BuildContext context) {
    final AppSurfaces surfaces = AppSurfaces.of(context);
    return Padding(
      padding: EdgeInsetsDirectional.only(start: indent, end: endIndent),
      child: Divider(
        height: surfaces.dividerThickness,
        thickness: surfaces.dividerThickness,
        color: surfaces.divider,
      ),
    );
  }
}
