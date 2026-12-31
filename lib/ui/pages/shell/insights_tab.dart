import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/widgets/avatars.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/ui/widgets/money_text.dart';
import 'package:flutter_ewallet/utils/iban.dart';
import 'package:flutter_ewallet/utils/insights.dart';
import 'package:flutter_ewallet/utils/money.dart';
import 'package:flutter_ewallet/utils/theme.dart';
import 'package:intl/intl.dart';

/// Where the money goes: in and out by month, and who gets paid the most.
class InsightsTab extends StatefulWidget {
  const InsightsTab({super.key});

  @override
  State<InsightsTab> createState() => _InsightsTabState();
}

class _InsightsTabState extends State<InsightsTab> {
  static const int _months = 6;

  /// Column shown in detail; the current month until one is tapped.
  int _selected = _months - 1;
  bool _complete = true;
  LoadStatus _seen = WalletStore.instance.status;

  DateTime get _since {
    final now = DateTime.now();
    return DateTime(now.year, now.month - _months + 1);
  }

  @override
  void initState() {
    super.initState();
    WalletStore.instance.addListener(_onStore);
    _loadHistory();
  }

  @override
  void dispose() {
    WalletStore.instance.removeListener(_onStore);
    super.dispose();
  }

  /// Older months can only be asked for once the first page is in.
  void _onStore() {
    final status = WalletStore.instance.status;
    final arrived = status == LoadStatus.ready && _seen != status;
    _seen = status;
    if (arrived) _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      await WalletStore.instance.loadTransactionsSince(_since);
      if (mounted) setState(() => _complete = true);
    } catch (_) {
      if (mounted) setState(() => _complete = false);
    }
  }

  Future<void> _refresh() async {
    await WalletStore.instance.refresh();
    await _loadHistory();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ContentWidth(
        child: ListenableBuilder(
          listenable: WalletStore.instance,
          builder: (context, _) => RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                  Space.gutter, Space.md, Space.gutter, Space.xxl),
              children: [
                Semantics(
                  header: true,
                  child: Text('Insights', style: context.type.title),
                ),
                const SizedBox(height: Space.lg),
                ..._content(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context) {
    final store = WalletStore.instance;
    switch (store.status) {
      case LoadStatus.loading:
        return const [
          AppCard(child: Skeleton(height: 260, radius: 14)),
          SizedBox(height: Space.xl),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [SkeletonRow(), SkeletonRow()]),
          ),
        ];
      case LoadStatus.failed:
        return [
          ErrorState(message: store.error ?? '', onRetry: store.refresh),
        ];
      case LoadStatus.ready:
        break;
    }

    final totals =
        monthlyTotals(store.transactions, now: DateTime.now(), months: _months);
    if (totals.every((m) => m.moneyIn == 0 && m.moneyOut == 0)) {
      return [
        AppCard(
          child: EmptyState(
            icon: Icons.insights_rounded,
            title: 'Nothing to show yet',
            message: 'Once you add or send money, you\'ll see what came in and '
                'went out each month.',
            actionLabel: 'Add money',
            onAction: () => Navigator.pushNamed(context, AppRoutes.addMoney),
          ),
        ),
      ];
    }

    final people = topPeople(store.transactions, since: _since);
    return [
      AppCard(child: _overview(context, totals)),
      const SizedBox(height: Space.sm),
      Text(
        _complete
            ? 'Moves between your own accounts aren\'t counted.'
            : 'Some older payments couldn\'t be loaded, so earlier months may '
                'be too low. Pull down to try again.',
        style: context.type.caption,
      ),
      const SizedBox(height: Space.xl),
      const SectionHeader('Who you pay most'),
      const SizedBox(height: Space.xs),
      if (people.isEmpty)
        AppCard.rows(
          children: [
            AppRow(
              leading: const IconTile(Icons.north_east_rounded),
              title: 'Send your first payment',
              subtitle: 'People you pay will be ranked here',
              onTap: () => Navigator.pushNamed(context, AppRoutes.send),
            ),
          ],
        )
      else
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: Space.xs),
          child: Column(
            children: [
              for (final person in people)
                _PersonRow(person, share: person.total / people.first.total),
            ],
          ),
        ),
    ];
  }

  Widget _overview(BuildContext context, List<MonthTotal> totals) {
    final c = context.colors;
    final month = totals[_selected];
    final name = DateFormat('MMMM yyyy').format(month.month);
    final before = _selected == 0 ? null : totals[_selected - 1];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: context.type.heading),
        const SizedBox(height: Space.md),
        Row(
          children: [
            Expanded(
              child: _Figure('Money in', month.moneyIn, color: c.chartIn),
            ),
            const SizedBox(width: Space.lg),
            Expanded(
              child: _Figure('Money out', month.moneyOut, color: c.chartOut),
            ),
          ],
        ),
        const SizedBox(height: Space.xl),
        _MonthChart(
          totals: totals,
          selected: _selected,
          onSelect: (index) => setState(() => _selected = index),
        ),
        if (before != null && before.moneyOut > 0) ...[
          const SizedBox(height: Space.lg),
          Text(_comparison(month, before), style: context.type.body),
        ],
      ],
    );
  }

  String _comparison(MonthTotal month, MonthTotal before) {
    final last = DateFormat('MMMM').format(before.month);
    final change = month.moneyOut - before.moneyOut;
    if (change.abs() < 1) return 'You spent about the same as in $last.';
    return 'You spent ${formatMoney(change.abs())} '
        '${change > 0 ? 'more' : 'less'} than in $last.';
  }
}

