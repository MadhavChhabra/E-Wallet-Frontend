import 'package:flutter/material.dart';
import 'package:flutter_ewallet/models/saved_card.dart';
import 'package:flutter_ewallet/utils/theme.dart';

// A card face is a picture of a physical card, so its colours stay the same in
// light and dark. All of them carry white text at 4.5:1 or better.
const _visa = Color(0xff1E2A78);
const _mastercard = Color(0xff23253A);
const _rupay = Color(0xff0E5A52);
const _amex = Color(0xff0F5C87);
const _others = [Color(0xff4636DC), Color(0xff6B2A6E), Color(0xff17475C)];
const _ink = Color(0xffFFFFFF);
const _chip = Color(0xffE8D9A8);
const _chipLine = Color(0xff9C8A52);
const _discFaint = Color(0x0FFFFFFF);
const _disc = Color(0x1AFFFFFF);
const _edge = Color(0x29FFFFFF);

/// Width the face is drawn at before being scaled to the space it is given.
const double _designWidth = 340;
const double _aspectRatio = 1.586;

/// The front of a saved card, drawn in code. Also used as the live preview
/// while a new card is typed in.
class SavedCardView extends StatelessWidget {
  const SavedCardView({
    super.key,
    required this.brand,
    required this.holder,
    required this.last4,
    required this.expiry,
    this.index = 0,
    this.preview = false,
  });

  /// Width divided by height, for layouts that stack cards.
  static const double aspectRatio = _aspectRatio;

  final String brand;
  final String holder;
  final String last4;
  final String expiry;

  /// Picks the colour of a card whose network has none of its own.
  final int index;

  /// The card is still being typed, so its details aren't read out.
  final bool preview;

  Color get _face => switch (brand) {
        'Visa' => _visa,
        'Mastercard' => _mastercard,
        'RuPay' => _rupay,
        'Amex' => _amex,
        _ => _others[index % _others.length],
      };

  String get _name => brand.isEmpty || brand == 'Bank' ? 'Card' : brand;

  String get _spoken {
    if (preview) return 'Preview of your card';
    final name = _name == 'Card' ? 'Card' : SavedCard.nameOf(_name);
    return '$name ending $last4, expires $expiry';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _spoken,
      child: ExcludeSemantics(
        child: AspectRatio(
          aspectRatio: _aspectRatio,
          child: FittedBox(
            child: SizedBox(
              width: _designWidth,
              height: _designWidth / _aspectRatio,
              child: MediaQuery.withNoTextScaling(child: _buildFace(context)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFace(BuildContext context) {
    final t = context.type;
    final radius = BorderRadius.circular(Corner.card);
    final small = t.label.copyWith(color: _ink, fontSize: 14);

    return DecoratedBox(
      position: DecorationPosition.foreground,
      // Keeps two cards of one colour apart when they are stacked.
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: _edge),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: ColoredBox(
          color: _face,
          child: Stack(
            children: [
              const Positioned(
                top: -60,
                right: -50,
                child: _Disc(210, _discFaint),
              ),
              const Positioned(
                bottom: -90,
                right: -80,
                child: _Disc(220, _disc),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    Space.xxl, Space.xl, Space.xxl, Space.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_name, style: t.heading.copyWith(color: _ink)),
                    // Starts the chip below the strip a stacked card shows.
                    const SizedBox(height: Space.xxl),
                    const _Chip(),
                    const Spacer(),
                    Text(
                      '•••• •••• •••• $last4',
                      maxLines: 1,
                      style: t.figure.copyWith(
                        color: _ink,
                        fontSize: 19,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: Space.lg),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            holder,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: small,
                          ),
                        ),
                        const SizedBox(width: Space.md),
                        Text('Expires $expiry', style: small),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the two overlapping discs borrowed from the logo.
class _Disc extends StatelessWidget {
  const _Disc(this.size, this.color);

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

class _Chip extends StatelessWidget {
  const _Chip();

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 29,
        decoration: BoxDecoration(
          color: _chip,
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Divider(height: 1, color: _chipLine),
            Divider(height: 1, color: _chipLine),
          ],
        ),
      );
}
