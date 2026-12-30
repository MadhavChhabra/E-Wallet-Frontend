/// A card saved for adding money. The server keeps only the masked number, so
/// the full number and CVV never come back to the app.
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

  String get title => '$brand card';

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
      'rupay' => 'RuPay',
      'amex' || 'americanexpress' => 'Amex',
      'discover' => 'Discover',
      'maestro' => 'Maestro',
      _ => 'Bank',
    };
  }

  /// Network of a number still being typed.
  static String brandFromNumber(String number) {
    final n = number.replaceAll(RegExp(r'\D'), '');
    if (n.startsWith('4')) return 'Visa';
    if (RegExp(r'^(5[1-5]|2[2-7])').hasMatch(n)) return 'Mastercard';
    if (RegExp(r'^3[47]').hasMatch(n)) return 'Amex';
    if (RegExp(r'^(60|65|81|82|508)').hasMatch(n)) return 'RuPay';
    return 'Bank';
  }
}