/// Total with the colour key for its bars.
class _Figure extends StatelessWidget {
  const _Figure(this.label, this.amount, {required this.color});

  final String label;
  final double amount;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.caption,
                ),
              ),
            ],
          ),
          MoneyText(amount, style: context.type.title.copyWith(fontSize: 22)),
        ],
      );
}

class _MonthChart extends StatelessWidget {
  const _MonthChart({
    required this.totals,
    required this.selected,
    required this.onSelect,
  });

  final List<MonthTotal> totals;
  final int selected;
  final ValueChanged<int> onSelect;

  static const double _plotHeight = 148;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.type;
    final top = niceCeiling([
      for (final m in totals) ...[m.moneyIn, m.moneyOut]
    ].reduce((a, b) => a > b ? a : b));
    final axis = t.caption.copyWith(fontSize: 11, height: 1);

    return Column(
      children: [
        SizedBox(
          height: _plotHeight,
          child: Row(
            children: [
              ExcludeSemantics(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(compactMoney(top), style: axis),
                    Text(compactMoney(top / 2), style: axis),
                    Text('₹0', style: axis),
                  ],
                ),
              ),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 5),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [Divider(), Divider(), Divider()],
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, month) in totals.indexed)
                            Expanded(child: _column(context, i, month, top)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        // Lines the names up with the columns above, past the axis labels.
        ExcludeSemantics(
          child: Row(
            children: [
              Visibility.maintain(
                visible: false,
                child: Column(
                  children: [
                    for (final value in [top, top / 2])
                      SizedBox(
                          height: 0,
                          child: Text(compactMoney(value), style: axis)),
                  ],
                ),
              ),
              const SizedBox(width: Space.sm),
              for (final (i, month) in totals.indexed)
                Expanded(
                  child: Text(
                    DateFormat('MMM').format(month.month),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: t.caption.copyWith(
                      color: i == selected ? c.ink : c.inkMuted,
                      fontWeight:
                          i == selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _column(
      BuildContext context, int index, MonthTotal month, double top) {
    final c = context.colors;
    final chosen = index == selected;
    return Semantics(
      button: true,
      selected: chosen,
      label: '${DateFormat('MMMM').format(month.month)}: '
          '${formatMoney(month.moneyIn)} in, '
          '${formatMoney(month.moneyOut)} out',
      excludeSemantics: true,
      onTap: () => onSelect(index),
      child: InkWell(
        onTap: () => onSelect(index),
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.fast),
          // Bars stand on the zero line, which sits 5 px above the bottom.
          padding: const EdgeInsets.fromLTRB(2, 5, 2, 5),
          decoration: BoxDecoration(
            color: chosen ? c.brand.withOpacity(0.10) : c.brand.withOpacity(0),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _Bar(month.moneyIn / top, color: c.chartIn),
              const SizedBox(width: 2),
              _Bar(month.moneyOut / top, color: c.chartOut),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.fraction, {required this.color});

  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) => Flexible(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: fraction),
          duration: Motion.of(context, Motion.slow),
          curve: Motion.curve,
          builder: (context, value, _) => FractionallySizedBox(
            heightFactor: value.clamp(0.0, 1.0),
            alignment: Alignment.bottomCenter,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 14),
              decoration: BoxDecoration(
                color: color,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ),
          ),
        ),
      );
}

class _PersonRow extends StatelessWidget {
  const _PersonRow(this.person, {required this.share});

  final PersonTotal person;

  /// Compared with the person paid the most.
  final double share;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.type;
    final payments =
        person.count == 1 ? '1 payment' : '${person.count} payments';
    return InkWell(
      onTap: () => Navigator.pushNamed(
        context,
        AppRoutes.send,
        arguments: PaymentCode(iban: person.iban, name: person.name),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: Space.lg, vertical: Space.md),
        child: Row(
          children: [
            PersonAvatar(person.name),
            const SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          person.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.label,
                        ),
                      ),
                      const SizedBox(width: Space.sm),
                      Text(formatMoney(person.total), style: t.figure),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: share,
                      minHeight: 6,
                      color: c.chartOut,
                      backgroundColor: c.brandSoft,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(payments, style: t.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
