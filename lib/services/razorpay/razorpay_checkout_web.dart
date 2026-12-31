// Only used on web, see razorpay_checkout.dart
// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:js' as js;

import 'razorpay_checkout.dart';

/// Razorpay checkout.js. The callback arguments are optional because it does not
/// always send the same number of them.
class _WebCheckout implements RazorpayCheckout {
  @override
  void open(
    RazorpayOptions options, {
    required RazorpaySuccess onSuccess,
    required RazorpayError onError,
  }) {
    final rzpConstructor = js.context['Razorpay'];
    if (rzpConstructor == null) {
      onError(const RazorpayFailure(
          'The payment window couldn\'t load. Check your connection and try again.'));
      return;
    }

    // Checkout lets the user try again after a failure, and reports closing it
    // the same way whether or not one happened.
    String? lastFailure;

    final rzp = js.JsObject(rzpConstructor as js.JsFunction, [
      js.JsObject.jsify({
        ...options.toMap(),
        'handler': js.allowInterop(([dynamic response, dynamic _]) {
          final r = response as js.JsObject;
          onSuccess(RazorpayResult(
            orderId: '${r['razorpay_order_id'] ?? ''}',
            paymentId: '${r['razorpay_payment_id'] ?? ''}',
            signature: '${r['razorpay_signature'] ?? ''}',
          ));
        }),
        'modal': {
          'ondismiss': js.allowInterop(([dynamic _, dynamic __]) =>
              onError(RazorpayFailure.because(lastFailure))),
        },
      }),
    ]);
    rzp.callMethod('on', [
      'payment.failed',
      js.allowInterop(([dynamic response, dynamic _]) {
        final error = response is js.JsObject ? response['error'] : null;
        lastFailure =
            '${(error is js.JsObject ? error['reason'] : null) ?? 'unknown'}';
      }),
    ]);
    // Checkout gave up by itself, for example on an order it doesn't know.
    rzp.callMethod('on', [
      'fault.close',
      js.allowInterop(([dynamic _, dynamic __]) =>
          onError(RazorpayFailure.because('fault'))),
    ]);
    rzp.callMethod('open');
  }

  @override
  void dispose() {}
}

RazorpayCheckout createRazorpayCheckout() => _WebCheckout();
