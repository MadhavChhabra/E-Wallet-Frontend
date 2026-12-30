import 'package:flutter/services.dart';

/// Longest card number any network issues.
const int maxCardDigits = 19;

String digitsOnly(String text) => text.replaceAll(RegExp(r'\D'), '');

/// "4111111111111111" as "4111 1111 1111 1111".
String groupCardNumber(String digits) => digits.replaceAllMapped(
      RegExp(r'\d{4}(?=\d)'),
      (match) => '${match[0]} ',
    );

/// The checksum every card number carries, which catches most typing slips.
bool passesLuhn(String digits) {
  var sum = 0;
  for (var i = 0; i < digits.length; i++) {
    var value = int.parse(digits[digits.length - 1 - i]);
    if (i.isOdd) value = value * 2 > 9 ? value * 2 - 9 : value * 2;
    sum += value;
  }
  return digits.isNotEmpty && sum % 10 == 0;
}

bool isValidCardNumber(String text) {
  final digits = digitsOnly(text);
  return digits.length >= 13 &&
      digits.length <= maxCardDigits &&
      passesLuhn(digits);
}

/// What is wrong with an MM/YY expiry, or null if the card is usable at [now].
/// A card works until the end of the month printed on it.
String? expiryError(String text, DateTime now) {
  final match = RegExp(r'^(\d{2})/(\d{2})$').firstMatch(text);
  if (match == null) return 'Enter it as MM/YY';
  final month = int.parse(match[1]!);
  if (month < 1 || month > 12) return 'Check the month';
  final year = 2000 + int.parse(match[2]!);
  if (year < now.year || (year == now.year && month < now.month)) {
    return 'That card has expired';
  }
  return null;
}

/// How many digits sit before the caret in [value].
int _digitsBeforeCaret(TextEditingValue value) {
  final end = value.selection.end;
  if (end < 0) return digitsOnly(value.text).length;
  return digitsOnly(value.text.substring(0, end)).length;
}

TextEditingValue _withCaret(String text, int offset) => TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );

/// Groups a card number in fours as it is typed. The caret stays beside the
/// same digit, so editing the middle of a number behaves.
class CardNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = digitsOnly(newValue.text);
    if (digits.length > maxCardDigits) return oldValue;
    final before = _digitsBeforeCaret(newValue);
    final offset = before == 0 ? 0 : before + (before - 1) ~/ 4;
    return _withCaret(groupCardNumber(digits), offset);
  }
}

/// Inserts the slash of an MM/YY expiry.
class ExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = digitsOnly(newValue.text);
    var before = _digitsBeforeCaret(newValue);
    if (RegExp(r'^\d/$').hasMatch(newValue.text)) {
      // "1/" means January.
      digits = '0$digits';
      before++;
    } else if (digits.length == 6 && digits.substring(2, 4) == '20') {
      // Autofill and paste often give a four-digit year.
      digits = digits.substring(0, 2) + digits.substring(4);
      before = digits.length;
    }
    if (digits.length > 4) return oldValue;
    // No slash until a third digit, so backspace never gets stuck on it.
    final text = digits.length > 2
        ? '${digits.substring(0, 2)}/${digits.substring(2)}'
        : digits;
    return _withCaret(text, before > 2 ? before + 1 : before);
  }
}
