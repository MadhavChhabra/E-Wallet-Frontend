import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/services/auth_service.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/google/web_button_stub.dart'
    if (dart.library.js_interop) 'package:flutter_ewallet/ui/widgets/google/web_button.dart';
import 'package:flutter_ewallet/utils/theme.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// "or" and Google's button, under the sign-in and sign-up forms. A first
/// visit creates the wallet, so both pages use it the same way.
///
/// Shows nothing until a Google client id is configured.
class GoogleSignInSection extends StatefulWidget {
  const GoogleSignInSection({super.key});

  @override
  State<GoogleSignInSection> createState() => _GoogleSignInSectionState();
}

class _GoogleSignInSectionState extends State<GoogleSignInSection> {
  StreamSubscription<GoogleSignInAccount?>? _accounts;
  bool _busy = false;

  /// Kept, because Google draws the button again for every new widget.
  Widget? _webButton;
  (bool, double)? _webButtonLook;

  @override
  void initState() {
    super.initState();
    if (kIsWeb && AuthService.googleEnabled) {
      _accounts = AuthService.googleAccounts.listen((account) {
        if (account != null) _signIn(account);
      });
    }
  }

  @override
  void dispose() {
    _accounts?.cancel();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final account = await AuthService.pickGoogleAccount();
      if (account != null) await _signIn(account);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e), error: true);
    }
  }

  Future<void> _signIn(GoogleSignInAccount account) async {
    // Sign-up can sit on top of sign-in, and both hear about the account.
    if (_busy || !mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return;
    }
    setState(() => _busy = true);
    try {
      await AuthService.signInWithGoogle(account);
      if (!mounted) return;
      await Navigator.pushNamedAndRemoveUntil(
          context, AppRoutes.home, (_) => false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, friendlyError(e), error: true);
    }
  }

  Widget _google(BuildContext context) {
    if (!kIsWeb || _busy) {
      return AppButton(
        label: 'Continue with Google',
        kind: AppButtonKind.secondary,
        loading: _busy,
        onPressed: _pick,
      );
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, box) {
        // Google draws it at most 400 wide.
        final look = (dark, min(box.maxWidth, 400.0));
        if (_webButtonLook != look) {
          _webButtonLook = look;
          _webButton = googleWebButton(dark: look.$1, width: look.$2);
        }
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(child: _webButton),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthService.googleEnabled) return const SizedBox.shrink();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.lg),
          child: Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.md),
                child: Text('or', style: context.type.caption),
              ),
              const Expanded(child: Divider()),
            ],
          ),
        ),
        _google(context),
      ],
    );
  }
}
