import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/activity/activity_tab.dart';
import 'package:flutter_ewallet/ui/pages/shell/accounts_tab.dart';
import 'package:flutter_ewallet/ui/pages/shell/home_tab.dart';
import 'package:flutter_ewallet/ui/pages/shell/insights_tab.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/theme.dart';

enum ShellTab { home, activity, insights, accounts }

/// The signed-in frame: four tabs around one button that scans to pay.
class AppShell extends StatefulWidget {
  const AppShell({super.key, this.initialTab = ShellTab.home});

  final ShellTab initialTab;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  late ShellTab _tab = widget.initialTab;

  /// Tabs are built when first opened, then kept so they hold their place.
  late final Set<ShellTab> _opened = {_tab};
  DateTime _refreshedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => WalletStore.instance.refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Someone may have sent money while the app was in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final now = DateTime.now();
    if (state == AppLifecycleState.resumed &&
        now.difference(_refreshedAt) > const Duration(seconds: 30)) {
      _refreshedAt = now;
      WalletStore.instance.refresh();
    }
  }

  void _open(ShellTab tab) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      _opened.add(tab);
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tab == ShellTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _open(ShellTab.home);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _tab.index,
          children: [
            for (final tab in ShellTab.values)
              if (!_opened.contains(tab))
                const SizedBox.shrink()
              else
                // Hidden tabs stop animating and leave the focus order.
                TickerMode(
                  enabled: tab == _tab,
                  child: switch (tab) {
                    ShellTab.home => HomeTab(onOpenTab: _open),
                    ShellTab.activity => const ActivityTab(),
                    ShellTab.insights => const InsightsTab(),
                    ShellTab.accounts => const AccountsTab(),
                  },
                ),
          ],
        ),
        bottomNavigationBar: _NavBar(current: _tab, onSelect: _open),
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.current, required this.onSelect});

  final ShellTab current;
  final ValueChanged<ShellTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget item(ShellTab tab, String label, IconData icon, IconData active) =>
        Expanded(
          child: _NavItem(
            label: label,
            icon: tab == current ? active : icon,
            selected: tab == current,
            onTap: () => onSelect(tab),
          ),
        );

    return Material(
      color: c.surface,
      child: DecoratedBox(
        decoration:
            BoxDecoration(border: Border(top: BorderSide(color: c.line))),
        child: SafeArea(
          top: false,
          child: ContentWidth(
            hugHeight: true,
            child: SizedBox(
              height: 72,
              child: Row(
                children: [
                  item(ShellTab.home, 'Home', Icons.home_outlined,
                      Icons.home_rounded),
                  item(ShellTab.activity, 'Activity',
                      Icons.receipt_long_outlined, Icons.receipt_long_rounded),
                  const Expanded(child: Center(child: _ScanButton())),
                  item(ShellTab.insights, 'Insights',
                      Icons.insert_chart_outlined, Icons.insert_chart_rounded),
                  item(
                      ShellTab.accounts,
                      'Accounts',
                      Icons.account_balance_wallet_outlined,
                      Icons.account_balance_wallet_rounded),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = selected ? c.brandText : c.inkMuted;
    return Semantics(
      selected: selected,
      button: true,
      child: InkResponse(
        onTap: onTap,
        radius: 40,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 25, color: color),
            const SizedBox(height: 3),
            // The bar has a fixed height, so its labels grow only a little.
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: context.type.caption.copyWith(
                  fontSize: 11.5,
                  height: 1.2,
                  color: color,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The logo's discs as a button: indigo in front, sky and pink either side.
class _ScanButton extends StatelessWidget {
  const _ScanButton();

  static const double _size = 52;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget disc(Color color, double dx) => Transform.translate(
          offset: Offset(dx, 0),
          child: Container(
            width: _size - 6,
            height: _size - 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        );

    return Tooltip(
      message: 'Scan to pay',
      child: Stack(
        alignment: Alignment.center,
        children: [
          disc(c.sky, -7),
          disc(c.pink, 7),
          Material(
            color: c.brand,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: Semantics(
              button: true,
              child: InkWell(
                onTap: () => Navigator.pushNamed(context, AppRoutes.scan),
                child: SizedBox.square(
                  dimension: _size,
                  child: Icon(Icons.qr_code_scanner_rounded, color: c.onBrand),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
