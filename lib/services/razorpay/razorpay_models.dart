import 'package:flutter_ewallet/models/saved_card.dart';

/// Result returned by the Razorpay Checkout on success.
class RazorpayResult {
  final String orderId;
  final String paymentId;
  final String signature;

  RazorpayResult({
    required this.orderId,
    required this.paymentId,
    required this.signature,
  });
}

/// Parameters needed to open the Checkout.
class RazorpayOptions {
  final String keyId;
  final String orderId;
  final int amountInPaise;
  final String currency;

  /// Who is paying, so Checkout doesn't ask for what the app already knows.
  final String? payerName;
  final String? payerEmail;

  /// Opens Checkout on this card, with only the CVV left to type.
  final SavedCard? card;

  RazorpayOptions({
    required this.keyId,
    required this.orderId,
    required this.amountInPaise,
    required this.currency,
    this.payerName,
    this.payerEmail,
    this.card,
  });

  /// Checkout's own options, the same on the web and on phones.
  Map<String, Object> toMap() {
    final card = this.card;
    final name = card?.holder ?? payerName;
    final number = card?.testCard?.number;
    return {
      'key': keyId,
      'order_id': orderId,
      'amount': amountInPaise,
      'currency': currency,
      'name': 'E-Wallet',
      'description': 'Add money to wallet',
      'image': _logoUrl,
      'theme': {'color': _themeColor},
      // Cards are saved in the app, so Checkout doesn't offer to as well.
      'remember_customer': false,
      'prefill': {
        if (name != null) 'name': name,
        if (payerEmail != null) 'email': payerEmail!,
        // Checkout insists on a phone number and the app has none. In test mode
        // the sample one from Razorpay's docs saves the user typing theirs.
        if (keyId.startsWith('rzp_test_')) 'contact': '+919000090000',
        if (card != null) 'method': 'card',
        if (card != null && number != null) ...{
          'card[number]': number,
          'card[expiry]': card.expiry,
        },
      },
    };
  }

  /// Matches the app's buttons.
  static const String _themeColor = '#5142E6';
  static const String _logoUrl =
      'https://madhavchhabra.github.io/E-Wallet-Frontend/icons/Icon-192.png';
}

typedef RazorpaySuccess = void Function(RazorpayResult result);
typedef RazorpayError = void Function(RazorpayFailure failure);

/// Why Checkout closed without a payment.
class RazorpayFailure {
  const RazorpayFailure(this.message, {this.cancelled = false});

  /// From the reason Razorpay gives for its last failed attempt, if any.
  factory RazorpayFailure.because(String? reason) => switch (reason) {
        null || 'payment_cancelled' => cancelledByUser,
        'international_transaction_not_allowed' => const RazorpayFailure(
            'Razorpay is in test mode and only takes its test cards. '
            'No money was added.'),
        _ => const RazorpayFailure(
            'The payment didn\'t go through. No money was added.'),
      };

  static const RazorpayFailure cancelledByUser =
      RazorpayFailure('Payment cancelled', cancelled: true);

  final String message;
  final bool cancelled;
}
