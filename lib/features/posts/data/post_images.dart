import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/features/posts/domain/post_models.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

/// The post image stays too large even after every compression step.
class PostImageTooLargeException implements Exception {
  const PostImageTooLargeException();
}

Uint8List? postBytesFromDataUrl(String? dataUrl) {
  if (dataUrl == null || dataUrl.isEmpty) return null;
  final int comma = dataUrl.indexOf(',');
  if (comma < 0) return null;
  try {
    return base64Decode(dataUrl.substring(comma + 1));
  } on Object {
    return null;
  }
}

/// Picks a post picture, lets the admin crop it and compresses it to at most
/// 500 KB, returned as a data URL stored in the post's separate media doc.
Future<String?> pickAndCompressPostImage(
  BuildContext context, {
  required AppLocalizations l10n,
}) async {
  final ThemeData theme = Theme.of(context);
  final XFile? picked = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1920,
    maxHeight: 1920,
    imageQuality: 92,
  );
  if (picked == null) return null;

  final CroppedFile? cropped = await ImageCropper().cropImage(
    sourcePath: picked.path,
    aspectRatio: const CropAspectRatio(ratioX: 4, ratioY: 3),
    compressFormat: ImageCompressFormat.jpg,
    compressQuality: 92,
    uiSettings: <PlatformUiSettings>[
      AndroidUiSettings(
        toolbarTitle: l10n.cropImageTitle,
        toolbarColor: theme.colorScheme.surface,
        toolbarWidgetColor: theme.colorScheme.onSurface,
        initAspectRatio: CropAspectRatioPreset.ratio4x3,
        cropStyle: CropStyle.rectangle,
        aspectRatioPresets: const <CropAspectRatioPreset>[
          CropAspectRatioPreset.ratio4x3,
          CropAspectRatioPreset.square,
          CropAspectRatioPreset.original,
        ],
      ),
      IOSUiSettings(
        title: l10n.cropImageTitle,
        aspectRatioPresets: const <CropAspectRatioPreset>[
          CropAspectRatioPreset.ratio4x3,
          CropAspectRatioPreset.square,
          CropAspectRatioPreset.original,
        ],
      ),
    ],
  );
  if (cropped == null) return null;

  const List<int> widths = <int>[1440, 1200, 960, 760, 600, 480];
  const List<int> qualities = <int>[82, 70, 58, 46, 34, 24];
  List<int>? smallest;
  for (final int width in widths) {
    for (final int quality in qualities) {
      final List<int>? attempt = await FlutterImageCompress.compressWithFile(
        cropped.path,
        minWidth: width,
        quality: quality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
      if (attempt == null || attempt.isEmpty) continue;
      if (smallest == null || attempt.length < smallest.length) {
        smallest = attempt;
      }
      if (attempt.length <= kPostImageMaxBytes) {
        return 'data:image/jpeg;base64,${base64Encode(attempt)}';
      }
    }
  }
  if (smallest != null && smallest.length <= kPostImageMaxBytes) {
    return 'data:image/jpeg;base64,${base64Encode(smallest)}';
  }
  try {
    final List<int> original = await File(cropped.path).readAsBytes();
    if (original.length <= kPostImageMaxBytes) {
      return 'data:image/jpeg;base64,${base64Encode(original)}';
    }
  } on Object {
    // Fall through to the error below.
  }
  throw const PostImageTooLargeException();
}
