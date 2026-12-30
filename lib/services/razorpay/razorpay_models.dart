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
  final String name;
  final String description;

  /// Payment option to open on, such as `card`; null shows them all.
  final String? method;

  RazorpayOptions({
    required this.keyId,
    required this.orderId,
    required this.amountInPaise,
    required this.currency,
    this.name = 'E-Wallet',
    this.description = 'Add money to wallet',
    this.method,
  });
}

typedef RazorpaySuccess = void Function(RazorpayResult result);
typedef RazorpayError = void Function(RazorpayFailure failure);

/// Why Checkout closed without a payment.
class RazorpayFailure {
  const RazorpayFailure(this.message, {this.cancelled = false});

  final String message;
  final bool cancelled;
}

/// Checkout's accent colour, matching the app's buttons.
const String razorpayThemeColor = '#5142E6';
