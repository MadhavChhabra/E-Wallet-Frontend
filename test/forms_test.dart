import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/main.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_api.dart';

/// Forms on a short phone, where the button covers part of the last field.
void main() {
  Future<void> open(WidgetTester tester, String route) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await FakeApi().signIn();
    await tester.pumpWidget(EWalletApp(initialRoute: route));
    await tester.pumpAndSettle();
  }

  for (final (route, count) in [
    (AppRoutes.signIn, 2),
    (AppRoutes.signUp, 5),
    (AppRoutes.changePassword, 3),
    (AppRoutes.addCard, 4),
  ]) {
    testWidgets('"Next" visits every field on $route', (tester) async {
      await open(tester, route);
      final fields = find.byType(EditableText);
      expect(fields, findsNWidgets(count));
      await tester.showKeyboard(fields.first);
      for (var i = 0; i < count; i++) {
        await tester.pumpAndSettle();
        expect(tester.widget<EditableText>(fields.at(i)).focusNode.hasFocus,
            isTrue,
            reason: 'field $i was skipped');
        if (i < count - 1) {
          await tester.testTextInput.receiveAction(TextInputAction.next);
        }
      }
    });
  }

  testWidgets('a mistake that is out of view is scrolled to', (tester) async {
    await open(tester, AppRoutes.signUp);
    final fields = find.byType(EditableText);
    for (final (i, text)
        in ['Asha', 'Tester', 'asha@example.test', 'ashatest'].indexed) {
      await tester.enterText(fields.at(i), text);
    }
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(fields.at(4).hitTestable(), findsNothing);

    await tester.tap(find.text('Create wallet'));
    await tester.pumpAndSettle();
    expect(
        find.text('Use at least 6 characters').hitTestable(), findsOneWidget);
  });
}
