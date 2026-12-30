import 'package:flutter/painting.dart';

/// Banks offered when linking an account. Shown as a coloured tile with short
/// initials rather than a logo, since the app has no licence to use the marks.
class Bank {
  const Bank(this.name, this.initials, this.color);

  final String name;
  final String initials;
  final Color color;

  static const List<Bank> all = [
    Bank('State Bank of India', 'SBI', Color(0xff1F5FA8)),
    Bank('HDFC Bank', 'HD', Color(0xff0B4A8F)),
    Bank('ICICI Bank', 'IC', Color(0xffA63A1E)),
    Bank('Axis Bank', 'AX', Color(0xff8E1B4F)),
    Bank('Kotak Mahindra Bank', 'KM', Color(0xffC2202E)),
    Bank('Punjab National Bank', 'PNB', Color(0xff8F1D3C)),
    Bank('Bank of Baroda', 'BOB', Color(0xffB84A12)),
    Bank('Canara Bank', 'CB', Color(0xff05678F)),
    Bank('Union Bank of India', 'UB', Color(0xffB3282D)),
    Bank('IDFC First Bank', 'IF', Color(0xff8A1F2B)),
    Bank('IndusInd Bank', 'IN', Color(0xff7A2B33)),
    Bank('Yes Bank', 'YB', Color(0xff12508C)),
  ];

  /// The server re-capitalises names ("Hdfc Bank"), so compare without case.
  static Bank? byName(String name) {
    final wanted = name.trim().toLowerCase();
    for (final bank in all) {
      if (bank.name.toLowerCase() == wanted) return bank;
    }
    return null;
  }
}
