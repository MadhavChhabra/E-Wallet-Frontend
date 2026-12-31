import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/models/txn.dart';
import 'package:flutter_ewallet/services/pin_service.dart';
import 'package:flutter_ewallet/services/session.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/pin/pin_page.dart';
import 'package:flutter_ewallet/ui/pages/shell/app_shell.dart';
import 'package:flutter_ewallet/ui/widgets/avatars.dart';
import 'package:flutter_ewallet/ui/widgets/brand.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/ui/widgets/money_text.dart';
import 'package:flutter_ewallet/ui/widgets/transaction_tile.dart';
import 'package:flutter_ewallet/utils/iban.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// The wallet at a glance: its balance, what you can do with it, the people
/// you pay, and the latest activity.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.onOpenTab});

  final ValueChanged<ShellTab> onOpenTab;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  static const String _hiddenKey = 'hideBalance';

  bool _hidden = false;

  /// Assumed set until known, so the reminder never flashes up and away.
  bool _hasPin = true;

  @override
  void initState() {
    super.initState();
    _readPreferences();
  }

  Future<void> _readPreferences() async {
    final hidden = await Session.storage.read(key: _hiddenKey) == 'true';
    final hasPin = await PinService.instance.hasPin();
    if (!mounted) return;
    setState(() {
      _hidden = hidden;
      _hasPin = hasPin;
    });
  }

  void _toggleHidden() {
    setState(() => _hidden = !_hidden);
    Session.storage.write(key: _hiddenKey, value: '$_hidden');
  }

  /// Opens a page, then checks again for a PIN: any payment may create one.
  Future<void> _go(String route, {Object? arguments}) async {
    await Navigator.pushNamed(context, route, arguments: arguments);
    if (mounted) _readPreferences();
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
                  _greeting(context),
                  const SizedBox(height: Space.lg),
                  ...switch (store.status) {
                    LoadStatus.failed => [
                        ErrorState(
                          message: store.error ?? '',
                          onRetry: store.refresh,
                        ),
                      ],
                    LoadStatus.loading => _loading(context),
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

  Widget _greeting(BuildContext context) {
    final user = WalletStore.instance.user;
    final greeting =
        user == null || user.isDemo ? 'Hi there' : 'Hi, ${user.greetingName}';
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: 'Your profile',
            child: InkWell(
              onTap: () => _go(AppRoutes.profile),
              borderRadius: BorderRadius.circular(28),
              child: Row(
                children: [
                  ProfileAvatar(user),
                  const SizedBox(width: Space.md),
                  Flexible(
                    child: Text(
                      greeting,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.heading,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Help',
          icon: const Icon(Icons.help_outline_rounded),
          onPressed: () => _go(AppRoutes.help),
        ),
      ],
    );
  }

  List<Widget> _loading(BuildContext context) => [
        const _WalletCard.loading(),
        const SizedBox(height: Space.xl),
        _actions(enabled: false),
        const SizedBox(height: Space.xxl),
        const AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [SkeletonRow(), SkeletonRow(), SkeletonRow()],
          ),
        ),
      ];

  List<Widget> _ready(BuildContext context, WalletStore store) {
    final wallet = store.wallet;
    final people = store.recentPeople.take(8).toList();
    final latest = store.transactions.take(5).toList();
    final steps = _setupSteps(store);

    return [
      if (wallet != null)
        _WalletCard(
          wallet: wallet,
          hidden: _hidden,
          onToggle: _toggleHidden,
        ),
      const SizedBox(height: Space.xl),
      _actions(enabled: wallet != null),
      const SizedBox(height: Space.xl),
      if (steps.isNotEmpty) ...[
        const SectionHeader('Finish setting up'),
        const SizedBox(height: Space.xs),
        AppCard.rows(children: steps),
        const SizedBox(height: Space.xl),
      ],
      if (people.isNotEmpty) ...[
        const SectionHeader('Send again'),
        const SizedBox(height: Space.xs),
        _people(people),
        const SizedBox(height: Space.xl),
      ],
      SectionHeader(
        'Recent activity',
        onAction:
            latest.isEmpty ? null : () => widget.onOpenTab(ShellTab.activity),
      ),
      const SizedBox(height: Space.xs),
      if (latest.isEmpty)
        const AppCard(
          child: EmptyState(
            icon: Icons.receipt_long_rounded,
            title: 'Nothing here yet',
            message: 'Payments and money you add will show up here.',
          ),
        )
      else
        AppCard.rows(
          children: [
            for (final txn in latest) TransactionTile(txn, showDay: true),
          ],
        ),
    ];
  }

  Widget _actions({required bool enabled}) {
    Widget action(String label, IconData icon, String route) => Expanded(
          child: _Action(
            label: label,
            icon: icon,
            onTap: enabled ? () => _go(route) : null,
          ),
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        action('Add money', Icons.add_rounded, AppRoutes.addMoney),
        action('Send', Icons.north_east_rounded, AppRoutes.send),
        action('Receive', Icons.qr_code_rounded, AppRoutes.receive),
        action('To bank', Icons.account_balance_rounded, AppRoutes.toBank),
      ],
    );
  }

  /// What a new user still has to do. Each row goes once it is done.
  List<Widget> _setupSteps(WalletStore store) {
    final funded = (store.wallet?.balance ?? 0) > 0 ||
        store.transactions.any((txn) => txn.kind != TxnKind.opening);
    return [
      if (!_hasPin)
        AppRow(
          leading: const IconTile(Icons.lock_rounded),
          title: 'Create a payment PIN',
          subtitle: 'So only you can approve payments',
          onTap: () async {
            await setUpPin(context);
            if (mounted) _readPreferences();
          },
        ),
      if (!funded)
        AppRow(
          leading: const IconTile(Icons.add_card_rounded),
          title: 'Add money to your wallet',
          subtitle: 'By UPI, card or net banking',
          onTap: () => _go(AppRoutes.addMoney),
        ),
      if (store.banks.isEmpty)
        AppRow(
          leading: const IconTile(Icons.account_balance_rounded),
          title: 'Link a bank account',
          subtitle: 'To move money in and out of your wallet',
          onTap: () => _go(AppRoutes.linkBank),
        ),
    ];
  }

  Widget _people(List<Payee> people) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        // Runs on to the screen edges, so it's clear there is more to see.
        clipBehavior: Clip.none,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final payee in people)
              _Person(
                payee,
                onTap: () => _go(
                  AppRoutes.send,
                  arguments: PaymentCode(iban: payee.iban, name: payee.name),
                ),
              ),
          ],
        ),
      );
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required Account this.wallet,
    required this.hidden,
    required VoidCallback this.onToggle,
  });

  const _WalletCard.loading()
      : wallet = null,
        hidden = true,
        onToggle = null;

  final Account? wallet;
  final bool hidden;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.type;
    final wallet = this.wallet;
    final soft = t.body.copyWith(color: c.onHeroMuted);
    final placeholder = c.onBrand.withOpacity(0.22);

    return ClipRRect(
      borderRadius: BorderRadius.circular(Corner.card),
      child: Material(
        color: c.hero,
        child: Stack(
          children: [
            const Positioned.fill(child: HeroDiscs()),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  Space.xl, Space.md, Space.xl, Space.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(child: Text('Wallet balance', style: soft)),
                      IconButton(
                        tooltip: hidden ? 'Show balance' : 'Hide balance',
                        onPressed: onToggle,
                        color: c.onHeroMuted,
                        iconSize: 20,
                        icon: Icon(hidden
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded),
                      ),
                    ],
                  ),
                  FractionallySizedBox(
                    widthFactor: 0.78,
                    alignment: Alignment.centerLeft,
                    child: wallet == null
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Skeleton(
                                  width: 160, height: 29, color: placeholder),
                            ),
                          )
                        : MoneyText(
                            wallet.balance,
                            hidden: hidden,
                            style: t.balance
                                .copyWith(color: c.onBrand, fontSize: 36),
                          ),
                  ),
                  const SizedBox(height: Space.md),
                  if (wallet == null)
                    const SizedBox(height: 44)
                  else
                    _CopyNumber(wallet, style: soft),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The wallet's own account number, for giving to someone who wants to pay.
class _CopyNumber extends StatelessWidget {
  const _CopyNumber(this.wallet, {required this.style});

  final Account wallet;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Copy account number ending ${wallet.last4}',
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: wallet.iban));
            if (context.mounted) {
              showMessage(context, 'Account number copied');
            }
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      'Account ${wallet.maskedNumber}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                  Icon(Icons.copy_rounded, size: 16, color: style.color),
                ],
              ),
            ),
          ),
        ),
      );
}

class _Action extends StatelessWidget {
  const _Action({required this.label, required this.icon, this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Corner.control),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.xs),
          child: Column(
            children: [
              IconTile(icon,
                  size: 54, background: c.brand, foreground: c.onBrand),
              const SizedBox(height: Space.sm),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: context.type.caption
                      .copyWith(color: c.ink, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Person extends StatelessWidget {
  const _Person(this.payee, {required this.onTap});

  final Payee payee;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Send to ${payee.name}',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Corner.control),
          child: Container(
            width: 76,
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: ExcludeSemantics(
              child: Column(
                children: [
                  PersonAvatar(payee.name, size: 52),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.xs),
                    child: Text(
                      payee.name.split(' ').first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.caption
                          .copyWith(color: context.colors.ink),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
