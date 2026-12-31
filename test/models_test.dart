import 'package:flutter_ewallet/models/txn.dart';
import 'package:flutter_ewallet/utils/dates.dart';
import 'package:flutter_ewallet/utils/iban.dart';
import 'package:flutter_ewallet/utils/insights.dart';
import 'package:flutter_ewallet/utils/money.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_api.dart';

void main() {
  List<Txn> sample() => [
        for (final raw in FakeApi().transactions)
          Txn.fromJson(raw, userId: 1, walletIban: walletIban)!,
      ];

  group('transactions', () {
    test('are described from the user\'s side', () {
      expect({
        for (final txn in sample()) txn.id: txn.kind
      }, {
        9: TxnKind.sent,
        8: TxnKind.walletToBank,
        7: TxnKind.bankToWallet,
        6: TxnKind.received,
        5: TxnKind.sent,
        4: TxnKind.withdrawn,
        3: TxnKind.added,
        2: TxnKind.opening,
        1: TxnKind.opening,
      });
    });

    test('a withdrawal is money out, not money added', () {
      final txn = sample().firstWhere((txn) => txn.id == 4);
      expect(txn.isOut, isTrue);
      expect(txn.isIn, isFalse);
    });

    test('hide the server\'s own descriptions but keep people\'s notes', () {
      final byId = {for (final txn in sample()) txn.id: txn};
      expect(byId[3]!.note, isNull);
      expect(byId[5]!.note, isNull);
      expect(byId[6]!.note, 'Lunch');
    });

    test('server times are UTC', () {
      expect(
        Txn.parseServerTime('15-06-2024 08:53:00').toUtc(),
        DateTime.utc(2024, 6, 15, 8, 53),
      );
    });
  });

  group('amounts', () {
    AmountInput type(String keys) => keys
        .split('')
        .fold(const AmountInput(), (input, key) => input.press(key));

    test('take two decimals and seven digits at most', () {
      expect(type('12.345').text, '12.34');
      expect(type('123456789').text, '1234567');
      expect(type('.5').value, 0.5);
      expect(type('007').text, '7');
      expect(type('1..2').text, '1.2');
      expect(type('12').press('back').text, '1');
      expect(const AmountInput().press('back').text, '');
    });

    test('are grouped the Indian way', () {
      expect(type('1234567').display, '12,34,567');
      expect(type('1500.').display, '1,500.');
      expect(formatMoney(1234567.5), '₹12,34,567.50');
      expect(formatMoney(500), '₹500');
    });

    test('quick sums add up and stay under the limit', () {
      expect(const AmountInput().plus(500).plus(1000).text, '1500');
      expect(type('9999999').plus(500).text, '9999999');
      expect(type('0.5').plus(500).text, '500.50');
    });
  });

  group('account numbers', () {
    test('generated ones are valid', () {
      for (var i = 0; i < 200; i++) {
        expect(isValidIban(generateIban()), isTrue);
      }
    });

    test('a mistyped digit is caught', () {
      final iban = generateIban();
      final last = int.parse(iban[iban.length - 1]);
      final wrong = '${iban.substring(0, iban.length - 1)}${(last + 1) % 10}';
      expect(isValidIban(wrong), isFalse);
    });

    test('are read from codes, pasted text and older formats', () {
      final iban = generateIban();
      final code = PaymentCode.parse(
          PaymentCode.encode(iban: iban, name: 'Priya & Co'))!;
      expect(code.iban, iban);
      expect(code.name, 'Priya & Co');
      expect(PaymentCode.parse(groupIban(iban))?.iban, iban);
      expect(PaymentCode.parse('IBAN:$iban')?.iban, iban);
      expect(PaymentCode.parse('{"iban":"$iban"}')?.iban, iban);
      expect(PaymentCode.parse('https://example.com'), isNull);
      expect(PaymentCode.parse(''), isNull);
    });
  });

  group('insights', () {
    test('leave out moves between the user\'s own accounts', () {
      final now = DateTime.now();
      final month = monthlyTotals(sample(), now: now).last;
      expect(month.moneyOut, closeTo(9999999.99 + 300, 0.001));
      expect(month.moneyIn, 42.5);
    });

    test('cover six months across a year end', () {
      final months = monthlyTotals(const [], now: DateTime(2025, 2, 28));
      expect(months.map((m) => m.month.month), [9, 10, 11, 12, 1, 2]);
      expect(months.first.month.year, 2024);
    });

    test('add up what each person was paid', () {
      final people = topPeople(sample(), since: DateTime(2024));
      expect(people.single.count, 2);
      expect(people.single.total, closeTo(10000299.99, 0.001));
    });

    test('axes end on round numbers', () {
      expect(niceCeiling(300), 400);
      expect(niceCeiling(2950), 4000);
      expect(niceCeiling(0), 100);
      expect(compactMoney(2500), '₹2.5K');
      expect(compactMoney(200000), '₹2L');
    });
  });

  test('days are named relative to today', () {
    final now = DateTime(2025, 1, 1, 0, 30);
    expect(formatDay(DateTime(2025, 1, 1, 0, 5), now: now), 'Today');
    expect(formatDay(DateTime(2024, 12, 31, 23, 50), now: now), 'Yesterday');
    expect(formatDay(DateTime(2024, 12, 30), now: now), '30 December 2024');
  });
}
