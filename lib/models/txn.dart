import 'package:flutter_ewallet/models/bank.dart';
import 'package:intl/intl.dart';

enum TxnKind {
  opening,
  added,
  withdrawn,
  sent,
  received,

  /// Between the user's own accounts: no money gained or spent.
  walletToBank,
  bankToWallet,
  betweenBanks,
}

/// One entry in the user's activity, described from their point of view.
class Txn {
  const Txn({
    required this.id,
    required this.kind,
    required this.amount,
    required this.at,
    required this.fromLabel,
    required this.toLabel,
    this.fromIban,
    this.toIban,
    this.person,
    this.personIban,
    this.personClosed = false,
    this.usesWallet = true,
    this.note,
    this.reference,
  });

  final int id;
  final TxnKind kind;
  final double amount;

  /// Local time.
  final DateTime at;

  /// Where the money came from and went, in words: "Wallet", "HDFC Bank", or
  /// the other person's name.
  final String fromLabel;
  final String toLabel;
  final String? fromIban;
  final String? toIban;

  /// The other person, for money sent or received.
  final String? person;
  final String? personIban;

  /// Whether they have deleted their account, so can't be paid again.
  final bool personClosed;

  /// Whether the wallet, rather than only a bank account, was involved.
  final bool usesWallet;

  /// What the sender wrote, if anything.
  final String? note;
  final String? reference;

  bool get isIn =>
      kind == TxnKind.opening ||
      kind == TxnKind.added ||
      kind == TxnKind.received;

  bool get isOut => kind == TxnKind.sent || kind == TxnKind.withdrawn;

  bool get isOwnTransfer => !isIn && !isOut;

  String get title => switch (kind) {
        TxnKind.opening => 'Opening balance',
        TxnKind.added => 'Money added',
        TxnKind.withdrawn => 'Withdrawal',
        TxnKind.sent || TxnKind.received => person ?? 'E-Wallet user',
        TxnKind.walletToBank ||
        TxnKind.bankToWallet ||
        TxnKind.betweenBanks =>
          '$fromLabel to $toLabel',
      };

  /// Shown for other demo accounts, which the server all calls "Demo User".
  static const String practiceFriend = 'Practice friend';

  /// What happened, in a few words.
  String get summary => switch (kind) {
        TxnKind.opening => toLabel,
        TxnKind.added => 'To $toLabel',
        TxnKind.withdrawn => 'From $fromLabel',
        TxnKind.sent => 'Sent from $fromLabel',
        TxnKind.received => 'Received in $toLabel',
        _ => 'Own accounts',
      };

  /// Maps a server transaction. [walletIban] is the user's wallet; any other
  /// account belonging to [userId] is one of their bank accounts.
  static Txn? fromJson(
    Map<String, dynamic> json, {
    required int userId,
    required String? walletIban,
  }) {
    final id = int.tryParse('${json['id']}');
    final amount = double.tryParse('${json['amount']}');
    if (id == null || amount == null) return null;

    final from = _Party.of(json['fromBankAccount'], userId, walletIban);
    final to = _Party.of(json['toBankAccount'], userId, walletIban);
    final description = json['description']?.toString().trim() ?? '';
    final lower = description.toLowerCase();
    final type = '${(json['type'] as Map?)?['name'] ?? ''}'.toLowerCase();

    // Deposits and withdrawals carry the same account on both sides and no
    // direction, so the type name or description has to tell them apart.
    final TxnKind kind;
    if (from.iban != null && from.iban == to.iban) {
      if (type.contains('withdraw') || lower.contains('withdraw')) {
        kind = TxnKind.withdrawn;
      } else if (lower == 'initial balance') {
        kind = TxnKind.opening;
      } else {
        kind = TxnKind.added;
      }
    } else if (from.mine && to.mine) {
      kind = from.isWallet
          ? TxnKind.walletToBank
          : to.isWallet
              ? TxnKind.bankToWallet
              : TxnKind.betweenBanks;
    } else {
      kind = from.mine ? TxnKind.sent : TxnKind.received;
    }

    final other = switch (kind) {
      TxnKind.sent => to,
      TxnKind.received => from,
      _ => null,
    };

    return Txn(
      id: id,
      kind: kind,
      amount: amount,
      at: parseServerTime(json['createdAt']?.toString()),
      fromLabel: from.label,
      toLabel: to.label,
      fromIban: from.iban,
      toIban: to.iban,
      person: other?.label,
      personIban: other?.iban,
      personClosed: other?.closed ?? false,
      usesWallet:
          (from.mine && from.isWallet) || (to.mine && to.isWallet),
      note: _isSystemNote(lower) ? null : description,
      reference: json['referenceNumber']?.toString(),
    );
  }

  static const Set<String> _systemNotes = {
    '',
    'initial balance',
    'wallet top-up via razorpay',
    'demo deposit',
    'demo withdrawal',
    'demo transfer',
    'transfer',
    'add money',
    'move to bank',
  };

  static bool _isSystemNote(String lower) => _systemNotes.contains(lower);

  /// The server writes UTC without saying so.
  static DateTime parseServerTime(String? raw) {
    if (raw == null || raw.isEmpty) return DateTime.now();
    try {
      return DateFormat('dd-MM-yyyy HH:mm:ss').parseUtc(raw).toLocal();
    } on FormatException {
      return DateTime.tryParse(raw)?.toLocal() ?? DateTime.now();
    }
  }
}

class _Party {
  const _Party(
    this.iban,
    this.label, {
    this.mine = false,
    this.isWallet = false,
    this.closed = false,
  });

  final String? iban;
  final String label;
  final bool mine;
  final bool isWallet;
  final bool closed;

  static _Party of(dynamic raw, int userId, String? walletIban) {
    if (raw is! Map) return const _Party(null, 'E-Wallet user');
    final iban = raw['iban']?.toString();
    final owner = raw['user'];
    final mine = owner is Map && '${owner['id']}' == '$userId';
    if (mine) {
      final isWallet = iban != null && iban == walletIban;
      final name = raw['name']?.toString() ?? 'Bank account';
      return _Party(
        iban,
        isWallet ? 'Wallet' : (Bank.byName(name)?.name ?? name),
        mine: true,
        isWallet: isWallet,
      );
    }
    return _Party(
      iban,
      _personName(owner),
      closed: owner is Map && owner['closed'] == true,
    );
  }

  static String _personName(dynamic owner) {
    if (owner is! Map) return 'E-Wallet user';
    if ('${owner['username']}'.startsWith('demo_')) return Txn.practiceFriend;
    final full = [owner['firstName'], owner['lastName']]
        .whereType<String>()
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .join(' ');
    if (full.isNotEmpty) return full;
    return owner['username']?.toString() ?? 'E-Wallet user';
  }
}

/// Someone the user has paid before.
class Payee {
  const Payee({required this.name, required this.iban});

  final String name;
  final String iban;

  String get last4 =>
      iban.length > 4 ? iban.substring(iban.length - 4) : iban;
}
