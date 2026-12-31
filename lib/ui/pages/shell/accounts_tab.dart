import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/cards/card_deck.dart';
import 'package:flutter_ewallet/ui/pages/pin/pin_page.dart';
import 'package:flutter_ewallet/ui/widgets/avatars.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/ui/widgets/picker_sheet.dart';
import 'package:flutter_ewallet/utils/iban.dart';
import 'package:flutter_ewallet/utils/money.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Where the user's money lives: the wallet, their bank accounts, and the
/// cards they use to top the wallet up.
class AccountsTab extends StatefulWidget {
  const AccountsTab({super.key});

  @override
  State<AccountsTab> createState() => _AccountsTabState();
}

class _AccountsTabState extends State<AccountsTab> {
  /// How long a checked bank balance stays on screen.
  static const Duration _revealFor = Duration(seconds: 30);

  final Map<int, Timer> _revealed = {};

  @override
  void dispose() {
    for (final timer in _revealed.values) {
      timer.cancel();
    }
    super.dispose();
  }

  Future<void> _checkBalance(Account bank) async {
    final ok = await requirePin(
      context,
      reason: 'Check your ${bank.title} balance',
    );
    if (!ok || !mounted) return;
    setState(() {
      _revealed[bank.id]?.cancel();
      _revealed[bank.id] = Timer(_revealFor, () {
        if (mounted) setState(() => _revealed.remove(bank.id));
      });
    });
  }

  Future<void> _refresh() async {
    final store = WalletStore.instance;
    await store.refresh();
    if (mounted && store.error != null) {
      showMessage(context, store.error!, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ContentWidth(
        child: ListenableBuilder(
          listenable: WalletStore.instance,
          builder: (context, _) {
            final store = WalletStore.instance;
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                    Space.gutter, Space.md, Space.gutter, Space.xxl),
                children: [
                  Semantics(
                    header: true,
                    child: Text('Accounts', style: context.type.title),
                  ),
                  const SizedBox(height: Space.lg),
                  ...switch (store.status) {
                    LoadStatus.loading => const [
                        AppCard(padding: EdgeInsets.zero, child: SkeletonRow()),
                        SizedBox(height: Space.xxl),
                        AppCard(
                          padding: EdgeInsets.zero,
                          child:
                              Column(children: [SkeletonRow(), SkeletonRow()]),
                        ),
                      ],
                    LoadStatus.failed => [
                        ErrorState(
                          message: store.error ?? '',
                          onRetry: store.refresh,
                        ),
                      ],
                    LoadStatus.ready => _ready(context, store),
                  },
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _ready(BuildContext context, WalletStore store) {
    final wallet = store.wallet;
    final banks = store.banks;
    final cards = store.cards;

    return [
      if (wallet != null)
        AppCard.rows(
          children: [
            AppRow(
              leading: AccountTile(wallet),
              title: 'Wallet',
              subtitle: 'Ready to spend and send',
              trailing:
                  Text(formatMoney(wallet.balance), style: context.type.figure),
              onTap: () => _showAccount(wallet),
            ),
          ],
        ),
      const SizedBox(height: Space.xl),
      SectionHeader(
        'Bank accounts',
        actionLabel: 'Link a bank',
        onAction: banks.isEmpty ? null : _linkBank,
      ),
      _explain(
          context,
          'Kept separate from your wallet. Move money in or out '
          'whenever you like.'),
      if (banks.isEmpty)
        AppCard.rows(
          children: [
            AppRow(
              leading: const IconTile(Icons.add_rounded),
              title: 'Link a bank account',
              subtitle: 'Choose your bank to get started',
              onTap: _linkBank,
            ),
          ],
        )
      else
        AppCard.rows(children: [for (final bank in banks) _bankRow(bank)]),
      const SizedBox(height: Space.xl),
      SectionHeader(
        'Saved cards',
        actionLabel: 'Add a card',
        onAction: cards.isEmpty ? null : _addCard,
      ),
      _explain(context, 'For adding money to your wallet in fewer taps.'),
      if (cards.isEmpty)
        AppCard.rows(
          children: [
            AppRow(
              leading: const IconTile(Icons.add_rounded),
              title: 'Add a card',
              subtitle: 'Debit or credit',
              onTap: _addCard,
            ),
          ],
        )
      else
        CardDeck(cards: cards),
    ];
  }

  void _linkBank() => Navigator.pushNamed(context, AppRoutes.linkBank);

  void _addCard() => Navigator.pushNamed(context, AppRoutes.addCard);

  Widget _explain(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(bottom: Space.md),
        child: Text(text, style: context.type.caption),
      );

  Widget _bankRow(Account bank) => LayoutBuilder(
        builder: (context, box) {
          // On a narrow phone, or with large text, the full label would leave
          // no room for the bank's name.
          final needed = MediaQuery.textScalerOf(context).scale(310);
          return _bankTile(context, bank, short: box.maxWidth < needed);
        },
      );

  Widget _bankTile(BuildContext context, Account bank, {required bool short}) {
    final shown = _revealed.containsKey(bank.id);
    return AppRow(
      leading: AccountTile(bank),
      title: bank.title,
      subtitle: bank.maskedNumber,
      trailing: AnimatedSwitcher(
        duration: Motion.of(context, Motion.base),
        child: shown
            // As tall as the button it replaces, so the row doesn't jump.
            ? SizedBox(
                key: const ValueKey('balance'),
                height: 48,
                child: Center(
                  widthFactor: 1,
                  child: Text(formatMoney(bank.balance),
                      style: context.type.figure),
                ),
              )
            : TextButton(
                key: const ValueKey('check'),
                onPressed: () => _checkBalance(bank),
                child: Text(
                  short ? 'Balance' : 'Check balance',
                  semanticsLabel: 'Check balance',
                ),
              ),
      ),
      onTap: () => _showAccount(bank),
    );
  }

  Future<void> _showAccount(Account account) async {
    final navigator = Navigator.of(context);
    final messageContext = context;
    await showPicker<void>(
      context,
      title: account.title,
      rows: (sheet) {
        void go(String route) {
          Navigator.pop(sheet);
          navigator.pushNamed(route,
              arguments: account.isWallet ? null : account);
        }

        return [
          AppRow(
            title: 'Account number',
            subtitle: groupIban(account.iban),
            trailing: Icon(Icons.copy_rounded,
                size: 20, color: context.colors.brandText),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: account.iban));
              if (sheet.mounted) Navigator.pop(sheet);
              if (messageContext.mounted) {
                showMessage(messageContext, 'Account number copied');
              }
            },
          ),
          AppRow(
            leading: const IconTile(Icons.add_rounded),
            title: account.isWallet
                ? 'Add money'
                : 'Add money from here to your wallet',
            onTap: () => go(AppRoutes.addMoney),
          ),
          AppRow(
            leading: const IconTile(Icons.account_balance_rounded),
            title: account.isWallet
                ? 'Move money to a bank'
                : 'Move money here from your wallet',
            onTap: () => go(AppRoutes.toBank),
          ),
          AppRow(
            leading: const IconTile(Icons.qr_code_rounded),
            title: 'Receive money here',
            onTap: () => go(AppRoutes.receive),
          ),
        ];
      },
    );
  }
}
