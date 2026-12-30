import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/widgets/avatars.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/utils/money.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Bottom sheet with a title and a scrolling list of rows.
Future<T?> showPicker<T>(
  BuildContext context, {
  required String title,
  required List<Widget> Function(BuildContext sheet) rows,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    Space.lg, 0, Space.lg, Space.sm),
                child: Text(title, style: sheet.type.heading),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: Space.lg),
                  children: rows(sheet),
                ),
              ),
            ],
          ),
        ),
      ),
    );

/// Supporting line for an account: the wallet shows its balance, while a bank
/// balance stays private until checked with the PIN.
String accountSubtitle(Account account) => account.isWallet
    ? '${formatMoney(account.balance)} available'
    : 'Bank account ${account.maskedNumber}';

/// Lets the user choose among their own accounts.
Future<Account?> pickAccount(
  BuildContext context, {
  required String title,
  required List<Account> accounts,
  Account? selected,
  bool offerLink = true,
}) async {
  var link = false;
  final chosen = await showPicker<Account>(
    context,
    title: title,
    rows: (sheet) => [
      for (final account in accounts)
        AppRow(
          leading: AccountTile(account),
          title: account.title,
          subtitle: accountSubtitle(account),
          selected: account.id == selected?.id,
          trailing: SelectedMark(selected: account.id == selected?.id),
          onTap: () => Navigator.pop(sheet, account),
        ),
      if (offerLink)
        AppRow(
          leading: const IconTile(Icons.add_rounded),
          title: 'Link a bank account',
          onTap: () {
            link = true;
            Navigator.pop(sheet);
          },
        ),
    ],
  );
  if (!link || !context.mounted) return chosen;
  final linked = await Navigator.pushNamed(context, AppRoutes.linkBank);
  return linked is Account
      ? WalletStore.instance.accountByIban(linked.iban)
      : null;
}

class SelectedMark extends StatelessWidget {
  const SelectedMark({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) => Icon(
        selected
            ? Icons.check_circle_rounded
            : Icons.radio_button_unchecked_rounded,
        color: selected
            ? context.colors.brandText
            : context.colors.inkMuted.withOpacity(0.5),
      );
}
