import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The catalogue ids the app still ships. Records saved with any other id
/// stay in the user's data, but are shown as no longer available.
const Set<String> kAvailableSourceIds = <String>{
  'catalogue',
  'cartoony',
  'classics',
};

bool isAvailableSourceId(String? sourceId) =>
    sourceId != null && kAvailableSourceIds.contains(sourceId);

/// The catalogue ids content from the library or history may come from.
final visibleSourceIdsProvider = Provider<Set<String>>(
  (ref) => kAvailableSourceIds,
);
