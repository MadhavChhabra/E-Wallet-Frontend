import 'package:flutter_ewallet/models/bank.dart';

/// The wallet or a linked bank. The server doesn't separate them, so the first
/// account is the wallet and the rest are banks.
class Account {
  const Account({
    required this.id,
    required this.iban,
    required this.name,
    required this.balance,
    this.isWallet = false,
  });

  final int id;
  final String iban;
  final String name;
  final double balance;
  final bool isWallet;

  Bank? get bank => isWallet ? null : Bank.byName(name);

  /// "Wallet", "HDFC Bank", or whatever the account was called.
  String get title => isWallet ? 'Wallet' : (bank?.name ?? name);

  String get last4 => iban.length > 4 ? iban.substring(iban.length - 4) : iban;

  String get maskedNumber => '•••• $last4';

  Account asWallet() => Account(
        id: id,
        iban: iban,
        name: name,
        balance: balance,
        isWallet: true,
      );

  static Account? fromJson(Map<String, dynamic> json) {
    final id = int.tryParse('${json['id']}');
    final iban = json['iban']?.toString() ?? '';
    if (id == null || iban.isEmpty) return null;
    return Account(
      id: id,
      iban: iban,
      name: json['name']?.toString() ?? 'Account',
      balance: double.tryParse('${json['balance']}') ?? 0,
    );
  }
}
