import 'package:flutter/material.dart';
import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/pay/amount_scaffold.dart';
import 'package:flutter_ewallet/ui/pages/pay/payment_status_page.dart';
import 'package:flutter_ewallet/ui/pages/pin/pin_page.dart';
import 'package:flutter_ewallet/ui/widgets/avatars.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/picker_sheet.dart';
import 'package:flutter_ewallet/utils/idempotency.dart';
import 'package:flutter_ewallet/utils/money.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Second step of sending: how much, and from which account.
class SendAmountPage extends StatefulWidget {
  const SendAmountPage({
    super.key,
    required this.iban,
    this.name,
    this.verified = false,
  });

  final String iban;
  final String? name;

  /// False when [name] came from a QR code, which anyone can write.
  final bool verified;

  @override
  State<SendAmountPage> createState() => _SendAmountPageState();
}

class _SendAmountPageState extends State<SendAmountPage> {
  AmountInput _amount = const AmountInput();
  String _note = '';
  String? _fromIban;
  final PaymentKey _key = PaymentKey();

  String get _last4 => widget.iban.substring(widget.iban.length - 4);

  String get _recipient => widget.name ?? 'account •••• $_last4';

  Account? get _from =>
      WalletStore.instance.accountByIban(_fromIban) ??
      WalletStore.instance.wallet;

  Future<void> _chooseSource() async {
    final store = WalletStore.instance;
    final chosen = await pickAccount(
      context,
      title: 'Pay from',
      accounts: store.accounts,
      selected: _from,
    );
    if (chosen != null && mounted) setState(() => _fromIban = chosen.iban);
  }

  Future<void> _editNote() async {
    final note = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _NoteSheet(initial: _note),
    );
    if (note != null && mounted) setState(() => _note = note);
  }

  Future<void> _pay(Account from) async {
    final amount = _amount.value;
    final note = _note;
    final approved = await requirePin(
      context,
      reason: 'Send ${formatMoney(amount)} to $_recipient',
    );
    if (!approved || !mounted) return;

    final key = _key.keyFor('${from.iban}|$amount|$note');
    await PaymentStatusPage.open(
      context,
      PaymentJob(
        amount: amount,
        from: from.title,
        to: widget.name == null
            ? groupedLast4
            : '${widget.name}\n$groupedLast4',
        note: note,
        workingLabel: 'Sending to $_recipient',
        doneLabel: 'Sent to $_recipient',
        run: () => WalletStore.instance.transfer(
          from: from,
          toIban: widget.iban,
          amount: amount,
          note: note,
          idempotencyKey: key,
        ),
      ),
    );
  }

  String get groupedLast4 => 'Account •••• $_last4';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: WalletStore.instance,
      builder: (context, _) {
        final from = _from;
        final name = widget.name;
        final short = from != null &&
            from.isWallet &&
            _amount.value > from.balance;

        return AmountScaffold(
          title: 'Send money',
          recipient: PartyRow(
            leading: name == null
                ? const IconTile(Icons.person_rounded)
                : PersonAvatar(name),
            title: name ?? 'E-Wallet account',
            subtitle: name == null || widget.verified
                ? groupedLast4
                : '$groupedLast4 · name from the code',
          ),
          amount: _amount,
          onEdit: (edit) => setState(() => _amount = edit(_amount)),
          error: short
              ? 'You have ${formatMoney(from.balance)} in your wallet'
              : null,
          accessory: TextButton.icon(
            onPressed: _editNote,
            icon: Icon(
              _note.isEmpty ? Icons.add_rounded : Icons.edit_rounded,
              size: 18,
            ),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: Text(
                _note.isEmpty ? 'Add a note' : _note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          source: from == null
              ? const SizedBox.shrink()
              : PartyRow(
                  leading: AccountTile(from),
                  title: 'Pay from ${from.title}',
                  subtitle: accountSubtitle(from),
                  onTap: _chooseSource,
                ),
          actionLabel:
              _amount.isZero ? 'Send' : 'Send ${formatMoney(_amount.value)}',
          onSubmit: from == null || _amount.isZero || short
              ? null
              : () => _pay(from),
        );
      },
    );
  }
}

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.initial});

  final String initial;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final TextEditingController _text =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() => Navigator.pop(context, _text.text.trim());

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
          Space.gutter,
          0,
          Space.gutter,
          Space.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppField(
                label: 'Note',
                hint: 'Dinner on Friday',
                helper: 'They’ll see this next to the payment.',
                controller: _text,
                autofocus: true,
                maxLength: 50,
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: Space.lg),
              AppButton(label: 'Save note', onPressed: _save),
            ],
          ),
        ),
      );
}
