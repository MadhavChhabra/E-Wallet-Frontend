import 'razorpay_checkout.dart';

/// Fallback used on platforms without a Checkout implementation.
class _StubCheckout implements RazorpayCheckout {
  @override
  void open(
    RazorpayOptions options, {
    required RazorpaySuccess onSuccess,
    required RazorpayError onError,
  }) {
    onError(const RazorpayFailure(
        'Card and UPI payments aren\'t available on this device.'));
  }

  @override
  void dispose() {}
}

RazorpayCheckout createRazorpayCheckout() => _StubCheckout();
