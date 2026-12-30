import 'package:flutter_ewallet/models/txn.dart';
import 'package:flutter_ewallet/utils/txn_filter.dart';
import 'package:flutter_test/flutter_test.dart';

Txn _txn(
  int id,
  TxnKind kind, {
  double amount = 100,
  DateTime? at,
  String? person,
  String? note,
  String? reference,
}) =>
    Txn(
      id: id,
      kind: kind,
      amount: amount,
      at: at ?? DateTime(2025, 3, 12, 14),
      fromLabel: 'Wallet',
      toLabel: 'HDFC Bank',
      person: person,
      note: note,
      reference: reference,
    );

void main() {
  final sent = _txn(1, TxnKind.sent,
      amount: 1250, person: 'Priya Shah', note: 'Dinner', reference: 'TXN9Q');
  final added = _txn(2, TxnKind.added, amount: 99.5);
  final moved = _txn(3, TxnKind.walletToBank, amount: 250);
  final all = [sent, added, moved];

  List<int> ids({TxnFilter filter = TxnFilter.all, String query = ''}) => [
        for (final txn in filterTxns(all, filter: filter, query: query)) txn.id,
      ];

  test('filters by direction', () {
    expect(ids(), [1, 2, 3]);
    expect(ids(filter: TxnFilter.moneyIn), [2]);
    expect(ids(filter: TxnFilter.moneyOut), [1]);
    expect(ids(filter: TxnFilter.betweenAccounts), [3]);
  });

  test('searches names, notes, references and summaries without case', () {
    expect(ids(query: ' priya '), [1]);
    expect(ids(query: 'DINNER'), [1]);
    expect(ids(query: 'txn9'), [1]);
    expect(ids(query: 'money added'), [2]);
    expect(ids(query: 'hdfc'), [2, 3]);
    expect(ids(query: 'nobody'), isEmpty);
  });

  test('searches amounts with or without the rupee sign and commas', () {
    for (final query in ['1250', '1,250', '₹1,250', '₹ 1250.00']) {
      expect(ids(query: query), [1], reason: query);
    }
    expect(ids(query: '99.5'), [2]);
    expect(ids(query: '25'), [3]);
    expect(ids(query: '₹'), isEmpty);
  });

  test('combines filter and search', () {
    expect(ids(filter: TxnFilter.moneyIn, query: 'priya'), isEmpty);
  });

  test('groups a newest-first list by calendar day', () {
    final days = groupByDay(
      [
        _txn(1, TxnKind.added, at: DateTime(2025, 3, 12, 23, 50)),
        _txn(2, TxnKind.added, at: DateTime(2025, 3, 12, 0, 5)),
        _txn(3, TxnKind.added, at: DateTime(2025, 3, 11, 23, 55)),
        _txn(4, TxnKind.added, at: DateTime(2024, 3, 12)),
      ],
      now: DateTime(2025, 3, 12, 23, 59),
    );

    expect(
      [for (final day in days) day.label],
      ['Today', 'Yesterday', '12 March 2024'],
    );
    expect(
      [
        for (final day in days) [for (final txn in day.txns) txn.id],
      ],
      [
        [1, 2],
        [3],
        [4],
      ],
    );
  });

  test('groups nothing into no days', () {
    expect(groupByDay(const []), isEmpty);
  });
}
