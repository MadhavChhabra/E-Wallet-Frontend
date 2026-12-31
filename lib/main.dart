import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/models/saved_card.dart';
import 'package:flutter_ewallet/services/session.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/accounts/link_bank_page.dart';
import 'package:flutter_ewallet/ui/pages/activity/transaction_page.dart';
import 'package:flutter_ewallet/ui/pages/auth/change_password_page.dart';
import 'package:flutter_ewallet/ui/pages/auth/forgot_password_page.dart';
import 'package:flutter_ewallet/ui/pages/auth/sign_in_page.dart';
import 'package:flutter_ewallet/ui/pages/auth/sign_up_page.dart';
import 'package:flutter_ewallet/ui/pages/cards/add_card_page.dart';
import 'package:flutter_ewallet/ui/pages/pay/add_money_page.dart';
import 'package:flutter_ewallet/ui/pages/pay/send_page.dart';
import 'package:flutter_ewallet/ui/pages/pay/to_bank_page.dart';
import 'package:flutter_ewallet/ui/pages/profile/delete_account_page.dart';
import 'package:flutter_ewallet/ui/pages/profile/help_page.dart';
import 'package:flutter_ewallet/ui/pages/profile/profile_page.dart';
import 'package:flutter_ewallet/ui/pages/qr/receive_page.dart';
import 'package:flutter_ewallet/ui/pages/qr/scan_page.dart';
import 'package:flutter_ewallet/ui/pages/shell/app_shell.dart';
import 'package:flutter_ewallet/ui/pages/splash_page.dart';
import 'package:flutter_ewallet/ui/pages/welcome_page.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/focus_ring.dart';
import 'package:flutter_ewallet/ui/widgets/web_phone_shell.dart';
import 'package:flutter_ewallet/utils/api_config.dart';
import 'package:flutter_ewallet/utils/iban.dart';
import 'package:flutter_ewallet/utils/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([
    // Payment screens are laid out for one hand on an upright phone.
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    ApiConfig.init(),
  ]);
  runApp(const EWalletApp());
}

class EWalletApp extends StatefulWidget {
  const EWalletApp({super.key, this.initialRoute = AppRoutes.splash});

  final String initialRoute;

  @override
  State<EWalletApp> createState() => _EWalletAppState();
}

class _EWalletAppState extends State<EWalletApp> {
  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Coming back to a browser tab after signing out in another one.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (Session.instance.isSignedIn) Session.instance.stillSignedIn();
      },
    );
    Session.instance.onCleared = WalletStore.instance.clear;
    Session.instance.onExpired = _onSessionExpired;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _onSessionExpired() {
    // Welcome goes underneath, so there is a way back to the demo.
    _navigator.currentState
      ?..pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false)
      ..pushNamed(AppRoutes.signIn);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _navigator.currentContext;
      if (context != null && context.mounted) {
        showMessage(context, 'You\'ve been signed out. Please sign in again.',
            error: true);
      }
    });
  }

  static const Set<String> _signedOutRoutes = {
    AppRoutes.splash,
    AppRoutes.welcome,
    AppRoutes.signIn,
    AppRoutes.signUp,
    AppRoutes.forgotPassword,
  };

  Route<dynamic> _route(RouteSettings settings) {
    final args = settings.arguments;
    // A bookmarked address must not open a signed-in screen with no session.
    final name =
        _signedOutRoutes.contains(settings.name) || Session.instance.isSignedIn
            ? settings.name
            : AppRoutes.splash;

    final Widget page = switch (name) {
      AppRoutes.welcome => const WelcomePage(),
      AppRoutes.signIn => const SignInPage(),
      AppRoutes.signUp => const SignUpPage(),
      AppRoutes.forgotPassword => const ForgotPasswordPage(),
      AppRoutes.home => const AppShell(),
      AppRoutes.addMoney => AddMoneyPage(
          card: args is SavedCard ? args : null,
          bank: args is Account ? args : null,
        ),
      AppRoutes.send => SendPage(code: args is PaymentCode ? args : null),
      AppRoutes.toBank => ToBankPage(bank: args is Account ? args : null),
      AppRoutes.receive => ReceivePage(account: args is Account ? args : null),
      AppRoutes.scan => const ScanPage(),
      AppRoutes.linkBank => const LinkBankPage(),
      AppRoutes.addCard => const AddCardPage(),
      AppRoutes.transaction =>
        args is int ? TransactionPage(id: args) : const SplashPage(),
      AppRoutes.profile => const ProfilePage(),
      AppRoutes.changePassword => const ChangePasswordPage(),
      AppRoutes.deleteAccount => const DeleteAccountPage(),
      AppRoutes.help => const HelpPage(),
      _ => const SplashPage(),
    };
    return MaterialPageRoute<dynamic>(
      settings: RouteSettings(name: name, arguments: args),
      builder: (_) => page,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Wallet',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigator,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      scrollBehavior: const _DragWithAnything(),
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        minScaleFactor: 0.9,
        maxScaleFactor: 1.35,
        child: WebPhoneShell(
          child: FocusRing(child: child ?? const SizedBox.shrink()),
        ),
      ),
      initialRoute: widget.initialRoute,
      // Always start from the splash, which decides where to go next.
      onGenerateInitialRoutes: (_) =>
          [_route(RouteSettings(name: widget.initialRoute))],
      onGenerateRoute: _route,
    );
  }
}

/// Lets a mouse drag lists too. Otherwise a laptop user can't pull to refresh,
/// or reach the end of a row that runs off the side.
class _DragWithAnything extends MaterialScrollBehavior {
  const _DragWithAnything();

  @override
  Set<PointerDeviceKind> get dragDevices =>
      {...super.dragDevices, PointerDeviceKind.mouse};
}
