import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Number pad that fills whatever height it is given, so the pages using it
/// never need to scroll. Reports '0' to '9', '.' and 'back'.
///
/// Also listens to a physical keyboard, for the web version.
class Keypad extends StatelessWidget {
  const Keypad({
    super.key,
    required this.onKey,
    this.decimal = false,
    this.enabled = true,
    this.onEnter,
  });

  final ValueChanged<String> onKey;

  /// Shows a decimal point in the bottom-left corner.
  final bool decimal;
  final bool enabled;
  final VoidCallback? onEnter;

  /// The right pad height for a page [available] tall: big keys when there is
  /// room, never below a comfortable 44 px each.
  static double heightFor(double available) =>
      (available * 0.36).clamp(176.0, 272.0);

  static final Map<LogicalKeyboardKey, String> _physical = {
    LogicalKeyboardKey.backspace: 'back',
    LogicalKeyboardKey.period: '.',
    LogicalKeyboardKey.numpadDecimal: '.',
  };

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !enabled) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      if (onEnter == null) return KeyEventResult.ignored;
      onEnter!();
      return KeyEventResult.handled;
    }
    var key = _physical[event.logicalKey];
    if (key == '.' && !decimal) return KeyEventResult.ignored;
    final typed = event.character;
    if (key == null && typed != null && RegExp(r'^\d$').hasMatch(typed)) {
      key = typed;
    }
    if (key == null) return KeyEventResult.ignored;
    onKey(key);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      [decimal ? '.' : '', '0', 'back'],
    ];
    return Focus(
      autofocus: true,
      onKeyEvent: _onKeyEvent,
      child: Column(
        children: [
          for (final row in rows)
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final key in row)
                    Expanded(
                      child: key.isEmpty
                          ? const SizedBox.shrink()
                          : _Key(
                              value: key,
                              onTap: enabled ? () => onKey(key) : null,
                            ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.value, required this.onTap});

  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = onTap == null ? c.inkMuted : c.ink;
    return Semantics(
      button: true,
      label: switch (value) {
        'back' => 'Delete',
        '.' => 'Decimal point',
        _ => value,
      },
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkResponse(
          canRequestFocus: false,
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          radius: 40,
          highlightShape: BoxShape.circle,
          highlightColor: c.surfaceAlt,
          child: Center(
            child: value == 'back'
                ? Icon(Icons.backspace_outlined, color: color, size: 22)
                : Text(
                    value,
                    textScaler: TextScaler.noScaling,
                    style: context.type.title.copyWith(
                      color: color,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0,
                      height: 1,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
