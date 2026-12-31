import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/features/public_profile/domain/public_profile_models.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

/// The cover stays too large even after every compression step.
class CoverTooLargeException implements Exception {
  const CoverTooLargeException();
}

Uint8List? bytesFromDataUrl(String? dataUrl) {
  if (dataUrl == null || dataUrl.isEmpty) return null;
  final int comma = dataUrl.indexOf(',');
  if (comma < 0) return null;
  try {
    return base64Decode(dataUrl.substring(comma + 1));
  } on Object {
    return null;
  }
}

/// Compresses the account avatar into a public thumbnail of at most 30 KB.
/// Returns an empty string when the source cannot be compressed small enough.
Future<String> compressAvatarThumbnail(String avatarUrl) async {
  final Uint8List? source = bytesFromDataUrl(avatarUrl);
  if (source == null || source.isEmpty) return '';
  const List<int> qualities = <int>[80, 68, 56, 44, 34, 26];
  Uint8List? smallest;
  for (final int quality in qualities) {
    final Uint8List? attempt = await FlutterImageCompress.compressWithList(
      source,
      minWidth: 160,
      minHeight: 160,
      quality: quality,
      format: CompressFormat.jpeg,
      keepExif: false,
    );
    if (attempt == null || attempt.isEmpty) continue;
    if (smallest == null || attempt.length < smallest.length) smallest = attempt;
    if (attempt.length <= kPublicAvatarMaxBytes) {
      return 'data:image/jpeg;base64,${base64Encode(attempt)}';
    }
  }
  if (smallest == null || smallest.length > kPublicAvatarMaxBytes) return '';
  return 'data:image/jpeg;base64,${base64Encode(smallest)}';
}

/// Picks a cover, crops it to 16:9 and compresses it to at most 200 KB,
/// returned as a data URL.
Future<String?> pickAndCompressCover(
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
    aspectRatio: const CropAspectRatio(ratioX: 16, ratioY: 9),
    compressFormat: ImageCompressFormat.jpg,
    compressQuality: 92,
    uiSettings: <PlatformUiSettings>[
      AndroidUiSettings(
        toolbarTitle: l10n.cropImageTitle,
        toolbarColor: theme.colorScheme.surface,
        toolbarWidgetColor: theme.colorScheme.onSurface,
        initAspectRatio: CropAspectRatioPreset.ratio16x9,
        lockAspectRatio: true,
        cropStyle: CropStyle.rectangle,
        aspectRatioPresets: const <CropAspectRatioPreset>[
          CropAspectRatioPreset.ratio16x9,
        ],
      ),
      IOSUiSettings(
        title: l10n.cropImageTitle,
        aspectRatioLockEnabled: true,
        aspectRatioPresets: const <CropAspectRatioPreset>[
          CropAspectRatioPreset.ratio16x9,
        ],
      ),
    ],
  );
  if (cropped == null) return null;

  const List<int> widths = <int>[1440, 1080, 800, 600];
  const List<int> qualities = <int>[82, 70, 58, 46, 34, 24];
  List<int>? smallest;
  for (final int width in widths) {
    for (final int quality in qualities) {
      final List<int>? attempt = await FlutterImageCompress.compressWithFile(
        cropped.path,
        minWidth: width,
        minHeight: (width * 9 / 16).round(),
        quality: quality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
      if (attempt == null || attempt.isEmpty) continue;
      if (smallest == null || attempt.length < smallest.length) {
        smallest = attempt;
      }
      if (attempt.length <= kPublicCoverMaxBytes) {
        return 'data:image/jpeg;base64,${base64Encode(attempt)}';
      }
    }
  }
  if (smallest != null && smallest.length <= kPublicCoverMaxBytes) {
    return 'data:image/jpeg;base64,${base64Encode(smallest)}';
  }
  try {
    final List<int> original = await File(cropped.path).readAsBytes();
    if (original.length <= kPublicCoverMaxBytes) {
      return 'data:image/jpeg;base64,${base64Encode(original)}';
    }
  } on Object {
    // Fall through to the error below.
  }
  throw const CoverTooLargeException();
}
