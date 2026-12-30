import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The required, unchecked-by-default terms and privacy agreement.
class ConsentAgreement extends StatelessWidget {
  const ConsentAgreement({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextStyle? body = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final TextStyle? link = theme.textTheme.bodySmall?.copyWith(
      color: scheme.primary,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
      decorationColor: scheme.primary,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Checkbox.adaptive(
          value: value,
          onChanged: enabled
              ? (bool? next) => onChanged(next ?? false)
              : null,
        ),
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(l10n.consentAgreePrefix, style: body),
              _Link(
                label: l10n.consentTermsLink,
                style: link,
                onTap: enabled ? () => context.push(AppRoutes.terms) : null,
              ),
              Text(l10n.consentAnd, style: body),
              _Link(
                label: l10n.consentPrivacyLink,
                style: link,
                onTap: enabled ? () => context.push(AppRoutes.privacy) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.style, this.onTap});

  final String label;
  final TextStyle? style;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.smallShape,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 4,
          vertical: 6,
        ),
        child: Text(label, style: style),
      ),
    );
  }
}
