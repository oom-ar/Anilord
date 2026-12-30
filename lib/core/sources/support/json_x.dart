/// Defensive JSON accessors. Upstream documents are loosely typed, so every
/// read is tolerant and falls back instead of throwing.
extension JsonMapX on Map<String, dynamic>? {
  Map<String, dynamic>? obj(String key) {
    final value = this?[key];
    return value is Map<String, dynamic> ? value : null;
  }

  String? str(String key) => cleanSourceText(
    switch (this?[key]) {
      final String value => value,
      final num value => value.toString(),
      _ => null,
    },
  );

  double? dbl(String key) {
    final value = this?[key];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.replaceAll(',', '.'));
    return null;
  }

  int? integer(String key) {
    final value = this?[key];
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  bool? boolean(String key) {
    final value = this?[key];
    if (value is bool) return value;
    if (value is String) return value.toLowerCase() == 'true';
    return null;
  }

  List<dynamic> list(String key) {
    final value = this?[key];
    return value is List ? value : const <dynamic>[];
  }
}

extension JsonListX on List<dynamic> {
  List<String> asStringList() => <String>[
    for (final Object? item in this)
      if (cleanSourceText(item?.toString()) case final String value) value,
  ];
}

/// Values a source publishes in place of a missing field. They must never
/// reach the interface as if they were real text.
const Set<String> _kSourceJunk = <String>{
  'undefined',
  'null',
  'nan',
  'n/a',
  'na',
  'none',
  '-',
  '0',
};

/// Cleans one text field from a source: trims it, and turns an empty value or
/// a missing-value placeholder (`undefined`, `null`, `0` …) into null so the
/// screen hides the field instead of printing it.
String? cleanSourceText(String? value) {
  if (value == null) return null;
  final String trimmed = value.trim();
  if (trimmed.isEmpty) return null;
  if (_kSourceJunk.contains(trimmed.toLowerCase())) return null;
  return trimmed;
}

final RegExp _tags = RegExp(r'<[^>]*>');
final RegExp _entities = RegExp(r'&(nbsp|amp|quot|#39|lt|gt);');

/// Removes markup from upstream story fields.
String? cleanHtml(String? value) {
  if (value == null) return null;
  final text = value
      .replaceAll(_tags, ' ')
      .replaceAllMapped(_entities, (match) {
        return switch (match.group(1)) {
          'nbsp' => ' ',
          'amp' => '&',
          'quot' => '"',
          '#39' => "'",
          'lt' => '<',
          'gt' => '>',
          _ => ' ',
        };
      })
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return cleanSourceText(text);
}
