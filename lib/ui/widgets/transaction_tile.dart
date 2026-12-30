import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/models/txn.dart';
import 'package:flutter_ewallet/ui/widgets/avatars.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/utils/dates.dart';
import 'package:flutter_ewallet/utils/money.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Leading picture for a transaction: the person, or an icon for the kind.
class TxnTile extends StatelessWidget {
  const TxnTile(this.txn, {super.key, this.size = 44});

  final Txn txn;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final icon = switch (txn.kind) {
      TxnKind.sent || TxnKind.received => null,
      TxnKind.opening || TxnKind.added => Icons.add_rounded,
      TxnKind.withdrawn => Icons.remove_rounded,
      TxnKind.walletToBank ||
      TxnKind.bankToWallet ||
      TxnKind.betweenBanks =>
        Icons.swap_horiz_rounded,
    };
    if (icon == null) return PersonAvatar(txn.person ?? '', size: size);
    return IconTile(
      icon,
      size: size,
      background: txn.isIn ? c.positiveSoft : c.surfaceAlt,
      foreground: txn.isIn ? c.positive : c.ink,
    );
  }
}

/// The amount with its direction: green plus for money in, minus for money
/// out, and no sign when it only moved between the user's own accounts.
class TxnAmount extends StatelessWidget {
  const TxnAmount(this.txn, {super.key, this.style});

  final Txn txn;
  final TextStyle? style;

  static String textFor(Txn txn) {
    final sign = txn.isIn ? '+' : (txn.isOut ? '−' : '');
    return '$sign${formatMoney(txn.amount)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color =
        txn.isIn ? c.positive : (txn.isOut ? c.ink : c.inkMuted);
    return Text(
      textFor(txn),
      maxLines: 1,
      style: (style ?? context.type.figure).copyWith(color: color),
    );
  }
}

class TransactionTile extends StatelessWidget {
  const TransactionTile(this.txn, {super.key, this.showDay = false});

  final Txn txn;

  /// Adds the day, for lists that aren't already grouped by it.
  final bool showDay;

  @override
  Widget build(BuildContext context) {
    final when = showDay ? formatDay(txn.at) : formatTime(txn.at);
    return AppRow(
      leading: TxnTile(txn),
      title: txn.title,
      subtitle: '${txn.summary} · $when',
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 130),
        child: FittedBox(fit: BoxFit.scaleDown, child: TxnAmount(txn)),
      ),
      onTap: () => Navigator.pushNamed(context, AppRoutes.transaction,
          arguments: txn.id),
    );
  }
}
