import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/models/txn.dart';
import 'package:flutter_ewallet/services/auth_service.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/pay/send_amount_page.dart';
import 'package:flutter_ewallet/ui/widgets/avatars.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/iban.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// First step of sending: who is it for? Someone paid before, a scanned code,
/// or an account number.
class SendPage extends StatefulWidget {
  const SendPage({super.key, this.code});

  /// Set when arriving from a scanned code or a "send again" shortcut.
  final PaymentCode? code;

  @override
  State<SendPage> createState() => _SendPageState();
}

class _SendPageState extends State<SendPage> {
  late final TextEditingController _number =
      TextEditingController(text: groupIban(widget.code?.iban ?? ''));
  String? _error;
  bool _checking = false;

  /// Kept so backing out and trying again doesn't create another.
  PaymentCode? _practiceFriend;

  @override
  void initState() {
    super.initState();
    final code = widget.code;
    if (code != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _continue(code));
    }
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _submitTyped() async {
    final code = PaymentCode.parse(_number.text);
    if (code == null) {
      setState(() => _error = _number.text.trim().isEmpty
          ? 'Enter an account number'
          : 'That account number isn\'t right. Check for a missing digit.');
      return;
    }
    await _continue(code);
  }

  /// Checks the account exists before asking for an amount, so nobody types
  /// one and enters their PIN only to be told it can't be delivered.
  Future<void> _continue(PaymentCode code) async {
    if (_checking) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final result = await WalletStore.instance.checkRecipient(code.iban);
      if (!mounted) return;
      switch (result) {
        case RecipientCheck.ok:
          final known = WalletStore.instance.recentPeople
              .where((payee) => payee.iban == code.iban)
              .firstOrNull;
          await Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => SendAmountPage(
                iban: code.iban,
                name: known?.name ?? code.name,
                verified: known != null || code == _practiceFriend,
              ),
            ),
          );
        case RecipientCheck.ownAccount:
          setState(() => _error =
              'That\'s one of your own accounts. Use To bank or Add money.');
        case RecipientCheck.invalid:
          setState(() => _error =
              'That account number isn\'t right. Check for a missing digit.');
        case RecipientCheck.notFound:
          setState(() => _error = 'No E-Wallet account has that number.');
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _tryPracticeFriend() async {
    if (_checking) return;
    setState(() => _checking = true);
    PaymentCode? friend;
    try {
      friend = _practiceFriend ??= await AuthService.createPracticeFriend();
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e), error: true);
    }
    if (!mounted) return;
    setState(() => _checking = false);
    if (friend != null) await _continue(friend);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final code = PaymentCode.parse(data?.text ?? '');
    if (!mounted) return;
    if (code == null) {
      showMessage(context, 'There\'s no account number to paste', error: true);
      return;
    }
    setState(() {
      _number.text = groupIban(code.iban);
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: WalletStore.instance,
      builder: (context, _) {
        final people = WalletStore.instance.recentPeople.take(20).toList();
        final isDemo = WalletStore.instance.user?.isDemo ?? false;
        return FormPage(
          title: 'Send money',
          appBarActions: [
            IconButton(
              tooltip: 'Scan a code',
              icon: const Icon(Icons.qr_code_scanner_rounded),
              onPressed: () =>
                  Navigator.pushReplacementNamed(context, AppRoutes.scan),
            ),
            const SizedBox(width: Space.xs),
          ],
          action: AppButton(
            label: 'Continue',
            loading: _checking,
            onPressed: _submitTyped,
          ),
          children: [
            AppField(
              label: 'Account number',
              hint: 'DE89 3704 0044 0532 0130',
              helper: 'Your friend can find it under Receive in their app.',
              controller: _number,
              errorText: _error,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.characters,
              keyboardType: TextInputType.visiblePassword,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _submitTyped(),
              suffix: TextButton(
                onPressed: _paste,
                child: const Text('Paste'),
              ),
            ),
            const SizedBox(height: Space.xl),
            SectionHeader(people.isEmpty && isDemo ? 'Try it' : 'Send again'),
            const SizedBox(height: Space.xs),
            if (people.isEmpty && isDemo)
              AppCard.rows(
                children: [
                  AppRow(
                    leading: const PersonAvatar(Txn.practiceFriend),
                    title: Txn.practiceFriend,
                    subtitle: 'Another demo wallet, for you to pay',
                    onTap: _checking ? null : _tryPracticeFriend,
                  ),
                ],
              )
            else if (people.isEmpty)
              const AppCard(
                child: EmptyState(
                  icon: Icons.people_alt_rounded,
                  title: 'No one here yet',
                  message: 'People you pay show up here, so next time it '
                      'takes one tap.',
                ),
              )
            else
              AppCard.rows(
                children: [
                  for (final payee in people)
                    AppRow(
                      leading: PersonAvatar(payee.name),
                      title: payee.name,
                      subtitle: 'Account •••• ${payee.last4}',
                      onTap: () => _continue(
                          PaymentCode(iban: payee.iban, name: payee.name)),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}
