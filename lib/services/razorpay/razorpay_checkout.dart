import 'razorpay_models.dart';
import 'razorpay_checkout_stub.dart'
    if (dart.library.io) 'razorpay_checkout_mobile.dart'
    if (dart.library.js) 'razorpay_checkout_web.dart';

export 'razorpay_models.dart';

/// Razorpay on Android uses the SDK, on web it uses checkout.js.
abstract class RazorpayCheckout {
  void open(
    RazorpayOptions options, {
    required RazorpaySuccess onSuccess,
    required RazorpayError onError,
  });

  void dispose();

  /// Returns the platform-appropriate implementation.
  factory RazorpayCheckout() => createRazorpayCheckout();
}
