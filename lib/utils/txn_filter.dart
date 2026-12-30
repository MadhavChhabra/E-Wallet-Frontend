import 'package:flutter_ewallet/models/txn.dart';
import 'package:flutter_ewallet/utils/dates.dart';

/// Which direction of money the activity list shows.
enum TxnFilter {
  all('All'),
  moneyIn('Money in'),
  moneyOut('Money out'),
  betweenAccounts('Own accounts');

  const TxnFilter(this.label);

  final String label;

  bool allows(Txn txn) => switch (this) {
        TxnFilter.all => true,
        TxnFilter.moneyIn => txn.isIn,
        TxnFilter.moneyOut => txn.isOut,
        TxnFilter.betweenAccounts => txn.isOwnTransfer,
      };
}

/// The entries of one calendar day, under the heading shown for it.
class TxnDay {
  const TxnDay(this.label, this.txns);

  final String label;
  final List<Txn> txns;
}

/// Whether [query] is found in the words of [txn] or starts its amount.
bool matchesQuery(Txn txn, String query) {
  final text = query.trim().toLowerCase();
  if (text.isEmpty) return true;

  final words = [
    txn.person,
    txn.title,
    txn.summary,
    txn.note,
    txn.reference,
  ];
  if (words.any((word) => word?.toLowerCase().contains(text) ?? false)) {
    return true;
  }

  // Amounts match from the start, so "25" finds ₹250 but not ₹1,250.
  final number = text.replaceAll(RegExp(r'[₹,\s]'), '');
  return RegExp(r'^\d+(\.\d{0,2})?$').hasMatch(number) &&
      txn.amount.toStringAsFixed(2).startsWith(number);
}

List<Txn> filterTxns(
  List<Txn> txns, {
  TxnFilter filter = TxnFilter.all,
  String query = '',
}) =>
    [
      for (final txn in txns)
        if (filter.allows(txn) && matchesQuery(txn, query)) txn,
    ];

/// Splits a newest-first list into days, keeping its order.
List<TxnDay> groupByDay(List<Txn> txns, {DateTime? now}) {
  final days = <TxnDay>[];
  DateTime? current;
  for (final txn in txns) {
    final date = DateTime(txn.at.year, txn.at.month, txn.at.day);
    if (date != current) {
      current = date;
      days.add(TxnDay(formatDay(txn.at, now: now), []));
    }
    days.last.txns.add(txn);
  }
  return days;
}
