import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/features/admin/domain/admin_models.dart';
import 'package:material_ui/material_ui.dart';

/// One label for every audit action, shared by the audit log and user pages.
String adminActionLabel(AppLocalizations l10n, AdminActionType? action) =>
    switch (action) {
      AdminActionType.hideUser => l10n.adminAuditHide,
      AdminActionType.unhideUser => l10n.adminAuditUnhide,
      AdminActionType.clearAvatar => l10n.adminAuditClearAvatar,
      AdminActionType.clearBio => l10n.adminAuditClearBio,
      AdminActionType.clearCover => l10n.adminAuditClearCover,
      AdminActionType.banUser => l10n.adminAuditBan,
      AdminActionType.unbanUser => l10n.adminAuditUnban,
      AdminActionType.reportStatus => l10n.adminAuditReportStatus,
      AdminActionType.reportReply => l10n.adminAuditReportReply,
      AdminActionType.createPost => l10n.adminAuditCreatePost,
      AdminActionType.updatePost => l10n.adminAuditUpdatePost,
      AdminActionType.deletePost => l10n.adminAuditDeletePost,
      AdminActionType.pinPost => l10n.adminAuditPinPost,
      AdminActionType.unpinPost => l10n.adminAuditUnpinPost,
      AdminActionType.deleteComment => l10n.adminAuditDeleteComment,
      AdminActionType.blockComments => l10n.adminAuditBlockComments,
      AdminActionType.unblockComments => l10n.adminAuditUnblockComments,
      AdminActionType.setMinVersion => l10n.adminAuditSetMinVersion,
      AdminActionType.grantBadge => l10n.adminAuditGrantBadge,
      AdminActionType.revokeBadge => l10n.adminAuditRevokeBadge,
      null => '',
    };

/// Asks before a sensitive admin action runs.
Future<bool> confirmAdminAction(
  BuildContext context, {
  String? title,
  String? message,
}) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final bool? result = await AppSheets.dialog<bool>(
    context,
    title: title ?? l10n.adminConfirmActionTitle,
    message: message ?? l10n.adminConfirmActionBody,
    primaryLabel: l10n.adminConfirmAction,
    primaryValue: true,
    secondaryLabel: l10n.cancel,
    secondaryValue: false,
    destructive: true,
  );
  return result == true;
}
