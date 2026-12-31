import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/models/txn.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/ui/widgets/transaction_tile.dart';
import 'package:flutter_ewallet/utils/theme.dart';
import 'package:flutter_ewallet/utils/txn_filter.dart';

/// The Activity tab: every payment, grouped by day, with search and filters.
class ActivityTab extends StatefulWidget {
  const ActivityTab({super.key});

  @override
  State<ActivityTab> createState() => _ActivityTabState();
}

class _ActivityTabState extends State<ActivityTab> {
  /// Older pages are fetched until a search or filter has this many results.
  static const int _enoughMatches = 10;

  final WalletStore _store = WalletStore.instance;
  final TextEditingController _search = TextEditingController();
  TxnFilter _filter = TxnFilter.all;
  bool _loadingMore = false;
  bool _loadMoreFailed = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Safe to call during build: the request starts after the frame.
  void _scheduleLoadMore() {
    if (_loadingMore || _loadMoreFailed) return;
    _loadingMore = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
  }

  Future<void> _loadMore() async {
    try {
      if (mounted) await _store.loadMoreTransactions();
    } catch (e) {
      // Stop here, so a dead connection isn't retried on every rebuild.
      if (mounted) {
        setState(() => _loadMoreFailed = true);
        showMessage(context, friendlyError(e), error: true);
      }
    } finally {
      _loadingMore = false;
    }
  }

  void _retryLoadMore() {
    setState(() => _loadMoreFailed = false);
    _scheduleLoadMore();
  }

  Future<void> _refresh() async {
    await _store.refresh();
    if (!mounted) return;
    final error = _store.error;
    if (error != null) {
      showMessage(context, error, error: true);
    } else {
      setState(() => _loadMoreFailed = false);
    }
  }

  void _clearFilters() {
    _search.clear();
    setState(() => _filter = TxnFilter.all);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: ContentWidth(
          child: ListenableBuilder(
            listenable: _store,
            builder: (context, _) => RefreshIndicator(
              onRefresh: _refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverToBoxAdapter(child: _title(context)),
                  ..._body(context),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: Space.xxl),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _title(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            Space.gutter, Space.lg, Space.gutter, Space.md),
        child: Semantics(
          header: true,
          child: Text('Activity', style: context.type.title),
        ),
      );

  List<Widget> _body(BuildContext context) {
    switch (_store.status) {
      case LoadStatus.loading:
        return [_boxed(_skeletons(6))];
      case LoadStatus.failed:
        return [
          SliverToBoxAdapter(
            child: ErrorState(
              message:
                  _store.error ?? 'Something went wrong. Please try again.',
              onRetry: _store.refresh,
            ),
          ),
        ];
      case LoadStatus.ready:
        break;
    }

    final hasMore = _store.hasMoreTransactions;
    if (_store.transactions.isEmpty && !hasMore) {
      return [
        SliverToBoxAdapter(
          child: EmptyState(
            icon: Icons.receipt_long_rounded,
            title: 'Nothing here yet',
            message: 'Payments and money you add will show up here.',
            actionLabel: 'Add money',
            onAction: () => Navigator.pushNamed(context, AppRoutes.addMoney),
          ),
        ),
      ];
    }

    final query = _search.text;
    final results =
        filterTxns(_store.transactions, filter: _filter, query: query);
    final filtering = _filter != TxnFilter.all || query.trim().isNotEmpty;
    if (filtering && hasMore && results.length < _enoughMatches) {
      _scheduleLoadMore();
    }

    return [
      SliverToBoxAdapter(child: _searchField()),
      PinnedHeaderSliver(child: _chips(context)),
      // "No matches" waits until there are no older pages left to look in.
      if (results.isEmpty && (!hasMore || _loadMoreFailed))
        SliverToBoxAdapter(
          child: Column(
            children: [
              EmptyState(
                icon: Icons.search_off_rounded,
                title: 'No matches',
                message: 'Try another name or filter.',
                actionLabel: 'Clear filters',
                onAction: _clearFilters,
              ),
              if (hasMore) _loadMoreButton(),
            ],
          ),
        )
      else
        _list(results, hasMore),
    ];
  }

  Widget _searchField() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
        child: Semantics(
          label: 'Search',
          child: TextField(
            controller: _search,
            style: context.type.label,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search by name, note or amount',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(_search.clear),
                    ),
            ),
          ),
        ),
      );

  Widget _chips(BuildContext context) => ColoredBox(
        color: context.colors.bg,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
              horizontal: Space.gutter, vertical: Space.sm),
          child: Row(
            children: [
              for (final filter in TxnFilter.values) ...[
                if (filter != TxnFilter.values.first)
                  const SizedBox(width: Space.sm),
                ChoiceChip(
                  label: Text(filter.label),
                  selected: filter == _filter,
                  onSelected: (_) => setState(() => _filter = filter),
                ),
              ],
            ],
          ),
        ),
      );

  /// One card per day, with the older-pages footer as the last item so it is
  /// only built, and only asks for more, when the end is near.
  Widget _list(List<Txn> results, bool hasMore) {
    final days = groupByDay(results);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
      sliver: SliverList.builder(
        itemCount: days.length + (hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == days.length) {
            if (_loadMoreFailed) return _loadMoreButton();
            _scheduleLoadMore();
            return Padding(
              padding: const EdgeInsets.only(top: Space.md),
              child: _skeletons(1),
            );
          }
          final day = days[index];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: Space.md, bottom: Space.sm),
                child: Semantics(
                  header: true,
                  child: Text(
                    day.label,
                    style: context.type.caption.copyWith(
                      color: context.colors.ink,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              AppCard.rows(
                children: [for (final txn in day.txns) TransactionTile(txn)],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _loadMoreButton() => Padding(
        padding: const EdgeInsets.only(top: Space.md),
        child: Center(
          child: TextButton(
            onPressed: _retryLoadMore,
            child: const Text('Load more'),
          ),
        ),
      );

  Widget _skeletons(int count) => AppCard.rows(
        children: [for (var i = 0; i < count; i++) const SkeletonRow()],
      );

  Widget _boxed(Widget child) => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
        sliver: SliverToBoxAdapter(child: child),
      );
}
