import 'package:intl/intl.dart';

final NumberFormat _whole = NumberFormat.currency(
    locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final NumberFormat _paise = NumberFormat.currency(
    locale: 'en_IN', symbol: '₹', decimalDigits: 2);

/// "₹1,25,000", or "₹99.50" when there are paise to show.
String formatMoney(num amount) {
  final hasPaise = (amount * 100).round() % 100 != 0;
  return (hasPaise ? _paise : _whole).format(amount);
}

/// The amount being typed on a keypad, kept as text so "12." and "12.50" show
/// exactly as entered. Limited to seven digits and two decimals.
class AmountInput {
  const AmountInput([this.text = '']);

  static const int maxDigits = 7;

  final String text;

  double get value => double.tryParse(text) ?? 0;

  bool get isZero => value <= 0;

  /// Applies one key: a digit, '.', or 'back'.
  AmountInput press(String key) {
    if (key == 'back') {
      return AmountInput(
          text.isEmpty ? '' : text.substring(0, text.length - 1));
    }
    if (key == '.') {
      if (text.contains('.')) return this;
      return AmountInput(text.isEmpty ? '0.' : '$text.');
    }
    final dot = text.indexOf('.');
    if (dot >= 0) {
      return text.length - dot > 2 ? this : AmountInput('$text$key');
    }
    if (text == '0') return AmountInput(key);
    if (text.length >= maxDigits) return this;
    return AmountInput('$text$key');
  }

  /// Adds a round sum, as the quick chips do.
  AmountInput plus(int extra) {
    final next = value + extra;
    if (next >= 10000000) return this;
    return AmountInput(next == next.roundToDouble()
        ? next.toInt().toString()
        : next.toStringAsFixed(2));
  }

  /// Grouped for display, keeping a trailing dot or zero.
  String get display {
    if (text.isEmpty) return '0';
    final parts = text.split('.');
    final whole = NumberFormat.decimalPattern('en_IN')
        .format(int.tryParse(parts.first) ?? 0);
    return parts.length == 1 ? whole : '$whole.${parts[1]}';
  }
}
