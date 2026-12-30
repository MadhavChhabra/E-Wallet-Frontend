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

/// Remembers the key of the last payment tried on a page. Going back after a
/// failure and approving the same payment again reuses its key, so an answer
/// that got lost can't turn into paying twice. Changing anything starts afresh.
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
