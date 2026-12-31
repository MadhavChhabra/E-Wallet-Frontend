import 'package:flutter/material.dart';
import 'package:flutter_ewallet/services/auth_service.dart';
import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/passwords.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Replaces the password of the signed-in user.
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _repeat = TextEditingController();
  String? _currentError;
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _repeat.dispose();
    super.dispose();
  }

  String? _checkNext(String? value) {
    if (value == _current.text && value != '') {
      return 'Choose one that differs from your current password';
    }
    return newPasswordProblem(value);
  }

  Future<void> _save() async {
    if (_busy || !validateForm(_form)) return;
    setState(() {
      _busy = true;
      _currentError = null;
    });
    try {
      await AuthService.changePassword(_current.text, _next.text);
      if (!mounted) return;
      showMessage(context, 'Password changed');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (e is ApiException && const {400, 401, 403}.contains(e.statusCode)) {
        setState(() => _currentError = 'That isn\'t your current password.');
      } else {
        showMessage(context, friendlyError(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormPage(
      title: 'Change password',
      formKey: _form,
      action: AppButton(
        label: 'Change password',
        loading: _busy,
        onPressed: _save,
      ),
      children: [
        AppField(
          label: 'Current password',
          controller: _current,
          obscure: true,
          autofillHints: const [AutofillHints.password],
          errorText: _currentError,
          onChanged: (_) {
            if (_currentError != null) setState(() => _currentError = null);
          },
          validator: (value) =>
              (value ?? '').isEmpty ? 'Enter your current password' : null,
        ),
        const SizedBox(height: Space.lg),
        AppField(
          label: 'New password',
          helper: 'At least 6 characters',
          controller: _next,
          obscure: true,
          maxLength: 100,
          autofillHints: const [AutofillHints.newPassword],
          validator: _checkNext,
        ),
        const SizedBox(height: Space.lg),
        AppField(
          label: 'Repeat new password',
          controller: _repeat,
          obscure: true,
          maxLength: 100,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          validator: (value) =>
              value == _next.text ? null : 'The passwords don\'t match',
        ),
      ],
    );
  }
}
