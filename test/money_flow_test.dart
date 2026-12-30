import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/main.dart';
import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/services/pin_service.dart';
import 'package:flutter_ewallet/services/session.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/widgets/keypad.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_api.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _type(WidgetTester tester, String keys) async {
  for (final key in keys.split('')) {
    await tester.tap(find.descendant(
        of: find.byType(Keypad), matching: find.text(key)));
    await tester.pump();
  }
  await _settle(tester);
}

void main() {
  testWidgets('sending asks for a new PIN, and a retry can’t pay twice',
      (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi()..transfersToDrop = 1;
    await api.signIn();
    await tester.pumpWidget(const EWalletApp(initialRoute: AppRoutes.home));
    await _settle(tester);

    await tester.tap(find.text('Send'));
    await _settle(tester);
    await tester.tap(find.text('Priyadarshini Balasubramanian'));
    await _settle(tester);
    await _type(tester, '250');
    await tester.tap(find.text('Send ₹250'));
    await _settle(tester);

    expect(find.text('Create a PIN'), findsOneWidget);
    await _type(tester, '135790');
    expect(find.text('Enter it again'), findsOneWidget);
    await _type(tester, '135790');

    expect(find.text('That didn’t go through'), findsOneWidget);
    expect(find.textContaining('won’t be charged twice'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await _settle(tester);

    expect(find.text('Sent to Priyadarshini Balasubramanian'), findsOneWidget);
    final transfers = api.sentTo('/transfer');
    expect(transfers, hasLength(2));
    expect(transfers[0].headers['Idempotency-Key'], isNotEmpty);
    expect(transfers[0].headers['Idempotency-Key'],
        transfers[1].headers['Idempotency-Key']);
    expect(jsonDecode(transfers[1].body), {
      'fromBankAccountIban': walletIban,
      'toBankAccountIban': friendIban,
      'amount': 250.0,
      'typeId': 1,
      'description': 'Transfer',
    });

    await tester.tap(find.text('Done'));
    await _settle(tester);
    expect(find.text('Wallet balance'), findsOneWidget);
  });

  testWidgets('keys pressed faster than the screen redraws all count',
      (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await FakeApi().signIn();
    await tester.pumpWidget(const EWalletApp(initialRoute: AppRoutes.home));
    await _settle(tester);
    await tester.tap(find.text('To bank'));
    await _settle(tester);
    for (final key in ['1', '2', '0']) {
      await tester.tap(
          find.descendant(of: find.byType(Keypad), matching: find.text(key)));
    }
    await _settle(tester);
    expect(find.text('Move ₹120'), findsOneWidget);
  });

  testWidgets('can’t send more than the wallet holds', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await FakeApi().signIn();
    await tester.pumpWidget(const EWalletApp(initialRoute: AppRoutes.home));
    await _settle(tester);
    await tester.tap(find.text('To bank'));
    await _settle(tester);
    await _type(tester, '1234568');
    expect(find.textContaining('You have ₹12,34,567.89'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });

  test('the PIN is stored hashed, and locks after five wrong tries', () async {
    await FakeApi().signIn(storage: {'securityPin': '246810'});
    final pins = PinService.instance;

    // A PIN from an earlier version is upgraded, and its plain copy removed.
    expect(await pins.hasPin(), isTrue);
    final stored = await Session.storage.readAll();
    expect(stored.containsKey('securityPin'), isFalse);
    expect(stored.values.any((value) => value.contains('246810')), isFalse);

    for (var i = 0; i < 4; i++) {
      expect(await pins.check('000000'), PinCheck.wrong);
    }
    expect(await pins.check('000000'), PinCheck.locked);
    expect(await pins.check('246810'), PinCheck.locked);
    expect(await pins.lockedFor(), greaterThan(Duration.zero));
  });

  test('signing out forgets the PIN and the last user’s data', () async {
    await FakeApi().signIn();
    await WalletStore.instance.refresh();
    await PinService.instance.setPin('135790');
    Session.instance.onCleared = WalletStore.instance.clear;
    await Session.instance.clear();
    expect(await PinService.instance.hasPin(), isFalse);
    expect(WalletStore.instance.accounts, isEmpty);
    expect(WalletStore.instance.transactions, isEmpty);
  });

  test('parallel requests renew an expired session once', () async {
    final api = FakeApi();
    await api.signIn();
    api.rejectedTokens.add(FakeApi.token('first'));
    await Future.wait([
      HttpService.get('/cards'),
      HttpService.get('/users/me'),
      HttpService.get('/bank-accounts/users/1'),
    ]);
    expect(api.renewals, 1);
    expect(Session.instance.refreshToken, 'r1');
  });

  test('the first account is the wallet; the rest are banks', () async {
    await FakeApi().signIn();
    await WalletStore.instance.refresh();
    expect(WalletStore.instance.wallet?.iban, walletIban);
    expect(WalletStore.instance.banks.single.title, 'State Bank of India');
  });
}
