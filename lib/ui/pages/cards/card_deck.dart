import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/models/saved_card.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/saved_card_widget.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Widest the cards are drawn on tablets.
const double _maxWidth = 420;

/// How much of each resting card shows above the next, on a 340 px wide card.
const double _restingPeek = 64;

/// How much of each tucked card shows below the lifted one. A full tap target.
const double _tuckedPeek = 44;

/// The saved cards as a stack, for embedding in a scrolling page. Tapping a
/// card lifts it out and offers to add money with it or remove it.
class CardDeck extends StatefulWidget {
  const CardDeck({super.key, required this.cards});

  final List<SavedCard> cards;

  @override
  State<CardDeck> createState() => _CardDeckState();
}

class _CardDeckState extends State<CardDeck> {
  /// By id, so the choice survives cards being added or removed elsewhere.
  int? _selectedId;
  bool _removing = false;

  SavedCard? get _selected {
    if (widget.cards.length == 1) return widget.cards.first;
    return widget.cards.where((card) => card.id == _selectedId).firstOrNull;
  }

  void _toggle(SavedCard card) {
    setState(() => _selectedId = _selectedId == card.id ? null : card.id);
  }

  Future<void> _remove(SavedCard card) async {
    if (_removing) return;
    final confirmed = await confirmAction(
      context,
      title: 'Remove this card?',
      message: 'You can add it again whenever you like.',
      confirmLabel: 'Remove card',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _removing = true);
    try {
      await WalletStore.instance.removeCard(card);
      if (mounted) showMessage(context, 'Card removed');
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _removing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.cards.isEmpty) return const SizedBox.shrink();
    final selected = _selected;
    final duration = Motion.of(context, Motion.base);

    return Align(
      alignment: Alignment.topCenter,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) => _buildStack(
                constraints.maxWidth,
                selected,
                duration,
              ),
            ),
            AnimatedSwitcher(
              duration: duration,
              switchInCurve: Motion.curve,
              child: selected == null
                  ? const SizedBox(width: double.infinity)
                  : _buildActions(selected),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStack(double width, SavedCard? selected, Duration duration) {
    final cards = widget.cards;
    final height = width / SavedCardView.aspectRatio;
    final peek = _restingPeek * width / 340;

    final tops = <int, double>{};
    final order = <int>[];
    if (selected == null) {
      for (var i = 0; i < cards.length; i++) {
        tops[i] = i * peek;
        order.add(i);
      }
    } else {
      final lifted = cards.indexWhere((card) => card.id == selected.id);
      final rest = [
        for (var i = 0; i < cards.length; i++)
          if (i != lifted) i,
      ];
      for (var depth = 0; depth < rest.length; depth++) {
        tops[rest[depth]] = (depth + 1) * _tuckedPeek;
      }
      // Painted farthest first, with the lifted card over all of them.
      order
        ..addAll(rest.reversed)
        ..add(lifted);
      tops[lifted] = 0;
    }
    final total = height + tops.values.reduce((a, b) => a > b ? a : b);

    // A changed list starts afresh: a new card must not grow into a stack that
    // is still too short for it.
    return AnimatedContainer(
      key: ValueKey(Object.hashAll(cards.map((card) => card.id))),
      duration: duration,
      curve: Motion.curve,
      height: total,
      child: Stack(
        children: [
          for (final i in order)
            AnimatedPositioned(
              key: ValueKey(cards[i].id),
              duration: duration,
              curve: Motion.curve,
              top: tops[i],
              left: 0,
              width: width,
              height: height,
              child: _buildCard(cards[i], i, selected),
            ),
        ],
      ),
    );
  }

  Widget _buildCard(SavedCard card, int index, SavedCard? selected) {
    final canTap = widget.cards.length > 1 && !_removing;
    return MergeSemantics(
      child: Semantics(
        button: canTap,
        selected: card.id == selected?.id,
        // Not just a tap area: this one can be reached from the keyboard.
        child: InkWell(
          onTap: canTap ? () => _toggle(card) : null,
          child: SavedCardView(
            brand: card.brand,
            holder: card.holder,
            last4: card.last4,
            expiry: card.expiry,
            index: index,
          ),
        ),
      ),
    );
  }

  Widget _buildActions(SavedCard card) {
    final problem = card.problem;
    if (problem != null) {
      return Padding(
        padding: const EdgeInsets.only(top: Space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '$problem. Remove it and add a test card.',
              textAlign: TextAlign.center,
              style: context.type.caption,
            ),
            const SizedBox(height: Space.md),
            AppButton(
              label: 'Remove',
              kind: AppButtonKind.secondary,
              loading: _removing,
              onPressed: () => _remove(card),
            ),
          ],
        ),
      );
    }

    final buttons = Theme.of(context).filledButtonTheme.style;
    // Half-width buttons need tighter sides to fit their labels on small phones.
    return Theme(
      data: Theme.of(context).copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: buttons?.copyWith(
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: Space.sm),
            ),
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: Space.lg),
        child: Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Add money',
                onPressed: _removing
                    ? null
                    : () => Navigator.pushNamed(
                          context,
                          AppRoutes.addMoney,
                          arguments: card,
                        ),
              ),
            ),
            const SizedBox(width: Space.md),
            Expanded(
              child: AppButton(
                label: 'Remove',
                kind: AppButtonKind.secondary,
                loading: _removing,
                onPressed: () => _remove(card),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
