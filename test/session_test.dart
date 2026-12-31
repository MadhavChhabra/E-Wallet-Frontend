import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/main.dart';
import 'package:flutter_ewallet/services/auth_service.dart';
import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/services/pin_service.dart';
import 'package:flutter_ewallet/services/session.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/shell/insights_tab.dart';
import 'package:flutter_ewallet/utils/passwords.dart';
import 'package:flutter_ewallet/utils/theme.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_api.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Browser tabs share what is saved, so "another tab" here changes the storage
/// behind the app's back.
void main() {
  testWidgets('signing out in another tab leaves nothing to pay with here',
      (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi();
    await api.signIn();
    await PinService.instance.setPin('135790');
    await tester.pumpWidget(const EWalletApp(initialRoute: AppRoutes.home));
    await _settle(tester);
    await tester.tap(find.text('To bank'));
    await _settle(tester);
    await tester.tap(find.text('5'));
    await _settle(tester);

    await Session.storage.deleteAll();
    await tester.tap(find.text('Move ₹5'));
    await _settle(tester);

    expect(find.text('Create a PIN'), findsNothing);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(api.sentTo('/transfer'), isEmpty);
    expect(WalletStore.instance.accounts, isEmpty);

    // There is a way back to the demo from here, once the message has gone.
    await tester.pump(const Duration(seconds: 6));
    await _settle(tester);
    await tester.tap(find.byType(BackButton));
    await _settle(tester);
    expect(find.textContaining('Try the demo'), findsOneWidget);
  });

  testWidgets('coming back to a tab that was signed out elsewhere',
      (tester) async {
    await FakeApi().signIn();
    await tester.pumpWidget(const EWalletApp(initialRoute: AppRoutes.home));
    await _settle(tester);
    await Session.storage.deleteAll();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await _settle(tester);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  test('someone else signing in elsewhere keeps their session', () async {
    await FakeApi().signIn();
    await Session.storage
        .write(key: 'user', value: jsonEncode({'id': 2, 'username': 'priya'}));
    expect(await Session.instance.stillSignedIn(), isFalse);
    expect(Session.instance.isSignedIn, isFalse);
    expect(await Session.storage.read(key: 'refreshToken'), 'r0');
  });

  test('uses the tokens another tab has already renewed', () async {
    final api = FakeApi();
    await api.signIn();
    api.rejectedTokens.add(FakeApi.token('first'));
    await Session.storage.write(key: 'token', value: FakeApi.token('other'));
    await Session.storage.write(key: 'refreshToken', value: 'r9');
    await HttpService.get('/cards');
    expect(api.renewals, 0);
    expect(Session.instance.refreshToken, 'r9');
  });

  test('a username works however it is typed', () async {
    final api = FakeApi();
    await api.signIn();
    await expectLater(
        AuthService.signIn(' PriyaB', 'secret123'), throwsException);
    expect(jsonDecode(api.sentTo('/auth/login').single.body),
        {'username': 'priyab', 'password': 'secret123'});
  });

  test('refuses a new password the server would not accept later', () {
    expect(newPasswordProblem('12345'), isNotNull);
    expect(newPasswordProblem('secret12 '), isNotNull);
    expect(newPasswordProblem(' secret12'), isNotNull);
    expect(newPasswordProblem('my secret 12'), isNull);
  });

  testWidgets('insights opened early still fetches the older months',
      (tester) async {
    final api = FakeApi(pages: 3);
    await api.signIn();
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(Brightness.light),
      home: const Scaffold(body: InsightsTab()),
    ));
    await WalletStore.instance.refresh();
    await _settle(tester);
    expect(
      api
          .sentTo('/transactions/users/1')
          .map((r) => r.url.queryParameters['page']),
      ['0', '1', '2'],
    );
  });
}
