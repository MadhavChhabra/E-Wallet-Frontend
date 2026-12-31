import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/main.dart';
import 'package:flutter_ewallet/ui/pages/qr/scan_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'support/fake_api.dart';

/// The scanner never stops drawing, so wait a fixed time.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  test('the web page loads the QR reader, or the camera can never open', () {
    final page = File('web/index.html').readAsStringSync();
    expect(page, contains('@zxing/library@'));
    expect(page.indexOf('@zxing/library@'),
        lessThan(page.indexOf('flutter_bootstrap.js')));
  });

  test('the web page keeps the camera running from the second scan on', () {
    expect(File('web/index.html').readAsStringSync(),
        contains("document.addEventListener('pause'"));
  });

  testWidgets('trying again opens the camera once access is allowed',
      (tester) async {
    var allowed = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.steenbakker.mobile_scanner/scanner/method'),
      (call) async => switch (call.method) {
        'state' => 2,
        'request' => allowed,
        'start' => {
            'textureId': 1,
            'size': {'width': 480.0, 'height': 640.0},
            'torchable': false,
          },
        _ => null,
      },
    );
    await FakeApi().signIn();
    await tester.pumpWidget(const EWalletApp(initialRoute: AppRoutes.scan));
    await settle(tester);
    expect(find.text('Camera access is off'), findsOneWidget);
    expect(find.text('Enter account number'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('Camera access is off'), findsOneWidget);
    expect(find.text('The camera still isn\'t available.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));

    allowed = true;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('Camera access is off'), findsNothing);
    expect(find.text('Point the camera at an E-Wallet code'), findsOneWidget);
  });

  test('each camera problem says what to do about it', () {
    String title(MobileScannerErrorCode code, [String? message]) =>
        cameraProblem(
          MobileScannerException(
            errorCode: code,
            errorDetails: MobileScannerErrorDetails(message: message),
          ),
          web: true,
        ).$1;

    expect(
        title(MobileScannerErrorCode.permissionDenied), 'Camera access is off');
    expect(title(MobileScannerErrorCode.unsupported), 'No camera found');
    expect(
        title(MobileScannerErrorCode.genericError,
            'NotReadableError: Could not start video source'),
        'The camera is busy');
    expect(title(MobileScannerErrorCode.genericError, 'ZXing is not defined'),
        'The camera didn\'t start');
  });
}
