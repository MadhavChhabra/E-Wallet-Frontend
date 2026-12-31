import 'package:flutter_ewallet/utils/card_input.dart';
import 'package:flutter_ewallet/utils/test_cards.dart';

/// A card saved for adding money. The server keeps only the masked number, so
/// the full number never comes back to the app.
class SavedCard {
  const SavedCard({
    required this.id,
    required this.holder,
    required this.last4,
    required this.brand,
    required this.expiry,
  });

  final int id;
  final String holder;
  final String last4;
  final String brand;
  final String expiry;

  String get maskedNumber => '••••  ••••  ••••  $last4';

  /// "Visa card ending 1007".
  String get label => '${nameOf(brand)} ending $last4';

  static String nameOf(String brand) =>
      brand == 'Mastercard' ? brand : '$brand card';

  /// The test card this is, whose number Razorpay can be given.
  TestCard? get testCard => testCards
      .where((card) => card.last4 == last4 && card.brand == brand)
      .firstOrNull;

  /// Why this card can't pay, or null if it can.
  String? get problem {
    if (testCard == null) return 'Doesn\'t work in test mode';
    if (expiryError(expiry, DateTime.now()) != null) return 'Expired';
    return null;
  }

  static SavedCard? fromJson(Map<String, dynamic> json) {
    final id = int.tryParse('${json['id']}');
    if (id == null) return null;
    final masked = json['maskedNumber']?.toString() ?? '';
    final last4 = json['last4']?.toString() ??
        (masked.length >= 4 ? masked.substring(masked.length - 4) : '••••');
    return SavedCard(
      id: id,
      holder: json['cardHolderName']?.toString() ?? '',
      last4: last4,
      brand: brandLabel(json['brand']?.toString()),
      expiry: json['expiryDate']?.toString() ?? '',
    );
  }

  static String brandLabel(String? raw) {
    final key = (raw ?? '').toLowerCase().replaceAll(RegExp('[^a-z]'), '');
    return switch (key) {
      'visa' => 'Visa',
      'mastercard' || 'master' => 'Mastercard',
      // The server files every number starting with 6 under Discover.
      'rupay' || 'discover' => 'RuPay',
      'amex' || 'americanexpress' => 'Amex',
      'maestro' => 'Maestro',
      _ => 'Bank',
    };
  }

  /// Network of a number still being typed.
  static String brandFromNumber(String number) {
    final n = digitsOnly(number);
    if (n.startsWith('4')) return 'Visa';
    if (RegExp(r'^(5[1-5]|2[2-7])').hasMatch(n)) return 'Mastercard';
    if (RegExp(r'^3[47]').hasMatch(n)) return 'Amex';
    if (RegExp(r'^(60|65|81|82|508)').hasMatch(n)) return 'RuPay';
    return 'Bank';
  }
}
