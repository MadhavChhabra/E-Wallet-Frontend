import 'package:flutter/material.dart';
import 'package:flutter_ewallet/utils/money.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// A balance or total. Shrinks to fit rather than wrapping or clipping, and
/// shows dots when [hidden].
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.amount, {
    super.key,
    this.style,
    this.hidden = false,
    this.alignment = Alignment.centerLeft,
  });

  final num amount;
  final TextStyle? style;
  final bool hidden;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final text = hidden ? '₹ ••••••' : formatMoney(amount);
    return Semantics(
      label: hidden ? 'Balance hidden' : text,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: AnimatedSwitcher(
          duration: Motion.of(context, Motion.base),
          switchInCurve: Motion.curve,
          layoutBuilder: (current, previous) => Stack(
            alignment: alignment,
            children: [...previous, if (current != null) current],
          ),
          child: Text(
            text,
            key: ValueKey(text),
            maxLines: 1,
            style: (style ?? context.type.balance).copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
