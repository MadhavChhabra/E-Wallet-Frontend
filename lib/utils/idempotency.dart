import 'dart:math';

/// A key that marks one payment. Send the same key again when retrying, and
/// the server returns the first result instead of moving the money twice.
String newIdempotencyKey() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

/// Keeps the key of the last payment so trying again can't pay twice. Changing
/// anything makes a new key.
class PaymentKey {
  String? _details;
  String _key = '';

  String keyFor(String details) {
    if (details != _details) {
      _details = details;
      _key = newIdempotencyKey();
    }
    return _key;
  }
}
