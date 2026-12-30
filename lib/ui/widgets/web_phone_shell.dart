import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_ewallet/ui/widgets/brand.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// On a desktop browser, shows the app inside a phone beside a short
/// introduction. On phones, and in the Android app, it does nothing.
class WebPhoneShell extends StatelessWidget {
  const WebPhoneShell({super.key, required this.child, this.enabled = kIsWeb});

  final Widget child;
  final bool enabled;

  /// The app always lays out at this size and is scaled to fit the window, so
  /// a short laptop screen shows a smaller phone rather than a cramped one.
  static const Size _screen = Size(390, 800);
  static const double _bezel = 11;
  static const double _phoneWindow = 520;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return LayoutBuilder(
      builder: (context, window) {
        if (window.maxWidth <= _phoneWindow) return child;

        final wide = window.maxWidth >= 900;
        final phone = Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.xl),
          child: FittedBox(child: _phone(context)),
        );
        return ColoredBox(
          color: context.colors.surfaceAlt,
          child: Center(
            child: wide
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 340, child: _Introduction()),
                      SizedBox(
                          width: math.min(window.maxWidth * 0.08, 110)),
                      phone,
                    ],
                  )
                : phone,
          ),
        );
      },
    );
  }

  Widget _phone(BuildContext context) => Container(
        width: _screen.width + _bezel * 2,
        height: _screen.height + _bezel * 2,
        padding: const EdgeInsets.all(_bezel),
        decoration: BoxDecoration(
          color: const Color(0xff0A0A12),
          borderRadius: BorderRadius.circular(54),
          border: Border.all(color: const Color(0xff33354A), width: 1.5),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(43),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              size: _screen,
              padding: const EdgeInsets.only(top: 14, bottom: 10),
              viewPadding: const EdgeInsets.only(top: 14, bottom: 10),
              viewInsets: EdgeInsets.zero,
            ),
            child: child,
          ),
        ),
      );
}

class _Introduction extends StatelessWidget {
  const _Introduction();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.type;
    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BrandLogo(size: 40),
          const SizedBox(height: Space.xl),
          Text(
            'A working digital wallet. Add money, pay people, link practice '
            'bank accounts and see where it all goes.',
            style: t.body.copyWith(fontSize: 16),
          ),
          const SizedBox(height: Space.lg),
          Text(
            'This is a demo: payments run in Razorpay’s test mode and no real '
            'money moves. Built with Flutter and Spring Boot.',
            style: t.body.copyWith(color: c.inkMuted),
          ),
        ],
      ),
    );
  }
}
