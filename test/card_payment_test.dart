import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/main.dart';
import 'package:flutter_ewallet/services/payment_service.dart';
import 'package:flutter_ewallet/services/razorpay/razorpay_checkout.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_api.dart';

/// Stands in for Razorpay's window: the test decides how it ends.
class _FakeCheckout implements RazorpayCheckout {
  final List<RazorpayOptions> opened = [];
  late RazorpaySuccess _onSuccess;
  late RazorpayError close;

  @override
  void open(
    RazorpayOptions options, {
    required RazorpaySuccess onSuccess,
    required RazorpayError onError,
  }) {
    opened.add(options);
    _onSuccess = onSuccess;
    close = onError;
  }

  void pay() => _onSuccess(RazorpayResult(
      orderId: 'order_1', paymentId: 'pay_1', signature: 'signed'));

  @override
  void dispose() {}
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  late FakeApi api;
  late _FakeCheckout checkout;

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await _settle(tester);
  }

  Future<void> open(WidgetTester tester, {bool withCards = true}) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    api = FakeApi();
    if (!withCards) api.cards.clear();
    checkout = _FakeCheckout();
    PaymentService.newCheckout = () => checkout;
    addTearDown(() => PaymentService.newCheckout = RazorpayCheckout.new);
    await api.signIn();
    await tester.pumpWidget(const EWalletApp(initialRoute: AppRoutes.home));
    await _settle(tester);
    await tap(tester, 'Add money');
  }

  Future<void> choose(WidgetTester tester, String method) async {
    await tap(tester, 'UPI, card or net banking');
    await tap(tester, method);
  }

  /// Runs out the message at the top, whose timer would outlive the test.
  Future<void> clearMessage(WidgetTester tester) =>
      tester.pumpAndSettle(const Duration(seconds: 1));

  testWidgets('a saved card pays with only its CVV left to type',
      (tester) async {
    await open(tester);
    await choose(tester, 'Visa card ending 1007');
    await tap(tester, '+₹500');
    await tap(tester, 'Add ₹500');

    final options = checkout.opened.single.toMap();
    expect(options['remember_customer'], isFalse);
    expect(options['prefill'], {
      'name': 'Venkatanarasimharaju Krishnamoorthy',
      'email': 'venkatanarasimharaju@example.com',
      'contact': '+919000090000',
      'method': 'card',
      'card[number]': '4100280000001007',
      'card[expiry]': '12/90',
    });
    expect(find.text('Adding to your wallet'), findsNothing,
        reason: 'nothing is on its way until Razorpay has been paid');

    checkout.pay();
    await _settle(tester);
    expect(find.text('Added to your wallet'), findsOneWidget);
    expect(find.text('Visa card ending 1007'), findsOneWidget);
  });

  testWidgets('cancelling goes back to the same amount, ready to try again',
      (tester) async {
    await open(tester);
    await tap(tester, '+₹500');
    await tap(tester, 'Add ₹500');
    expect(find.text('Waiting for Razorpay'), findsOneWidget);

    checkout.close(RazorpayFailure.because(null));
    await _settle(tester);
    expect(find.text('Payment cancelled. No money was added.'), findsOneWidget);
    expect(api.sentTo('/verify'), isEmpty);

    await tap(tester, 'Add ₹500');
    expect(checkout.opened, hasLength(2));
    checkout.close(RazorpayFailure.because(null));
    await clearMessage(tester);
  });

  testWidgets('a declined card is not called cancelled', (tester) async {
    await open(tester);
    await tap(tester, '+₹500');
    await tap(tester, 'Add ₹500');
    checkout.close(RazorpayFailure.because('payment_failed'));
    await _settle(tester);
    expect(find.text('The payment didn\'t go through. No money was added.'),
        findsOneWidget);
    await clearMessage(tester);
  });

  testWidgets('trying again after paying confirms it, and never pays twice',
      (tester) async {
    await open(tester);
    api.confirmationsToDrop = 1;
    await tap(tester, '+₹500');
    await tap(tester, 'Add ₹500');
    checkout.pay();
    await _settle(tester);
    expect(find.text('Not in your wallet yet'), findsOneWidget);
    expect(find.textContaining('won\'t be charged twice'), findsOneWidget);

    await tap(tester, 'Try again');
    expect(find.text('Added to your wallet'), findsOneWidget);
    expect(checkout.opened, hasLength(1));
    expect(api.sentTo('/verify'), hasLength(2));
  });

  testWidgets('a card Razorpay turns down can\'t be chosen', (tester) async {
    await open(tester);
    await choose(tester, 'Visa card ending 1111');
    expect(find.text('Doesn\'t work in test mode'), findsOneWidget);
    expect(find.text('Add money using'), findsOneWidget);
  });

  testWidgets('a card added while paying is ready to pay with', (tester) async {
    await open(tester, withCards: false);
    await tap(tester, 'UPI, card or net banking');
    await tap(tester, 'Add a card');
    await tap(tester, 'Visa');
    await tap(tester, 'Save card');

    expect(find.text('How much would you like to add?'), findsOneWidget);
    expect(find.text('Visa card ending 1007'), findsOneWidget);
    await clearMessage(tester);
  });

  testWidgets('real and repeated card numbers aren\'t saved', (tester) async {
    await open(tester);
    await tap(tester, 'UPI, card or net banking');
    await tap(tester, 'Add a card');
    for (final (number, problem) in [
      ('4111 1111 1111 1111', 'Real cards don\'t work'),
      ('4100 2800 0000 1007', 'You\'ve already saved this card'),
    ]) {
      await tester.enterText(find.byType(EditableText).first, number);
      await tap(tester, 'Save card');
      expect(find.textContaining(problem), findsOneWidget);
    }
    expect(api.requests.where((r) => r.method == 'POST'), isEmpty);
  });
}
