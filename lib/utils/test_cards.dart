import 'package:flutter_ewallet/utils/card_input.dart';

/// A card Razorpay publishes for trying payments out. Its number is public,
/// so unlike a real one it can be kept in the app and filled in for the user.
class TestCard {
  const TestCard(this.brand, this.number);

  final String brand;
  final String number;

  String get last4 => number.substring(number.length - 4);
}

/// Razorpay runs in test mode here and turns every other card down. Taken from
/// the Indian cards on razorpay.com/docs/payments/payments/test-card-details.
const List<TestCard> testCards = [
  TestCard('Visa', '4100280000001007'),
  TestCard('Mastercard', '5555510000081006'),
  TestCard('RuPay', '6527658900001005'),
];

bool isTestCardNumber(String text) {
  final digits = digitsOnly(text);
  return testCards.any((card) => card.number == digits);
}
