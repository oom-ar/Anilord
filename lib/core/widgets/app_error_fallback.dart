import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Replaces only the part of the tree whose build failed. It is deliberately
/// not a launch screen: it is a small themed card, sized to the space it is
/// given, with an error message and a retry that rebuilds the failed part in
/// place. It works with or without a Material/Localizations ancestor.
class AppErrorFallback extends StatefulWidget {
  const AppErrorFallback({super.key, this.onRetry});

  /// Rebuilds the failed part. Defaults to marking the nearest ancestor
  /// element dirty, so the element that threw gets a fresh build without
  /// touching the rest of the tree.
  final VoidCallback? onRetry;

  @override
  State<AppErrorFallback> createState() => _AppErrorFallbackState();
}

class _AppErrorFallbackState extends State<AppErrorFallback> {
  bool _retrying = false;

  void _retry() {
    if (_retrying) return;
    _retrying = true;
    try {
      if (widget.onRetry != null) {
        widget.onRetry!();
      } else {
        // The fallback is inserted as the child of the element whose build
        // failed. Marking that nearest component element dirty rebuilds only
        // that part; a full reassemble is the last-resort fallback.
        bool marked = false;
        context.visitAncestorElements((Element ancestor) {
          if (ancestor is ComponentElement) {
            ancestor.markNeedsBuild();
            marked = true;
            return false;
          }
          return true;
        });
        if (!marked) WidgetsBinding.instance.reassembleApplication();
      }
    } on Object {
      // Retrying again stays available.
    } finally {
      _retrying = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TextDirection direction =
        Directionality.maybeOf(context) ?? TextDirection.rtl;

    AppLocalizations? l10n;
    try {
      l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    } on Object {
      l10n = null;
    }
    final bool english =
        (Localizations.maybeLocaleOf(context)?.languageCode ?? 'ar') == 'en';
    final String message = l10n?.unexpectedError ??
        (english ? 'Something went wrong' : 'حدث خطأ غير متوقع');
    final String retryLabel = l10n?.retry ??
        (english ? 'Try again' : 'إعادة المحاولة');

    final Widget panel = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: AppRadii.largeShape,
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: AppSizes.touchTarget,
                height: AppSizes.touchTarget,
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  AppIcons.warningCircle,
                  size: AppSizes.iconLarge,
                  color: scheme.onErrorContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextButton.icon(
                onPressed: _retrying ? null : _retry,
                icon: const Icon(AppIcons.arrowClockwise, size: 18),
                label: Text(retryLabel),
              ),
            ],
          ),
        ),
      ),
    );

    return Directionality(
      textDirection: direction,
      child: Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool bounded =
                constraints.hasBoundedWidth && constraints.hasBoundedHeight;
            if (!bounded) return panel;
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: panel,
              ),
            );
          },
        ),
      ),
    );
  }
}
