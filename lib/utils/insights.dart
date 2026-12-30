import 'dart:math';

import 'package:flutter_ewallet/models/txn.dart';

/// Money in and out during one calendar month.
class MonthTotal {
  const MonthTotal(this.month, {this.moneyIn = 0, this.moneyOut = 0});

  final DateTime month;
  final double moneyIn;
  final double moneyOut;
}

/// Totals for the last [months] months, oldest first, ending with this one.
/// Moves between the user's own accounts, and what an account opened with, are
/// neither income nor spending.
List<MonthTotal> monthlyTotals(
  List<Txn> transactions, {
  required DateTime now,
  int months = 6,
}) {
  return [
    for (var back = months - 1; back >= 0; back--)
      () {
        final month = DateTime(now.year, now.month - back);
        var moneyIn = 0.0;
        var moneyOut = 0.0;
        for (final txn in transactions) {
          if (txn.at.year != month.year || txn.at.month != month.month) {
            continue;
          }
          if (txn.isIn && txn.kind != TxnKind.opening) moneyIn += txn.amount;
          if (txn.isOut) moneyOut += txn.amount;
        }
        return MonthTotal(month, moneyIn: moneyIn, moneyOut: moneyOut);
      }(),
  ];
}

class PersonTotal {
  const PersonTotal({
    required this.name,
    required this.iban,
    required this.total,
    required this.count,
  });

  final String name;
  final String iban;
  final double total;
  final int count;
}

/// Who the user has paid the most since [since], largest first.
List<PersonTotal> topPeople(
  List<Txn> transactions, {
  required DateTime since,
  int limit = 5,
}) {
  final byIban = <String, PersonTotal>{};
  for (final txn in transactions) {
    final iban = txn.personIban;
    if (txn.kind != TxnKind.sent || iban == null || txn.at.isBefore(since)) {
      continue;
    }
    final so = byIban[iban];
    byIban[iban] = PersonTotal(
      name: so?.name ?? txn.person ?? 'E-Wallet user',
      iban: iban,
      total: (so?.total ?? 0) + txn.amount,
      count: (so?.count ?? 0) + 1,
    );
  }
  final people = byIban.values.toList()
    ..sort((a, b) => b.total.compareTo(a.total));
  return people.take(limit).toList();
}

/// The top of a chart axis: the next 1, 2, 4, 5 or 10 times a power of ten, so
/// that half of it is also a round number.
double niceCeiling(double value) {
  if (value <= 0) return 100;
  final power = pow(10, (log(value) / ln10).floor()).toDouble();
  for (final step in const [1, 2, 4, 5, 10]) {
    if (value <= step * power) return step * power;
  }
  return 10 * power;
}

/// "₹500", "₹2.5K", "₹1.2L", "₹3Cr".
String compactMoney(double amount) {
  String scaled(double by, String unit) {
    final value = amount / by;
    final text = value.toStringAsFixed(value % 1 == 0 ? 0 : 1);
    return '₹$text$unit';
  }

  if (amount >= 10000000) return scaled(10000000, 'Cr');
  if (amount >= 100000) return scaled(100000, 'L');
  if (amount >= 1000) return scaled(1000, 'K');
  return scaled(1, '');
}
