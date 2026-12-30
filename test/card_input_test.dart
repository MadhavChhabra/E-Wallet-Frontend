import 'package:flutter/services.dart';
import 'package:flutter_ewallet/utils/card_input.dart';
import 'package:flutter_test/flutter_test.dart';

TextEditingValue _value(String text, [int? caret]) => TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: caret ?? text.length),
    );

void main() {
  group('card number grouping', () {
    final formatter = CardNumberFormatter();
    TextEditingValue format(TextEditingValue value) =>
        formatter.formatEditUpdate(TextEditingValue.empty, value);

    test('groups in fours with no trailing space', () {
      expect(groupCardNumber('4111'), '4111');
      expect(groupCardNumber('41111'), '4111 1');
      expect(groupCardNumber('4111111111111111'), '4111 1111 1111 1111');
      expect(groupCardNumber('378282246310005'), '3782 8224 6310 005');
    });

    test('moves the caret past the space it adds', () {
      final result = format(_value('41111'));
      expect(result.text, '4111 1');
      expect(result.selection.end, 6);
    });

    test('keeps the caret in place when deleting in the middle', () {
      // "1234 56|78 9012" after backspacing the 6.
      final result = format(_value('1234 578 9012', 6));
      expect(result.text, '1234 5789 012');
      expect(result.selection.end, 6);
    });

    test('keeps the caret before a space that was deleted', () {
      final result = format(_value('12345678', 4));
      expect(result.text, '1234 5678');
      expect(result.selection.end, 4);
    });

    test('refuses a twentieth digit', () {
      final old = _value(groupCardNumber('1' * 19));
      final result = formatter.formatEditUpdate(old, _value('1' * 20));
      expect(result, old);
    });
  });

  group('Luhn check', () {
    test('accepts real test numbers', () {
      expect(isValidCardNumber('4111 1111 1111 1111'), isTrue);
      expect(isValidCardNumber('5555 5555 5555 4444'), isTrue);
      expect(isValidCardNumber('3782 822463 10005'), isTrue);
    });

    test('rejects a wrong digit or a wrong length', () {
      expect(isValidCardNumber('4111 1111 1111 1112'), isFalse);
      expect(isValidCardNumber('4242 4242'), isFalse);
      expect(isValidCardNumber('0' * 20), isFalse);
      expect(isValidCardNumber(''), isFalse);
    });
  });

  group('expiry', () {
    final now = DateTime(2026, 8, 15);

    test('is usable through its own month', () {
      expect(expiryError('08/26', now), isNull);
      expect(expiryError('01/27', now), isNull);
    });

    test('rejects a past month or year', () {
      expect(expiryError('07/26', now), 'That card has expired');
      expect(expiryError('12/25', now), 'That card has expired');
    });

    test('rejects a bad month or an unfinished date', () {
      expect(expiryError('00/30', now), 'Check the month');
      expect(expiryError('13/30', now), 'Check the month');
      expect(expiryError('12/3', now), 'Enter it as MM/YY');
      expect(expiryError('', now), 'Enter it as MM/YY');
    });

    test('formatter inserts the slash and lets it be deleted', () {
      final formatter = ExpiryFormatter();
      String format(String text) =>
          formatter.formatEditUpdate(TextEditingValue.empty, _value(text)).text;
      expect(format('12'), '12');
      expect(format('123'), '12/3');
      expect(format('12/'), '12');
      expect(format('1/'), '01');
      expect(format('12/2030'), '12/30');
    });
  });
}
