import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/pay/amount_scaffold.dart';
import 'package:flutter_ewallet/ui/pages/pay/payment_status_page.dart';
import 'package:flutter_ewallet/ui/pages/pin/pin_page.dart';
import 'package:flutter_ewallet/ui/widgets/avatars.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/picker_sheet.dart';
import 'package:flutter_ewallet/utils/idempotency.dart';
import 'package:flutter_ewallet/utils/money.dart';

/// Moves money out of the wallet into one of the user's own bank accounts.
class ToBankPage extends StatefulWidget {
  const ToBankPage({super.key, this.bank});

  final Account? bank;

  @override
  State<ToBankPage> createState() => _ToBankPageState();
}

class _ToBankPageState extends State<ToBankPage> {
  AmountInput _amount = const AmountInput();
  final PaymentKey _key = PaymentKey();
  late String? _bankIban = widget.bank?.iban;

  Future<void> _chooseBank(Account selected) async {
    final chosen = await pickAccount(
      context,
      title: 'Move money to',
      accounts: WalletStore.instance.banks,
      selected: selected,
    );
    if (chosen != null && mounted) setState(() => _bankIban = chosen.iban);
  }

  Future<void> _move(Account wallet, Account bank) async {
    final amount = _amount.value;
    final approved = await requirePin(
      context,
      reason: 'Move ${formatMoney(amount)} to ${bank.title}',
    );
    if (!approved || !mounted) return;

    final key = _key.keyFor('${bank.iban}|$amount');
    await PaymentStatusPage.open(
      context,
      PaymentJob(
        amount: amount,
        from: 'Wallet',
        to: '${bank.title}\n${bank.maskedNumber}',
        workingLabel: 'Moving to ${bank.title}',
        doneLabel: 'Moved to ${bank.title}',
        run: () => WalletStore.instance.transfer(
          from: wallet,
          toIban: bank.iban,
          amount: amount,
          note: 'Move to bank',
          idempotencyKey: key,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: WalletStore.instance,
      builder: (context, _) {
        final store = WalletStore.instance;
        final wallet = store.wallet;
        final banks = store.banks;
        if (wallet == null || banks.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('To bank')),
            body: Center(
              child: SingleChildScrollView(
                child: EmptyState(
                  icon: Icons.account_balance_rounded,
                  title: 'Link a bank account first',
                  message: 'Then you can move money from your wallet to your '
                      'bank whenever you like.',
                  actionLabel: 'Link a bank account',
                  onAction: () =>
                      Navigator.pushNamed(context, AppRoutes.linkBank),
                ),
              ),
            ),
          );
        }

        final bank = store.accountByIban(_bankIban) ?? banks.first;
        final short = _amount.value > wallet.balance;
        return AmountScaffold(
          title: 'To bank',
          recipient: PartyRow(
            leading: AccountTile(bank),
            title: 'To ${bank.title}',
            subtitle: accountSubtitle(bank),
            onTap: () => _chooseBank(bank),
          ),
          amount: _amount,
          onEdit: (edit) => setState(() => _amount = edit(_amount)),
          helper: 'Arrives straight away',
          error: short
              ? 'You have ${formatMoney(wallet.balance)} in your wallet'
              : null,
          source: PartyRow(
            leading: AccountTile(wallet),
            title: 'From your wallet',
            subtitle: accountSubtitle(wallet),
          ),
          actionLabel:
              _amount.isZero ? 'Move' : 'Move ${formatMoney(_amount.value)}',
          onSubmit: _amount.isZero || short ? null : () => _move(wallet, bank),
        );
      },
    );
  }
}
