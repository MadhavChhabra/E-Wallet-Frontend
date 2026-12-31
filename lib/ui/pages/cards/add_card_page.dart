import 'package:flutter/material.dart';
import 'package:flutter_ewallet/models/saved_card.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/ui/widgets/saved_card_widget.dart';
import 'package:flutter_ewallet/utils/card_input.dart';
import 'package:flutter_ewallet/utils/test_cards.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Saves a card for adding money, showing it take shape as it is typed. Closes
/// with the new [SavedCard], for the page that asked for one.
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
  bool _saving = false;

  @override
  void dispose() {
    _number.dispose();
    _holder.dispose();
    _expiry.dispose();
    super.dispose();
  }

  String get _brand => SavedCard.brandFromNumber(_number.text);

  void _refreshPreview(String _) => setState(() {});

  void _fill(TestCard card) {
    final name = WalletStore.instance.user?.displayName.trim() ?? '';
    final year = (DateTime.now().year + 3) % 100;
    setState(() {
      _number.text = groupCardNumber(card.number);
      _holder.text = name.length < 3 ? 'Test User' : name;
      _expiry.text = '12/${year.toString().padLeft(2, '0')}';
    });
  }

  String? _numberError(String text) {
    if (!isValidCardNumber(text)) {
      return 'That card number isn\'t right. Check the digits.';
    }
    if (!isTestCardNumber(text)) {
      return 'Real cards don\'t work in test mode. Pick a test card above.';
    }
    final digits = digitsOnly(text);
    return WalletStore.instance.cards.any((c) => c.testCard?.number == digits)
        ? 'You\'ve already saved this card'
        : null;
  }

  Future<void> _save() async {
    if (_saving || !validateForm(_formKey)) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final saved = await WalletStore.instance.addCard(
        holder: _holder.text,
        number: _number.text,
        expiry: _expiry.text,
      );
      if (!mounted) return;
      showMessage(context, 'Card saved');
      Navigator.pop(context, saved);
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
        const SizedBox(height: Space.xl),
        Text(
          'Payments here are in test mode, so real cards won\'t work. '
          'Fill in a test card:',
          style: context.type.caption,
        ),
        const SizedBox(height: Space.sm),
        Row(
          children: [
            for (final (i, card) in testCards.indexed) ...[
              if (i > 0) const SizedBox(width: Space.sm),
              Expanded(
                child: SoftButton(card.brand,
                    onTap: _saving ? null : () => _fill(card)),
              ),
            ],
          ],
        ),
        const SizedBox(height: Space.xl),
        AppField(
          label: 'Card number',
          controller: _number,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.creditCardNumber],
          inputFormatters: [CardNumberFormatter()],
          onChanged: _refreshPreview,
          validator: (value) => _numberError(value ?? ''),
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
        AppField(
          label: 'Expiry',
          hint: 'MM/YY',
          controller: _expiry,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.creditCardExpirationDate],
          inputFormatters: [ExpiryFormatter()],
          onChanged: _refreshPreview,
          onSubmitted: (_) => _save(),
          validator: (value) => expiryError(value ?? '', DateTime.now()),
        ),
        const SizedBox(height: Space.lg),
        Text(
          'We only keep the last four digits. Razorpay asks for the CVV each '
          'time you pay.',
          style: context.type.caption,
        ),
      ],
    );
  }
}
