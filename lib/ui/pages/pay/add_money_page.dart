import 'package:flutter/material.dart';
import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/models/saved_card.dart';
import 'package:flutter_ewallet/services/payment_service.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/pay/amount_scaffold.dart';
import 'package:flutter_ewallet/ui/pages/pay/payment_status_page.dart';
import 'package:flutter_ewallet/ui/pages/pin/pin_page.dart';
import 'package:flutter_ewallet/ui/widgets/avatars.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/picker_sheet.dart';
import 'package:flutter_ewallet/utils/idempotency.dart';
import 'package:flutter_ewallet/utils/money.dart';

/// Puts money into the wallet, and only the wallet. It comes from UPI, a card
/// or net banking through Razorpay, or straight from a linked bank account.
class AddMoneyPage extends StatefulWidget {
  const AddMoneyPage({super.key, this.card, this.bank});

  final SavedCard? card;
  final Account? bank;

  @override
  State<AddMoneyPage> createState() => _AddMoneyPageState();
}

/// How the money gets in. Exactly one of [card] and [bank] is set, or neither
/// for Razorpay's full list of options.
class _Method {
  const _Method({this.card, this.bank});

  final SavedCard? card;
  final Account? bank;

  bool get isRazorpay => bank == null;
}

class _AddMoneyPageState extends State<AddMoneyPage> {
  AmountInput _amount = const AmountInput();
  final PaymentKey _key = PaymentKey();
  late _Method _method = _Method(card: widget.card, bank: widget.bank);

  Future<void> _chooseMethod() async {
    final store = WalletStore.instance;
    final chosen = await showPicker<_Method>(
      context,
      title: 'Add money using',
      rows: (sheet) => [
        AppRow(
          leading: const IconTile(Icons.bolt_rounded),
          title: 'UPI, card or net banking',
          subtitle: 'Pay on Razorpay’s secure page',
          selected: _method.isRazorpay && _method.card == null,
          trailing: SelectedMark(
              selected: _method.isRazorpay && _method.card == null),
          onTap: () => Navigator.pop(sheet, const _Method()),
        ),
        for (final card in store.cards)
          AppRow(
            leading: const IconTile(Icons.credit_card_rounded),
            title: card.title,
            subtitle: 'Ending ${card.last4}',
            selected: _method.card?.id == card.id,
            trailing: SelectedMark(selected: _method.card?.id == card.id),
            onTap: () => Navigator.pop(sheet, _Method(card: card)),
          ),
        for (final bank in store.banks)
          AppRow(
            leading: AccountTile(bank),
            title: bank.title,
            subtitle: accountSubtitle(bank),
            selected: _method.bank?.id == bank.id,
            trailing: SelectedMark(selected: _method.bank?.id == bank.id),
            onTap: () => Navigator.pop(sheet, _Method(bank: bank)),
          ),
      ],
    );
    if (chosen != null && mounted) setState(() => _method = chosen);
  }

  Future<void> _add(Account wallet) async {
    final amount = _amount.value;
    final method = _method;
    final bank = method.bank;

    // Razorpay asks for its own approval; our PIN guards our own accounts.
    if (bank != null) {
      final approved = await requirePin(
        context,
        reason: 'Move ${formatMoney(amount)} from ${bank.title} '
            'to your wallet',
      );
      if (!approved || !mounted) return;
    }

    final key = _key.keyFor('${bank?.iban}|$amount');
    await PaymentStatusPage.open(
      context,
      PaymentJob(
        amount: amount,
        from: bank?.title ??
            (method.card == null
                ? 'Razorpay'
                : '${method.card!.title} ending ${method.card!.last4}'),
        to: 'Wallet',
        workingLabel: 'Adding to your wallet',
        doneLabel: 'Added to your wallet',
        moneyIn: true,
        run: bank != null
            ? () => WalletStore.instance.transfer(
                  from: bank,
                  toIban: wallet.iban,
                  amount: amount,
                  note: 'Add money',
                  idempotencyKey: key,
                )
            : () => PaymentService.addMoney(
                  amount: amount,
                  wallet: wallet,
                  method: method.card == null ? null : 'card',
                ),
      ),
    );
  }

  Widget _source() {
    final card = _method.card;
    final bank = _method.bank;
    if (bank != null) {
      return PartyRow(
        leading: AccountTile(bank),
        title: 'From ${bank.title}',
        subtitle: accountSubtitle(bank),
        onTap: _chooseMethod,
      );
    }
    return PartyRow(
      leading: IconTile(
          card == null ? Icons.bolt_rounded : Icons.credit_card_rounded),
      title: card == null
          ? 'UPI, card or net banking'
          : '${card.title} ending ${card.last4}',
      subtitle: card == null
          ? 'Pay on Razorpay’s secure page'
          : 'Confirm it on Razorpay’s page',
      onTap: _chooseMethod,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: WalletStore.instance,
      builder: (context, _) {
        final wallet = WalletStore.instance.wallet;
        // Razorpay's smallest payment is one rupee.
        final tooSmall =
            _method.isRazorpay && !_amount.isZero && _amount.value < 1;
        return AmountScaffold(
          title: 'Add money',
          recipient: wallet == null
              ? const SizedBox.shrink()
              : PartyRow(
                  leading: AccountTile(wallet),
                  title: 'To your wallet',
                  subtitle: accountSubtitle(wallet),
                ),
          amount: _amount,
          onEdit: (edit) => setState(() => _amount = edit(_amount)),
          error: tooSmall ? 'Add at least ₹1' : null,
          helper: 'How much would you like to add?',
          quickAmounts: const [500, 1000, 2000],
          source: _source(),
          actionLabel:
              _amount.isZero ? 'Add' : 'Add ${formatMoney(_amount.value)}',
          onSubmit: wallet == null || _amount.isZero || tooSmall
              ? null
              : () => _add(wallet),
        );
      },
    );
  }
}
