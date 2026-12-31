import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/services/auth_service.dart';
import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/passwords.dart';
import 'package:flutter_ewallet/utils/theme.dart';

enum _Step { email, code, password }

/// Resets a forgotten password: email, then the emailed code, then a new one.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  static const int _resendWait = 30;

  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();

  _Step _step = _Step.email;
  String? _error;
  bool _busy = false;
  bool _resending = false;
  int _wait = 0;
  Timer? _ticker;

  String get _address => _email.text.trim();

  @override
  void dispose() {
    _ticker?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  void _startWait() {
    _ticker?.cancel();
    setState(() => _wait = _resendWait);
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _wait--);
      if (_wait <= 0) timer.cancel();
    });
  }

  void _goTo(_Step step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _step = step;
      _error = null;
    });
  }

  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

  /// A server answer belongs under the field; a connection problem doesn't.
  void _fail(Object error) {
    if (_step != _Step.password &&
        error is ApiException &&
        !error.unconfirmed &&
        error.statusCode != null) {
      setState(() => _error = error.message);
    } else {
      showMessage(context, friendlyError(error), error: true);
    }
  }

  Future<void> _submit() async {
    if (_busy || !validateForm(_form)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      switch (_step) {
        case _Step.email:
          await AuthService.requestPasswordCode(_address);
          if (!mounted) return;
          _code.clear();
          _startWait();
          _goTo(_Step.code);
        case _Step.code:
          await AuthService.verifyPasswordCode(_address, _code.text);
          if (!mounted) return;
          _goTo(_Step.password);
        case _Step.password:
          await AuthService.resetPassword(_address, _code.text, _password.text);
          if (!mounted) return;
          _finish();
      }
    } catch (e) {
      if (mounted) _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _finish() {
    showMessage(context, 'Password changed. Sign in with your new one.');
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacementNamed(context, AppRoutes.signIn);
    }
  }

  Future<void> _resend() async {
    if (_busy || _resending || _wait > 0) return;
    setState(() => _resending = true);
    try {
      await AuthService.requestPasswordCode(_address);
      if (!mounted) return;
      _startWait();
      showMessage(context, 'We sent a new code');
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  List<Widget> _content() => switch (_step) {
        _Step.email => [
            const PageIntro(
              title: 'Reset your password',
              message:
                  'Enter the email you signed up with and we\'ll send you a code.',
            ),
            AppField(
              label: 'Email',
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.done,
              errorText: _error,
              onChanged: _clearError,
              onSubmitted: (_) => _submit(),
              validator: (value) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                      .hasMatch((value ?? '').trim())
                  ? null
                  : 'Enter a valid email address',
            ),
          ],
        _Step.code => [
            PageIntro(
              title: 'Check your email',
              message: 'If $_address has a wallet, a six-digit code is on its '
                  'way. It works for 10 minutes. Can\'t see it? Check your spam '
                  'folder.',
            ),
            AppField(
              label: 'Code',
              controller: _code,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 6,
              autofillHints: const [AutofillHints.oneTimeCode],
              textInputAction: TextInputAction.done,
              errorText: _error,
              onChanged: _clearError,
              onSubmitted: (_) => _submit(),
              validator: (value) =>
                  (value ?? '').length == 6 ? null : 'Enter all six digits',
            ),
            const SizedBox(height: Space.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _wait > 0 || _resending ? null : _resend,
                child: Text(_wait > 0
                    ? 'Send a new code in ${_wait}s'
                    : 'Send a new code'),
              ),
            ),
          ],
        _Step.password => [
            const PageIntro(
              title: 'Choose a new password',
              message: 'At least 6 characters.',
            ),
            AppField(
              label: 'New password',
              controller: _password,
              obscure: true,
              maxLength: 100,
              autofillHints: const [AutofillHints.newPassword],
              validator: newPasswordProblem,
            ),
            const SizedBox(height: Space.lg),
            AppField(
              label: 'Repeat new password',
              controller: _repeat,
              obscure: true,
              maxLength: 100,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              validator: (value) =>
                  value == _password.text ? null : 'The passwords don\'t match',
            ),
          ],
      };

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == _Step.email && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _busy || _step == _Step.email) return;
        _goTo(_Step.values[_step.index - 1]);
      },
      child: FormPage(
        formKey: _form,
        action: AppButton(
          label: switch (_step) {
            _Step.email => 'Send code',
            _Step.code => 'Check code',
            _Step.password => 'Change password',
          },
          loading: _busy,
          onPressed: _submit,
        ),
        children: [
          AnimatedSwitcher(
            duration: Motion.of(context, Motion.base),
            switchInCurve: Motion.curve,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [...previous, if (current != null) current],
            ),
            child: Column(
              key: ValueKey(_step),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _content(),
            ),
          ),
        ],
      ),
    );
  }
}
