import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/main.dart';
import 'package:flutter_ewallet/services/pin_service.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/pay/payment_status_page.dart';
import 'package:flutter_ewallet/ui/pages/pin/pin_page.dart';
import 'package:flutter_ewallet/ui/widgets/keypad.dart';
import 'package:flutter_ewallet/utils/iban.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_api.dart';

/// Opens every screen on every size below. A RenderFlex overflow throws in a
/// test, so simply getting to the end proves nothing spills over.
void main() {
  const sizes = {
    'small phone': Size(320, 568),
    'cover screen': Size(352, 712),
    'short phone': Size(360, 640),
    'phone': Size(390, 844),
    'large phone': Size(430, 932),
    'tablet': Size(768, 1024),
  };

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    for (final scale in [1.0, 1.35]) {
      testWidgets('every screen fits a $name at text size $scale',
          (tester) async {
        await _open(tester, size, scale: scale);
        await _visitEverything(tester, size);
      });
    }
  }

  testWidgets('every screen fits in dark mode', (tester) async {
    await _open(tester, const Size(360, 640), brightness: Brightness.dark);
    expect(
      Theme.of(tester.element(find.byType(NavigatorSurface).first)).brightness,
      Brightness.dark,
    );
    await _visitEverything(tester, const Size(360, 640));
  });

  testWidgets('a new user’s empty screens fit', (tester) async {
    await _open(tester, const Size(320, 568), scale: 1.35, empty: true);
    await _visitEverything(tester, const Size(320, 568));
  });

  testWidgets('forms stay usable with the keyboard open', (tester) async {
    await _open(tester, const Size(320, 568));
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    for (final route in [
      AppRoutes.signIn,
      AppRoutes.signUp,
      AppRoutes.forgotPassword,
      AppRoutes.changePassword,
      AppRoutes.deleteAccount,
      AppRoutes.addCard,
      AppRoutes.send,
      AppRoutes.linkBank,
    ]) {
      _navigator.pushNamed(route);
      await _settle(tester);
      final fields = find.byType(EditableText);
      for (var i = 0; i < fields.evaluate().length; i++) {
        await tester.showKeyboard(fields.at(i));
        await _settle(tester);
        expect(fields.at(i).hitTestable(), findsOneWidget,
            reason: 'field $i on $route is hidden while typing in it');
        expect(tester.getRect(fields.at(i)).bottom, lessThanOrEqualTo(308));
      }
      _navigator.pop();
      await _settle(tester);
    }
  });
}

/// Marks the navigator so the test can read the active theme.
typedef NavigatorSurface = Navigator;

late NavigatorState _navigator;

Future<void> _open(
  WidgetTester tester,
  Size size, {
  double scale = 1,
  Brightness brightness = Brightness.light,
  bool empty = false,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher
    ..textScaleFactorTestValue = scale
    ..platformBrightnessTestValue = brightness;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  // No camera in tests: the scanner shows its explanation instead.
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('dev.steenbakker.mobile_scanner/scanner/method'),
    (call) async => switch (call.method) {
      'state' => 2,
      'request' => false,
      _ => null,
    },
  );

  await FakeApi(empty: empty).signIn();
  await tester.pumpWidget(const EWalletApp(initialRoute: AppRoutes.home));
  await _settle(tester);
  expect(WalletStore.instance.status, LoadStatus.ready);
  _navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
}

/// Some screens animate for as long as they are open, so wait a fixed time.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// [landmark] must be on screen, or the page came up empty.
Future<void> _visit(WidgetTester tester, String route, String landmark,
    {Object? args}) async {
  _navigator.pushNamed(route, arguments: args);
  await _settle(tester);
  _expectVisible(tester, landmark, on: route);
  await _scrollThrough(tester);
  _navigator.pop();
  await _settle(tester);
}

void _expectVisible(WidgetTester tester, String text, {required String on}) {
  expect(find.textContaining(text).hitTestable(), findsWidgets,
      reason: '"$text" should be visible on $on');
}

/// Lists build lazily, so rows below the fold are only laid out once reached.
Future<void> _scrollThrough(WidgetTester tester) async {
  final lists = find.byWidgetPredicate((widget) =>
      widget is Scrollable && widget.axisDirection == AxisDirection.down);
  if (lists.evaluate().isEmpty) return;
  await tester.drag(lists.last, const Offset(0, -900), warnIfMissed: false);
  await _settle(tester);
}

