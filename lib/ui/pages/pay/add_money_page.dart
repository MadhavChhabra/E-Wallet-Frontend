import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/models/saved_card.dart';
import 'package:flutter_ewallet/services/payment_service.dart';
import 'package:flutter_ewallet/services/razorpay/razorpay_models.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/pay/amount_scaffold.dart';
import 'package:flutter_ewallet/ui/pages/pay/payment_status_page.dart';
import 'package:flutter_ewallet/ui/pages/pin/pin_page.dart';
import 'package:flutter_ewallet/ui/widgets/avatars.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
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

/// How the money gets in: a saved [card], a linked [bank], or with neither set,
/// Razorpay's full list of options.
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

  /// Razorpay is opening, or open over this page.
  bool _paying = false;

  Future<void> _chooseMethod() async {
    final store = WalletStore.instance;
    var addCard = false;
    final chosen = await showPicker<_Method>(
      context,
      title: 'Add money using',
      rows: (sheet) => [
        AppRow(
          leading: const IconTile(Icons.bolt_rounded),
          title: 'UPI, card or net banking',
          subtitle: 'Pay on Razorpay\'s secure page',
          selected: _method.isRazorpay && _method.card == null,
          trailing: SelectedMark(
              selected: _method.isRazorpay && _method.card == null),
          onTap: () => Navigator.pop(sheet, const _Method()),
        ),
        for (final card in store.cards)
          if (card.problem case final problem?)
            Opacity(
              opacity: 0.55,
              child: AppRow(
                leading: const IconTile(Icons.credit_card_off_rounded),
                title: card.label,
                subtitle: problem,
              ),
            )
          else
            AppRow(
              leading: const IconTile(Icons.credit_card_rounded),
              title: card.label,
              subtitle: 'You only enter the CVV',
              selected: _method.card?.id == card.id,
              trailing: SelectedMark(selected: _method.card?.id == card.id),
              onTap: () => Navigator.pop(sheet, _Method(card: card)),
            ),
        AppRow(
          leading: const IconTile(Icons.add_rounded),
          title: 'Add a card',
          onTap: () {
            addCard = true;
            Navigator.pop(sheet);
          },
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
    if (!mounted) return;
    if (addCard) {
      final saved = await Navigator.pushNamed(context, AppRoutes.addCard);
      if (saved is SavedCard && mounted) {
        setState(() => _method = _Method(card: saved));
      }
    } else if (chosen != null) {
      setState(() => _method = chosen);
    }
  }

  /// Takes the payment on Razorpay, over this page. Null if it didn't happen,
  /// leaving everything here as it was for another try.
  Future<RazorpayResult?> _payOnRazorpay(
    double amount,
    Account wallet,
    SavedCard? card,
  ) async {
    setState(() => _paying = true);
    try {
      return await PaymentService.pay(
          amount: amount, wallet: wallet, card: card);
    } on PaymentCancelled {
      if (mounted) {
        showMessage(context, 'Payment cancelled. No money was added.',
            icon: Icons.info_outline_rounded);
      }
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
    return null;
  }

  Future<void> _add(Account wallet) async {
    final amount = _amount.value;
    final card = _method.card;
    final bank = _method.bank;
    final Future<int?> Function() run;

    // Razorpay asks for its own approval; our PIN guards our own accounts.
    if (bank != null) {
      final approved = await requirePin(
        context,
        reason: 'Move ${formatMoney(amount)} from ${bank.title} '
            'to your wallet',
      );
      if (!approved || !mounted) return;
      final key = _key.keyFor('${bank.iban}|$amount');
      run = () => WalletStore.instance.transfer(
            from: bank,
            toIban: wallet.iban,
            amount: amount,
            note: 'Add money',
            idempotencyKey: key,
          );
    } else {
      final paid = await _payOnRazorpay(amount, wallet, card);
      if (paid == null || !mounted) return;
      run = () => PaymentService.confirm(paid);
    }

    await PaymentStatusPage.open(
      context,
      PaymentJob(
        amount: amount,
        from: bank?.title ?? (card == null ? 'Razorpay' : card.label),
        to: 'Wallet',
        workingLabel: 'Adding to your wallet',
        doneLabel: 'Added to your wallet',
        failedLabel: bank == null ? 'Not in your wallet yet' : null,
        moneyIn: true,
        run: run,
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
      title: card == null ? 'UPI, card or net banking' : card.label,
      subtitle: card == null
          ? 'Pay on Razorpay\'s secure page'
          : 'Test card: any CVV and any 4-digit OTP',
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
        final page = AmountScaffold(
          title: 'Add money',
          busy: _paying,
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
          actionLabel: _paying
              ? 'Waiting for Razorpay'
              : _amount.isZero
                  ? 'Add'
                  : 'Add ${formatMoney(_amount.value)}',
          onSubmit: wallet == null || _amount.isZero || tooSmall
              ? null
              : () => _add(wallet),
        );
        // Leaving now would lose track of a payment that may go through.
        return PopScope(canPop: !_paying, child: page);
      },
    );
  }
}
