import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/main.dart';
import 'package:flutter_ewallet/services/pin_service.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/pin/pin_page.dart';
import 'package:flutter_ewallet/ui/widgets/focus_ring.dart';
import 'package:flutter_ewallet/utils/iban.dart';
import 'package:flutter_ewallet/utils/theme.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_api.dart';

/// Checks every screen for screen readers: buttons need a name and enough space.
/// Colours are tested below, the text contrast check gives false errors.
void main() {
  for (final brightness in Brightness.values) {
    testWidgets('every screen is accessible in ${brightness.name} mode',
        (tester) async {
      final semantics = tester.ensureSemantics();
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.steenbakker.mobile_scanner/scanner/method'),
        (call) async => switch (call.method) {
          'state' => 2,
          'request' => false,
          _ => null,
        },
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.steenbakker.mobile_scanner/scanner/event'),
        (call) async => null,
      );
      await FakeApi().signIn();
      await tester.pumpWidget(const EWalletApp(initialRoute: AppRoutes.home));
      await _settle(tester);

      final problems = <String>[];
      Future<void> check(String screen) async {
        for (final guideline in [
          labeledTapTargetGuideline,
          iOSTapTargetGuideline,
        ]) {
          final result = await guideline.evaluate(tester);
          if (!result.passed) problems.add('$screen: ${result.reason}');
        }
      }

      for (final tab in ['Home', 'Activity', 'Insights', 'Accounts']) {
        await tester.tap(find.text(tab).last);
        await _settle(tester);
        await check(tab);
      }
      final navigator =
          tester.state<NavigatorState>(find.byType(Navigator).first);
      final store = WalletStore.instance;
      for (final (route, args) in [
        (AppRoutes.welcome, null),
        (AppRoutes.signIn, null),
        (AppRoutes.signUp, null),
        (AppRoutes.forgotPassword, null),
        (AppRoutes.changePassword, null),
        (AppRoutes.profile, null),
        (AppRoutes.deleteAccount, null),
        (AppRoutes.help, null),
        (AppRoutes.receive, null),
        (AppRoutes.scan, null),
        (AppRoutes.linkBank, null),
        (AppRoutes.addCard, null),
        (AppRoutes.addMoney, null),
        (AppRoutes.addMoney, store.cards.first),
        (AppRoutes.toBank, null),
        (AppRoutes.transaction, store.transactions.first.id),
        (AppRoutes.send, null),
        (
          AppRoutes.send,
          const PaymentCode(iban: friendIban, name: 'Priya'),
        ),
      ]) {
        navigator.pushNamed(route, arguments: args);
        await _settle(tester);
        await check(route);
        navigator.popUntil((route) => route.isFirst);
        await _settle(tester);
      }
      setUpPin(navigator.context);
      await _settle(tester);
      await check('PIN');

      expect(problems, isEmpty, reason: problems.join('\n'));
      semantics.dispose();
    });

    test('text stands out in ${brightness.name} mode', () {
      final c =
          brightness == Brightness.light ? AppColors.light : AppColors.dark;
      for (final (name, text, behind) in [
        ('text on page', c.ink, c.bg),
        ('text on card', c.ink, c.surface),
        ('quiet text on page', c.inkMuted, c.bg),
        ('quiet text on card', c.inkMuted, c.surface),
        ('link on page', c.brandText, c.bg),
        ('link on card', c.brandText, c.surface),
        ('error on page', c.danger, c.bg),
        ('error on card', c.danger, c.surface),
        ('button', c.onBrand, c.brand),
      ]) {
        final a = text.computeLuminance(), b = behind.computeLuminance();
        final ratio = (max(a, b) + 0.05) / (min(a, b) + 0.05);
        expect(ratio, greaterThanOrEqualTo(4.5), reason: name);
      }
    });
  }

  Future<SemanticsHandle> open(WidgetTester tester, String route) async {
    final semantics = tester.ensureSemantics();
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await FakeApi().signIn();
    await tester.pumpWidget(EWalletApp(initialRoute: route));
    await _settle(tester);
    return semantics;
  }

  testWidgets('a screen reader can name each box and press each key',
      (tester) async {
    final semantics = await open(tester, AppRoutes.signIn);
    for (final label in ['Username', 'Password']) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        containsSemantics(isTextField: true),
      );
    }
    final navigator =
        tester.state<NavigatorState>(find.byType(Navigator).first);
    setUpPin(navigator.context);
    await _settle(tester);
    for (final digit in ['1', '2', 'Delete']) {
      tester.semantics.tap(find.semantics.byLabel(digit));
      await tester.pump();
    }
    expect(find.bySemanticsLabel('1 of 6 digits entered'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a screen reader hears every wrong PIN', (tester) async {
    final semantics = await open(tester, AppRoutes.home);
    await PinService.instance.setPin('135790');
    final navigator =
        tester.state<NavigatorState>(find.byType(Navigator).first);
    requirePin(navigator.context, reason: 'Move money');
    await _settle(tester);
    final heard = <int>{};
    for (final left in ['4 tries', '3 tries']) {
      for (var i = 0; i < 6; i++) {
        await tester.tap(find.bySemanticsLabel('1'));
        await tester.pump();
      }
      await _settle(tester);
      final node =
          tester.getSemantics(find.bySemanticsLabel('Wrong PIN. $left left.'));
      expect(node, containsSemantics(isLiveRegion: true));
      heard.add(node.id);
    }
    // A browser only reads out a message that wasn't there before.
    expect(heard, hasLength(2));
    semantics.dispose();
  });

  testWidgets('Tab outlines where it is, and a click clears it',
      (tester) async {
    final semantics = await open(tester, AppRoutes.home);
    final ring = find.descendant(
      of: find.byType(FocusRing),
      matching: find.byType(CustomPaint),
    );
    final before = tester.widget<CustomPaint>(ring.first).foregroundPainter!;
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await _settle(tester);
    final after = tester.widget<CustomPaint>(ring.first).foregroundPainter!;
    expect(after.shouldRepaint(before), isTrue);
    await tester.tapAt(const Offset(200, 5));
    await _settle(tester);
    final clicked = tester.widget<CustomPaint>(ring.first).foregroundPainter!;
    expect(clicked.shouldRepaint(before), isFalse);
    semantics.dispose();
  });
}

/// Some screens animate for as long as they are open, so wait a fixed time.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}