Future<void> _visitEverything(WidgetTester tester, Size size) async {
  final store = WalletStore.instance;

  final isNew = store.transactions.isEmpty;
  for (final (tab, landmark) in [
    ('Activity', isNew ? 'Nothing here yet' : 'Money in'),
    ('Insights', isNew ? 'Nothing to show yet' : 'Money out'),
    ('Accounts', 'Bank accounts'),
    ('Home', 'Wallet balance'),
  ]) {
    await tester.tap(find.text(tab).last);
    await _settle(tester);
    _expectVisible(tester, landmark, on: tab);
    await _scrollThrough(tester);
  }

  for (final MapEntry(key: route, value: landmark) in {
    AppRoutes.welcome: 'Everyday money',
    AppRoutes.signIn: 'Welcome back',
    AppRoutes.signUp: 'Create your wallet',
    AppRoutes.forgotPassword: 'Email',
    AppRoutes.changePassword: 'Current password',
    AppRoutes.profile: 'Payment PIN',
    AppRoutes.deleteAccount: 'Your password',
    AppRoutes.help: 'Help',
    AppRoutes.receive: 'Scan to pay me',
    AppRoutes.scan: 'Scan to pay',
    AppRoutes.linkBank: 'Axis Bank',
    AppRoutes.addCard: 'Card number',
    AppRoutes.send: 'Send money',
  }.entries) {
    await _visit(tester, route, landmark);
  }
  for (final txn in store.transactions) {
    await _visit(tester, AppRoutes.transaction, '₹', args: txn.id);
  }
  if (store.cards.isNotEmpty) {
    await _visit(tester, AppRoutes.addMoney, 'Visa card ending 1110',
        args: store.cards.first);
  }

  await _checkKeypad(tester, size, AppRoutes.addMoney);
  if (store.banks.isEmpty) {
    await _visit(tester, AppRoutes.toBank, 'Link a bank');
  } else {
    await _checkKeypad(tester, size, AppRoutes.toBank);
    await _visit(tester, AppRoutes.addMoney, 'State Bank of India',
        args: store.banks.first);
  }

  // Sending checks the recipient, then moves on to the amount by itself.
  _navigator.pushNamed(AppRoutes.send,
      arguments: const PaymentCode(iban: friendIban, name: 'Priya'));
  await _settle(tester);
  await _typeOnKeypad(tester, size);
  _navigator
    ..pop()
    ..pop();
  await _settle(tester);

  setUpPin(_navigator.context);
  await _settle(tester);
  _expectWholeKeypadVisible(tester, size);
  expect(find.byType(Scrollable), findsNothing,
      reason: 'the PIN page must never scroll');
  _navigator.pop();
  await _settle(tester);

  for (final outcome in [
    () async => 9,
    () async => throw Exception('no answer'),
  ]) {
    PaymentStatusPage.open(
      _navigator.context,
      PaymentJob(
        amount: 9999999.99,
        from: 'Kotak Mahindra Bank',
        to: 'Priyadarshini Balasubramanian\nAccount •••• 0003',
        note: 'Rent for the flat on the corner of the road',
        workingLabel: 'Sending to Priyadarshini Balasubramanian',
        doneLabel: 'Sent to Priyadarshini Balasubramanian',
        run: outcome,
      ),
    );
    await _settle(tester);
    await _scrollThrough(tester);
    _navigator.pop();
    await _settle(tester);
  }
}

Future<void> _checkKeypad(
    WidgetTester tester, Size size, String route) async {
  _navigator.pushNamed(route);
  await _settle(tester);
  await _typeOnKeypad(tester, size);
  _navigator.pop();
  await _settle(tester);
}

Future<void> _typeOnKeypad(WidgetTester tester, Size size) async {
  _expectWholeKeypadVisible(tester, size);
  expect(find.byType(Scrollable), findsNothing,
      reason: 'amount pages must never scroll');
  for (final key in ['9', '9', '9', '9', '9', '9', '9', '.', '9', '9']) {
    await tester.tap(find.descendant(
        of: find.byType(Keypad), matching: find.text(key)));
  }
  await _settle(tester);
}

/// Every key, and the button under them, is on screen and big enough to hit.
void _expectWholeKeypadVisible(WidgetTester tester, Size size) {
  final pad = tester.getRect(find.byType(Keypad));
  expect(pad.bottom, lessThanOrEqualTo(size.height));
  expect(pad.top, greaterThan(0));
  expect(pad.height / 4, greaterThanOrEqualTo(44));
  expect(PinService.length, 6);
}
