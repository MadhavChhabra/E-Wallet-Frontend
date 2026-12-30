import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/services/auth_service.dart';
import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Lets a returning user into their wallet.
class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _signingIn = false;
  bool _usingGoogle = false;

  bool get _busy => _signingIn || _usingGoogle;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

  void _enter() =>
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.home, (_) => false);

  Future<void> _signIn() async {
    if (_busy || !validateForm(_form)) return;
    setState(() {
      _signingIn = true;
      _error = null;
    });
    try {
      await AuthService.signIn(_username.text.trim(), _password.text);
      if (mounted) _enter();
    } catch (e) {
      if (!mounted) return;
      setState(() => _signingIn = false);
      // Only an answer from the server is about what was typed.
      if (e is ApiException && !e.unconfirmed && e.statusCode != null) {
        setState(() => _error = e.message);
      } else {
        showMessage(context, friendlyError(e), error: true);
      }
    }
  }

  Future<void> _google() async {
    if (_busy) return;
    setState(() => _usingGoogle = true);
    try {
      final signedIn = await AuthService.signInWithGoogle();
      if (!mounted) return;
      if (signedIn) {
        _enter();
      } else {
        setState(() => _usingGoogle = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _usingGoogle = false);
      showMessage(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormPage(
      formKey: _form,
      action: AppButton(
        label: 'Sign in',
        loading: _signingIn,
        onPressed: _signIn,
      ),
      children: [
        const PageIntro(
          title: 'Welcome back',
          message: 'Sign in to your wallet.',
        ),
        AppField(
          label: 'Username',
          controller: _username,
          autofillHints: const [AutofillHints.username],
          onChanged: _clearError,
          validator: (value) =>
              (value ?? '').trim().isEmpty ? 'Enter your username' : null,
        ),
        const SizedBox(height: Space.lg),
        AppField(
          label: 'Password',
          controller: _password,
          obscure: true,
          autofillHints: const [AutofillHints.password],
          textInputAction: TextInputAction.done,
          errorText: _error,
          onChanged: _clearError,
          onSubmitted: (_) => _signIn(),
          validator: (value) =>
              (value ?? '').isEmpty ? 'Enter your password' : null,
        ),
        const SizedBox(height: Space.xs),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.forgotPassword),
            child: const Text('Forgot password?'),
          ),
        ),
        if (AuthService.googleEnabled) ...[
          const SizedBox(height: Space.md),
          AppButton(
            label: 'Continue with Google',
            kind: AppButtonKind.secondary,
            loading: _usingGoogle,
            onPressed: _google,
          ),
        ],
        const SizedBox(height: Space.xl),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('New here?', style: context.type.body),
            TextButton(
              onPressed: () =>
                  Navigator.pushReplacementNamed(context, AppRoutes.signUp),
              child: const Text('Create an account'),
            ),
          ],
        ),
      ],
    );
  }
}
