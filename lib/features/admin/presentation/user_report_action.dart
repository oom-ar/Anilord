import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/features/admin/domain/admin_models.dart';
import 'package:anilord/features/admin/presentation/report_problem_sheet.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the shared user-report form for [username]. Used by the public page,
/// the leaderboard long-press and the admin user page so the report always
/// starts from the same sheet and sends through the same repository call.
Future<void> showUserReportSheet(
  BuildContext context, {
  required String username,
}) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final String clean = username.trim();
  return AppSheets.show<void>(
    context,
    title: clean.isEmpty
        ? l10n.reportProblemAction
        : l10n.reportUserTitle('@$clean'),
    body: ReportProblemSheet(
      allowAdminChoice: true,
      initialType: UserReportType.unethicalUser,
      initialReportedUsername: clean,
    ),
  );
}
