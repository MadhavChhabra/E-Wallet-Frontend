import 'dart:math';

/// Generates an account number the server's `IbanValidator` accepts (ISO 13616
/// mod-97). Same shape as the server's own generator: `DE`, two check digits,
/// sixteen digits.
String generateIban() {
  final random = Random.secure();
  final body = List.generate(16, (_) => random.nextInt(10)).join();
  final check = 98 - _mod97('${body}DE00');
  return 'DE${check.toString().padLeft(2, '0')}$body';
}

/// Whether [iban] has the right shape and check digits.
bool isValidIban(String iban) {
  if (!RegExp(r'^[A-Z]{2}\d{2}[A-Z0-9]{11,30}$').hasMatch(iban)) return false;
  return _mod97(iban.substring(4) + iban.substring(0, 4)) == 1;
}

int _mod97(String rearranged) {
  var total = 0;
  for (var i = 0; i < rearranged.length; i++) {
    // '0'-'9' are 0-9 and 'A'-'Z' are 10-35.
    final value = int.parse(rearranged[i], radix: 36);
    total = ((value > 9 ? total * 100 : total * 10) + value) % 97;
  }
  return total;
}

/// "DE89 3704 0044 0532 0130 00"
String groupIban(String iban) => iban
    .replaceAllMapped(RegExp('.{4}'), (match) => '${match[0]} ')
    .trimRight();

/// What a payment QR carries.
class PaymentCode {
  const PaymentCode({required this.iban, this.name});

  final String iban;

  /// Whatever the code's maker wrote; nobody has verified it.
  final String? name;

  /// The text to put in a QR code.
  static String encode({required String iban, required String name}) =>
      Uri(
        scheme: 'ewallet',
        host: 'pay',
        queryParameters: {'iban': iban, 'name': name},
      ).toString();

  /// Reads our own codes, plus a bare or labelled account number, or JSON, as
  /// produced by earlier versions.
  static PaymentCode? parse(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri != null && uri.scheme == 'ewallet') {
      final iban = _clean(uri.queryParameters['iban'] ?? '');
      if (!isValidIban(iban)) return null;
      final name = uri.queryParameters['name']?.trim() ?? '';
      return PaymentCode(
        iban: iban,
        name: name.isEmpty
            ? null
            : name.substring(0, min(name.length, 40)),
      );
    }
    for (final match in RegExp(r'[A-Z]{2}\d{2}[A-Z0-9]{11,30}')
        .allMatches(_clean(raw))) {
      if (isValidIban(match[0]!)) return PaymentCode(iban: match[0]!);
    }
    return null;
  }

  static String _clean(String text) =>
      text.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
}
