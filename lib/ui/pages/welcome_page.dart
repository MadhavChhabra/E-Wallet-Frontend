import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/services/auth_service.dart';
import 'package:flutter_ewallet/ui/widgets/brand.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// First screen for anyone signed out: what the app is, and three ways in.
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  bool _openingDemo = false;

  Future<void> _startDemo() async {
    setState(() => _openingDemo = true);
    try {
      await AuthService.startDemo();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
          context, AppRoutes.home, (_) => false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _openingDemo = false);
      showMessage(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.type;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              children: [
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                        minHeight: 150, minWidth: double.infinity),
                    child: const WelcomeDiscs(),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                          maxWidth: Space.maxContentWidth),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                            Space.gutter, Space.xl, Space.gutter, Space.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const BrandLogo(size: 26),
                            const SizedBox(height: Space.lg),
                            Semantics(
                              header: true,
                              child: Text(
                                'Everyday money,\none wallet',
                                style: t.title.copyWith(fontSize: 28),
                              ),
                            ),
                            const SizedBox(height: Space.sm),
                            Text(
                              'Add money, pay friends, and move it to your '
                              'bank whenever you like.',
                              style: t.body.copyWith(color: c.inkMuted),
                            ),
                            const SizedBox(height: Space.xl),
                            AppButton(
                              label: 'Create a wallet',
                              onPressed: _openingDemo
                                  ? null
                                  : () => Navigator.pushNamed(
                                      context, AppRoutes.signUp),
                            ),
                            const SizedBox(height: Space.md),
                            AppButton(
                              label: 'Sign in',
                              kind: AppButtonKind.secondary,
                              onPressed: _openingDemo
                                  ? null
                                  : () => Navigator.pushNamed(
                                      context, AppRoutes.signIn),
                            ),
                            const SizedBox(height: Space.md),
                            _DemoRow(
                              loading: _openingDemo,
                              onTap: _startDemo,
                            ),
                          ],
                        ),
                      ),
                    ),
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

class _DemoRow extends StatelessWidget {
  const _DemoRow({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: EdgeInsets.zero,
        color: context.colors.brandSoft,
        child: AppRow(
          title: loading ? 'Opening your demo' : 'Just looking? Try the demo',
          titleLines: 2,
          subtitle: 'No sign-up, with practice money to spend',
          trailing: loading
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                )
              : null,
          onTap: loading ? null : onTap,
        ),
      );
}

/// The logo at poster size: three discs that fan out once as the page opens.
class WelcomeDiscs extends StatelessWidget {
  const WelcomeDiscs({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: ClipRect(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration:
              Motion.of(context, const Duration(milliseconds: 900)),
          curve: Curves.easeOutQuint,
          builder: (context, value, _) => CustomPaint(
            painter: _WelcomePainter(
              spread: value,
              colors: [c.pink, c.sky, c.hero],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _WelcomePainter extends CustomPainter {
  const _WelcomePainter({required this.spread, required this.colors});

  final double spread;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    // Sized from the height so the fan stays whole on short, wide windows,
    // with its lower edge always resting inside the frame.
    final radius = (size.height * 0.62).clamp(0.0, size.width * 0.52);
    final centre =
        Offset(size.width * 0.5, size.height * 0.97 - radius * 1.12);
    // Fans the same way as the logo, with indigo in front on the right.
    final step = Offset(-radius * 0.5, -radius * 0.12);
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(
        centre + step * ((1 - i) * spread).toDouble(),
        radius,
        Paint()..color = colors[i],
      );
    }
  }

  @override
  bool shouldRepaint(_WelcomePainter old) =>
      old.spread != spread || old.colors != colors;
}
