import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/models/txn.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/pay/payment_status_page.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/ui/widgets/transaction_tile.dart';
import 'package:flutter_ewallet/utils/dates.dart';
import 'package:flutter_ewallet/utils/iban.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// The receipt for one past payment, with a shortcut to pay that person again.
class TransactionPage extends StatelessWidget {
  const TransactionPage({super.key, required this.id});

  final int id;

  static const String _title = 'Payment details';

  @override
  Widget build(BuildContext context) {
    final store = WalletStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final txn = store.transactionById(id);
        if (txn != null) return _details(context, txn);
        return FormPage(
          title: _title,
          children: [
            switch (store.status) {
              LoadStatus.loading => AppCard.rows(
                  children: const [
                    SkeletonRow(),
                    SkeletonRow(),
                    SkeletonRow(),
                  ],
                ),
              LoadStatus.failed => ErrorState(
                  message:
                      store.error ?? 'Something went wrong. Please try again.',
                  onRetry: store.refresh,
                ),
              LoadStatus.ready => EmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: 'Payment not found',
                  message: 'It may be older than the activity loaded here.',
                  actionLabel: 'Go back',
                  onAction: () => Navigator.maybePop(context),
                ),
            },
          ],
        );
      },
    );
  }

  Widget _details(BuildContext context, Txn txn) {
    final t = context.type;
    final note = txn.note ?? '';
    final reference = txn.reference ?? '';
    // Deposits and withdrawals name the same account on both sides, so only
    // the side that says something true is listed.
    final deposit = txn.kind == TxnKind.added || txn.kind == TxnKind.opening;
    final withdrawal = txn.kind == TxnKind.withdrawn;

    return FormPage(
      title: _title,
      action: _sendButton(context, txn),
      children: [
        const SizedBox(height: Space.md),
        Center(child: TxnTile(txn, size: 64)),
        const SizedBox(height: Space.lg),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: TxnAmount(txn, style: t.balance),
        ),
        const SizedBox(height: Space.xs),
        Text(
          txn.title,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t.label,
        ),
        const SizedBox(height: Space.xs),
        Text('Completed', textAlign: TextAlign.center, style: t.caption),
        const SizedBox(height: Space.xxl),
        ReceiptCard(
          rows: [
            if (!deposit) ('From', txn.fromLabel),
            if (!withdrawal) ('To', txn.toLabel),
            if (note.isNotEmpty) ('Note', note),
            ('Date', formatDateTime(txn.at)),
          ],
          reference: reference.isEmpty ? null : reference,
        ),
      ],
    );
  }

  Widget? _sendButton(BuildContext context, Txn txn) {
    final iban = txn.personIban;
    if (iban == null || txn.personClosed) return null;
    final name = txn.person?.trim() ?? '';
    final label = txn.kind == TxnKind.sent
        ? 'Send again'
        : name.isEmpty || name == 'E-Wallet user'
            ? 'Send money'
            : 'Send to ${name.split(RegExp(r'\s+')).first}';
    return AppButton(
      label: label,
      onPressed: () => Navigator.pushNamed(
        context,
        AppRoutes.send,
        arguments: PaymentCode(iban: iban, name: txn.person),
      ),
    );
  }
}
