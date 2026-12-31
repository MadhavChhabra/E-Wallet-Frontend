import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/main.dart';
import 'package:flutter_ewallet/services/session.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_api.dart';

void main() {
  Future<FakeApi> open(WidgetTester tester, {bool hasPassword = true}) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi(hasPassword: hasPassword);
    await api.signIn();
    await tester.pumpWidget(const EWalletApp(initialRoute: AppRoutes.home));
    await tester.pumpAndSettle();
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pushNamed(AppRoutes.deleteAccount);
    await tester.pumpAndSettle();
    return api;
  }

  Future<void> tapDelete(WidgetTester tester) async {
    // The page title says the same.
    await tester.tap(find.widgetWithText(AppButton, 'Delete account').last);
    await tester.pumpAndSettle();
  }

  for (final closed in [false, true]) {
    testWidgets(
        closed
            ? 'someone who deleted their account isn\'t offered for payment'
            : 'someone paid before is offered for payment', (tester) async {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await FakeApi(friendClosed: closed).signIn();
      await tester.pumpWidget(const EWalletApp(initialRoute: AppRoutes.home));
      await tester.pumpAndSettle();
      final offered = closed ? findsNothing : findsOneWidget;
      expect(find.text('Send again'), offered);

      // The lunch money they sent.
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushNamed(AppRoutes.transaction, arguments: 6);
      await tester.pumpAndSettle();
      expect(find.text('Lunch'), findsOneWidget);
      expect(find.text('Send to Priyadarshini'), offered);
    });
  }

  testWidgets('says how much money would be lost', (tester) async {
    await open(tester);
    expect(find.text('You\'ll lose ₹1,12,34,567.88'), findsOneWidget);
  });

  testWidgets('asks for the password, and for confirmation', (tester) async {
    final api = await open(tester);

    await tapDelete(tester);
    expect(find.text('Enter your password'), findsOneWidget);
    expect(find.text('Delete your account?'), findsNothing);

    await tester.enterText(find.byType(EditableText), FakeApi.password);
    await tapDelete(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.sentTo('/users/me').where((r) => r.method == 'DELETE'), isEmpty);
    expect(Session.instance.isSignedIn, isTrue);
  });

  testWidgets('a wrong password keeps the account', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(EditableText), 'not-it');
    await tapDelete(tester);
    await tapDelete(tester);
    expect(find.text('That isn\'t your password.'), findsOneWidget);
    expect(Session.instance.isSignedIn, isTrue);
  });

  testWidgets('deleting signs out and returns to the start', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(EditableText), FakeApi.password);
    await tapDelete(tester);
    await tapDelete(tester);
    expect(find.text('Create a wallet'), findsOneWidget);
    expect(find.text('Your account has been deleted'), findsOneWidget);
    expect(Session.instance.isSignedIn, isFalse);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('people without a password only confirm', (tester) async {
    final api = await open(tester, hasPassword: false);
    expect(find.byType(EditableText), findsNothing);
    await tapDelete(tester);
    await tapDelete(tester);
    expect(find.text('Create a wallet'), findsOneWidget);
    final sent =
        api.sentTo('/users/me').singleWhere((r) => r.method == 'DELETE');
    expect(jsonDecode(sent.body), isEmpty);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });
}
