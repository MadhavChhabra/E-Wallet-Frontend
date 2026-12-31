import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/services/auth_service.dart';
import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/money.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Says exactly what closing the account does, then does it.
class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_busy || !validateForm(_form)) return;
    final hasPassword = WalletStore.instance.user?.hasPassword ?? true;
    final ok = await confirmAction(
      context,
      title: 'Delete your account?',
      message: 'This happens straight away and can\'t be undone.',
      confirmLabel: 'Delete account',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      await AuthService.deleteAccount(hasPassword ? _password.text : null);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (hasPassword && e is ApiException && e.statusCode == 400) {
        setState(() => _error = 'That isn\'t your password.');
      } else {
        showMessage(context, friendlyError(e), error: true);
      }
      return;
    }
    navigator.pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
    if (navigator.mounted) {
      showMessage(navigator.context, 'Your account has been deleted');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: WalletStore.instance,
      builder: (context, _) {
        final store = WalletStore.instance;
        final left =
            store.accounts.fold(0.0, (sum, account) => sum + account.balance);
        return FormPage(
          title: 'Delete account',
          formKey: _form,
          action: AppButton(
            label: 'Delete account',
            kind: AppButtonKind.danger,
            loading: _busy,
            onPressed: _delete,
          ),
          children: [
            AppCard.rows(
              children: [
                if (left > 0)
                  AppRow(
                    leading: IconTile(
                      Icons.account_balance_wallet_rounded,
                      background: context.colors.dangerSoft,
                      foreground: context.colors.danger,
                    ),
                    title: 'You\'ll lose ${formatMoney(left)}',
                    titleLines: 2,
                    subtitle: 'What\'s left in your wallet and linked accounts',
                  ),
                const AppRow(
                  leading: IconTile(Icons.person_off_rounded),
                  title: 'Your details are erased',
                  titleLines: 2,
                  subtitle: 'Name, email, photo and saved cards',
                ),
                const AppRow(
                  leading: IconTile(Icons.receipt_long_rounded),
                  title: 'Past payments stay',
                  titleLines: 2,
                  subtitle: 'The other person still sees them, without your '
                      'name',
                ),
              ],
            ),
            if (store.user?.hasPassword ?? true) ...[
              const SizedBox(height: Space.xl),
              AppField(
                label: 'Your password',
                controller: _password,
                obscure: true,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                errorText: _error,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _delete(),
                validator: (value) =>
                    (value ?? '').isEmpty ? 'Enter your password' : null,
              ),
            ],
          ],
        );
      },
    );
  }
}
