import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Puts an anime's own name on the clipboard, for sharing it by hand.
Future<void> copyAnimeTitle(BuildContext context, String title) async {
  final String value = title.trim();
  if (value.isEmpty) return;
  await Clipboard.setData(ClipboardData(text: value));
  if (!context.mounted) return;
  AppToast.success(context, const ToastMessage(ToastKey.titleCopied));
}
