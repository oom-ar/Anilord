import 'dart:math';

/// A random local device id. It matches the document-id shape the Firestore
/// rules accept and is regenerated after a sign-out.
const String _alphabet =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-';

String newDeviceId([Random? random]) {
  final Random source = random ?? Random.secure();
  return List<String>.generate(
    24,
    (_) => _alphabet[source.nextInt(_alphabet.length)],
  ).join();
}
