import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Replaces a part of the tree whose build failed. It is deliberately not a
/// launch screen: it is a small, light or dark, theme-fitting panel with an
/// error message and a retry that rebuilds the failed part in place. It
/// works with or without a Material/Localizations ancestor.
class AppErrorFallback extends StatefulWidget {
  const AppErrorFallback({super.key, this.onRetry});

  /// Rebuilds the failed part. Defaults to a full element-tree reassemble,
  /// which rebuilds the element that failed and replaces this panel.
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
        // Rebuilds every dirty element, including the one whose build threw;
        // it gets a fresh chance to replace this panel with its real content.
        WidgetsBinding.instance.reassembleApplication();
      }
    } on Object {
      // Retrying again stays available.
    } finally {
      if (mounted) {
        setState(() => _retrying = false);
      } else {
        _retrying = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool dark = theme.brightness == Brightness.dark;
    final Color background = dark
        ? AppColors.charcoalScaffold
        : AppColors.lightScaffold;
    final Color foreground = dark
        ? AppColors.neutralOnDark
        : AppColors.neutralOnLight;
    final Color accent = dark ? AppColors.errorOnDark : AppColors.errorOnLight;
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

    return Directionality(
      textDirection: direction,
      child: Material(
        color: background,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool bounded =
                constraints.hasBoundedWidth && constraints.hasBoundedHeight;
            final Widget panel = ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(AppIcons.warningCircle, size: 32, color: accent),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: foreground,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton.icon(
                      onPressed: _retrying ? null : _retry,
                      icon: const Icon(AppIcons.arrowClockwise, size: 18),
                      label: Text(retryLabel),
                    ),
                  ],
                ),
              ),
            );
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
