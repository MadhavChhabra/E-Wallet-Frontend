import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/services/auth_service.dart';
import 'package:flutter_ewallet/ui/pages/pin/pin_page.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/google/google_sign_in_section.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Creates a new account, then offers to set the payment PIN.
class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _form = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  String? _emailError;
  String? _usernameError;
  bool _busy = false;

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _email.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  static String? _length(String? value, String empty, int min) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return empty;
    return text.length < min ? 'Use at least $min letters' : null;
  }

  static String? _checkEmail(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Enter your email';
    final shaped = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text);
    return shaped && text.length >= 6 ? null : 'Enter a valid email address';
  }

  static String? _checkUsername(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Choose a username';
    return text.length < 3 ? 'Use at least 3 characters' : null;
  }

  static String? _checkPassword(String? value) =>
      (value ?? '').length < 6 ? 'Use at least 6 characters' : null;

  Future<void> _create() async {
    if (_busy || !validateForm(_form)) return;
    setState(() {
      _busy = true;
      _emailError = null;
      _usernameError = null;
    });
    try {
      await AuthService.signUp(
        firstName: _firstName.text.trim(),
        lastName: _lastName.text.trim(),
        email: _email.text.trim(),
        username: _username.text.trim(),
        password: _password.text,
      );
    } catch (e) {
      if (mounted) _explain(e);
      return;
    }
    if (!mounted) return;
    // The PIN can be skipped here; the first payment asks for it again.
    await setUpPin(context);
    if (!mounted) return;
    await Navigator.pushNamedAndRemoveUntil(
        context, AppRoutes.home, (_) => false);
  }

  void _explain(Object error) {
    final message = friendlyError(error);
    final lower = message.toLowerCase();
    final taken = lower.contains('exist');
    setState(() {
      _busy = false;
      if (taken && lower.contains('username')) {
        _usernameError = 'That username is taken. Try another.';
      } else if (taken && lower.contains('email')) {
        _emailError = 'That email already has a wallet. Sign in instead.';
      }
    });
    if (_usernameError == null && _emailError == null) {
      showMessage(context, message, error: true);
    }
  }

  Widget _names(BuildContext context) {
    final first = AppField(
      label: 'First name',
      controller: _firstName,
      maxLength: 50,
      textCapitalization: TextCapitalization.words,
      autofillHints: const [AutofillHints.givenName],
      validator: (value) => _length(value, 'Enter your first name', 3),
    );
    final last = AppField(
      label: 'Last name',
      controller: _lastName,
      maxLength: 50,
      textCapitalization: TextCapitalization.words,
      autofillHints: const [AutofillHints.familyName],
      validator: (value) => _length(value, 'Enter your last name', 3),
    );
    final smallText = MediaQuery.textScalerOf(context).scale(1) <= 1.1;
    return LayoutBuilder(
      builder: (context, box) => smallText && box.maxWidth >= 380
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: first),
                const SizedBox(width: Space.md),
                Expanded(child: last),
              ],
            )
          : Column(
              children: [first, const SizedBox(height: Space.lg), last],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FormPage(
      formKey: _form,
      action: AppButton(
        label: 'Create wallet',
        loading: _busy,
        onPressed: _create,
      ),
      children: [
        const PageIntro(
          title: 'Create your wallet',
          message: 'It takes about a minute.',
        ),
        _names(context),
        const SizedBox(height: Space.lg),
        AppField(
          label: 'Email',
          controller: _email,
          maxLength: 50,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          errorText: _emailError,
          onChanged: (_) {
            if (_emailError != null) setState(() => _emailError = null);
          },
          validator: _checkEmail,
        ),
        const SizedBox(height: Space.lg),
        AppField(
          label: 'Username',
          controller: _username,
          maxLength: 20,
          autofillHints: const [AutofillHints.newUsername],
          inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
          errorText: _usernameError,
          onChanged: (_) {
            if (_usernameError != null) setState(() => _usernameError = null);
          },
          validator: _checkUsername,
        ),
        const SizedBox(height: Space.lg),
        AppField(
          label: 'Password',
          helper: 'At least 6 characters',
          controller: _password,
          obscure: true,
          maxLength: 100,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _create(),
          validator: _checkPassword,
        ),
        const GoogleSignInSection(),
        const SizedBox(height: Space.xl),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Already have a wallet?', style: context.type.body),
            TextButton(
              onPressed: () =>
                  Navigator.pushReplacementNamed(context, AppRoutes.signIn),
              child: const Text('Sign in'),
            ),
          ],
        ),
      ],
    );
  }
}
