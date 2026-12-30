import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/models/saved_card.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/ui/widgets/saved_card_widget.dart';
import 'package:flutter_ewallet/utils/card_input.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Saves a card for adding money, showing it take shape as it is typed.
class AddCardPage extends StatefulWidget {
  const AddCardPage({super.key});

  @override
  State<AddCardPage> createState() => _AddCardPageState();
}

class _AddCardPageState extends State<AddCardPage> {
  final _formKey = GlobalKey<FormState>();
  final _number = TextEditingController();
  final _holder = TextEditingController();
  final _expiry = TextEditingController();
  final _cvv = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _number.dispose();
    _holder.dispose();
    _expiry.dispose();
    _cvv.dispose();
    super.dispose();
  }

  String get _brand => SavedCard.brandFromNumber(_number.text);

  int get _cvvLength => _brand == 'Amex' ? 4 : 3;

  void _refreshPreview(String _) => setState(() {});

  void _fillTestCard() {
    final name = WalletStore.instance.user?.displayName.trim() ?? '';
    final year = (DateTime.now().year + 3) % 100;
    setState(() {
      _number.text = groupCardNumber('4111111111111111');
      _holder.text = name.length < 3 ? 'Test User' : name;
      _expiry.text = '12/${year.toString().padLeft(2, '0')}';
      _cvv.text = '123';
    });
  }

  Future<void> _save() async {
    if (_saving || !validateForm(_formKey)) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await WalletStore.instance.addCard(
        holder: _holder.text,
        number: _number.text,
        expiry: _expiry.text,
        cvv: _cvv.text,
      );
      if (!mounted) return;
      showMessage(context, 'Card saved');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final digits = digitsOnly(_number.text);
    final holder = _holder.text.trim();

    return FormPage(
      title: 'Add a card',
      formKey: _formKey,
      action: AppButton(
        label: 'Save card',
        loading: _saving,
        onPressed: _save,
      ),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: SavedCardView(
              brand: _brand,
              holder: holder.isEmpty ? 'Your name' : holder,
              last4: digits.length < 4
                  ? '••••'
                  : digits.substring(digits.length - 4),
              expiry: _expiry.text.isEmpty ? 'MM/YY' : _expiry.text,
              preview: true,
            ),
          ),
        ),
        const SizedBox(height: Space.xxl),
        AppField(
          label: 'Card number',
          controller: _number,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.creditCardNumber],
          inputFormatters: [CardNumberFormatter()],
          onChanged: _refreshPreview,
          validator: (value) => isValidCardNumber(value ?? '')
              ? null
              : 'That card number isn’t right. Check the digits.',
        ),
        const SizedBox(height: Space.lg),
        AppField(
          label: 'Name on card',
          controller: _holder,
          keyboardType: TextInputType.name,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.creditCardName],
          onChanged: _refreshPreview,
          validator: (value) => (value?.trim().length ?? 0) < 3
              ? 'Enter the name on the card'
              : null,
        ),
        const SizedBox(height: Space.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppField(
                label: 'Expiry',
                hint: 'MM/YY',
                controller: _expiry,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.creditCardExpirationDate],
                inputFormatters: [ExpiryFormatter()],
                onChanged: _refreshPreview,
                validator: (value) => expiryError(value ?? '', DateTime.now()),
              ),
            ),
            const SizedBox(width: Space.md),
            Expanded(
              child: AppField(
                label: 'CVV',
                controller: _cvv,
                obscure: true,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                onSubmitted: (_) => _save(),
                validator: (value) => value?.length == _cvvLength
                    ? null
                    : 'Enter $_cvvLength digits',
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.lg),
        Text(
          'We only keep the last four digits. Razorpay asks for the rest when '
          'you add money.',
          style: context.type.caption,
        ),
        const SizedBox(height: Space.sm),
        Center(
          child: TextButton(
            onPressed: _saving ? null : _fillTestCard,
            child: const Text('Fill in a test card'),
          ),
        ),
      ],
    );
  }
}
