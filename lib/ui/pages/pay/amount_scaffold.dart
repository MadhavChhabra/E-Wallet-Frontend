import 'package:flutter/material.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/keypad.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/money.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// The one layout for typing an amount: who it is for, the amount, what pays
/// for it, the keypad, and the button. Everything is on screen at once on any
/// phone; the keypad gives up height first and nothing scrolls.
class AmountScaffold extends StatelessWidget {
  const AmountScaffold({
    super.key,
    required this.title,
    required this.recipient,
    required this.source,
    required this.amount,
    required this.onEdit,
    required this.actionLabel,
    required this.onSubmit,
    this.helper,
    this.error,
    this.quickAmounts = const [],
    this.accessory,
  });

  final String title;

  /// Who or what receives the money.
  final Widget recipient;

  /// What pays for it.
  final Widget source;
  final AmountInput amount;

  /// Called with the change to make, not the result. Two quick presses can
  /// arrive before a redraw, and [amount] would be out of date for the second.
  final void Function(AmountInput Function(AmountInput) edit) onEdit;
  final String actionLabel;

  /// Null while the amount can't be submitted.
  final VoidCallback? onSubmit;

  /// Line under the amount. [error] replaces it when set.
  final String? helper;
  final String? error;

  /// Round sums that add to the amount.
  final List<int> quickAmounts;

  /// Small extra control under the amount, such as "Add a note".
  final Widget? accessory;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      // The keypad is ours, so the system keyboard never resizes this page.
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        top: false,
        child: ContentWidth(
          child: LayoutBuilder(
            builder: (context, box) => Column(
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: Space.gutter),
                  child: recipient,
                ),
                Expanded(child: _amountBlock(context, box.maxWidth)),
                if (quickAmounts.isNotEmpty && box.maxHeight >= 480)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        Space.gutter, 0, Space.gutter, Space.md),
                    child: _quickChips(context),
                  ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: Space.gutter),
                  child: source,
                ),
                const SizedBox(height: Space.xs),
                SizedBox(
                  height: Keypad.heightFor(box.maxHeight),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: Space.xxl),
                    child: Keypad(
                      decimal: true,
                      onKey: (key) => onEdit((amount) => amount.press(key)),
                      onEnter: onSubmit,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      Space.gutter, Space.xs, Space.gutter, Space.lg),
                  child: AppButton(label: actionLabel, onPressed: onSubmit),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _amountBlock(BuildContext context, double width) {
    final c = context.colors;
    final t = context.type;
    final color = error != null
        ? c.danger
        : (amount.text.isEmpty ? c.inkMuted : c.ink);

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: 'Amount',
                value: '${amount.display} rupees',
                liveRegion: true,
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AnimatedDefaultTextStyle(
                    duration: Motion.of(context, Motion.fast),
                    style: t.amount.copyWith(color: color),
                    child: Text('₹${amount.display}', maxLines: 1),
                  ),
                ),
              ),
              Text(
                error ?? helper ?? ' ',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.caption.copyWith(
                  fontSize: 13.5,
                  color: error != null ? c.danger : c.inkMuted,
                ),
              ),
              if (accessory != null) accessory!,
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickChips(BuildContext context) {
    return Row(
      children: [
        for (final (i, value) in quickAmounts.indexed) ...[
          if (i > 0) const SizedBox(width: Space.sm),
          Expanded(
            child: Material(
              color: context.colors.brandSoft,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                canRequestFocus: false,
                onTap: () => onEdit((amount) => amount.plus(value)),
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: Space.xs),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '+${formatMoney(value)}',
                      style: context.type.labelStrong.copyWith(
                        fontSize: 14,
                        color: context.colors.brandText,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Surface row on an amount page showing one side of the payment. Tappable
/// when there is something to choose.
class PartyRow extends StatelessWidget {
  const PartyRow({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: EdgeInsets.zero,
        child: AppRow(
          leading: leading,
          title: title,
          subtitle: subtitle,
          padding: const EdgeInsets.symmetric(
              horizontal: Space.md, vertical: Space.sm),
          onTap: onTap,
          trailing: onTap == null
              ? null
              : Icon(Icons.unfold_more_rounded,
                  size: 20, color: context.colors.inkMuted),
        ),
      );
}
