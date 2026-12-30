import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/iban.dart';
import 'package:flutter_ewallet/utils/theme.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Scan to pay: reads an E-Wallet code with the camera and moves on to the
/// payment, or hands over to typing the account number.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  // The MobileScanner widget disposes its controller, so this page must not.
  final MobileScannerController _controller = MobileScannerController();
  Timer? _wrongCodeTimer;
  bool _wrongCode = false;
  bool _failed = false;
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    _controller.startArguments.addListener(_onCameraStarted);
  }

  @override
  void dispose() {
    _controller.startArguments.removeListener(_onCameraStarted);
    _wrongCodeTimer?.cancel();
    super.dispose();
  }

  /// The camera can start after a failure, once access has been allowed.
  void _onCameraStarted() {
    if (_failed && _controller.startArguments.value != null && mounted) {
      setState(() => _failed = false);
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled || !mounted) return;
    var read = false;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.isEmpty) continue;
      read = true;
      final code = PaymentCode.parse(raw);
      if (code == null) continue;
      _handled = true;
      HapticFeedback.mediumImpact();
      _controller.stop();
      Navigator.pushReplacementNamed(context, AppRoutes.send, arguments: code);
      return;
    }
    if (read) _showWrongCode();
  }

  /// Stays up while the code is in view, and for two seconds after.
  void _showWrongCode() {
    _wrongCodeTimer?.cancel();
    _wrongCodeTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _wrongCode = false);
    });
    if (!_wrongCode) setState(() => _wrongCode = true);
  }

  void _enterNumber() {
    _handled = true;
    Navigator.pushReplacementNamed(context, AppRoutes.send);
  }

  @override
  Widget build(BuildContext context) {
    final foreground = _failed ? context.colors.ink : Colors.white;
    return Scaffold(
      backgroundColor: _failed ? context.colors.bg : Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: foreground,
        titleTextStyle: context.type.heading.copyWith(color: foreground),
        systemOverlayStyle: _failed ? null : SystemUiOverlayStyle.light,
        title: const Text('Scan to pay'),
        actions: [
          if (!kIsWeb && !_failed) _torchButton(),
          const SizedBox(width: Space.xs),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  onDetect: _onDetect,
                  errorBuilder: _cameraError,
                ),
                if (!_failed) Builder(builder: _viewfinder),
              ],
            ),
          ),
          if (!_failed) _panel(context),
        ],
      ),
    );
  }

  Widget _torchButton() => ValueListenableBuilder<bool?>(
        valueListenable: _controller.hasTorchState,
        builder: (context, hasTorch, _) => hasTorch != true
            ? const SizedBox.shrink()
            : ValueListenableBuilder<TorchState>(
                valueListenable: _controller.torchState,
                builder: (context, state, _) {
                  final on = state == TorchState.on;
                  return IconButton(
                    tooltip: on ? 'Turn torch off' : 'Turn torch on',
                    color: Colors.white,
                    icon: Icon(
                      on ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                    ),
                    onPressed: _controller.toggleTorch,
                  );
                },
              ),
      );

  Widget _cameraError(
    BuildContext context,
    MobileScannerException error,
    Widget? child,
  ) {
    // The app bar and panel change too, which can't happen mid-build.
    if (!_failed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.startArguments.value == null) {
          setState(() => _failed = true);
        }
      });
    }
    return ColoredBox(
      color: context.colors.bg,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: ContentWidth(
              child: EmptyState(
                icon: Icons.no_photography_rounded,
                title: 'Camera unavailable',
                message: 'Allow camera access in your settings, or enter the '
                    'account number instead.',
                actionLabel: 'Enter account number',
                onAction: _enterNumber,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _viewfinder(BuildContext context) {
    // Inside the body this includes the app bar drawn over the camera.
    final top = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (context, box) {
        final free = max(0.0, box.maxHeight - top);
        final side = min(min(box.maxWidth * 0.66, 280.0), free * 0.6);
        final window = Rect.fromLTWH(
          (box.maxWidth - side) / 2,
          top + (free - side) / 2,
          side,
          side,
        );
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _ViewfinderPainter(window)),
            ),
            Positioned(
              top: window.bottom + Space.lg,
              left: Space.gutter,
              right: Space.gutter,
              child: _hint(context),
            ),
          ],
        );
      },
    );
  }

  Widget _hint(BuildContext context) => Semantics(
        liveRegion: true,
        child: AnimatedSwitcher(
          duration: Motion.of(context, Motion.base),
          switchInCurve: Motion.curve,
          child: Center(
            key: ValueKey(_wrongCode),
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: Space.md, vertical: Space.sm),
              decoration: BoxDecoration(
                color: _wrongCode ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(Corner.control),
              ),
              child: Text(
                _wrongCode
                    ? 'That isn’t an E-Wallet code'
                    : 'Point the camera at an E-Wallet code',
                textAlign: TextAlign.center,
                style: context.type.body.copyWith(
                  color: _wrongCode ? Colors.black : Colors.white,
                ),
              ),
            ),
          ),
        ),
      );

  Widget _panel(BuildContext context) => Material(
        color: context.colors.surface,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(Corner.sheet)),
        child: SafeArea(
          top: false,
          child: ContentWidth(
            hugHeight: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  Space.gutter, Space.lg, Space.gutter, Space.lg),
              child: LayoutBuilder(
                builder: (context, box) => AppButton(
                  label: _buttonLabel(context, box.maxWidth),
                  kind: AppButtonKind.secondary,
                  onPressed: _enterNumber,
                ),
              ),
            ),
          ),
        ),
      );

  /// The full wording where it fits on one line, so it is never cut off on a
  /// narrow phone or with large text.
  String _buttonLabel(BuildContext context, double width) {
    const full = 'Enter an account number instead';
    final painter = TextPainter(
      text: TextSpan(text: full, style: context.type.labelStrong),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    // The button pads its label on both sides.
    final fits = painter.width <= width - 2 * Space.xl;
    painter.dispose();
    return fits ? full : 'Enter account number';
  }
}

/// Dims everything outside [window] and marks its four corners.
class _ViewfinderPainter extends CustomPainter {
  const _ViewfinderPainter(this.window);

  final Rect window;

  @override
  void paint(Canvas canvas, Size size) {
    final frame =
        RRect.fromRectAndRadius(window, const Radius.circular(Corner.sheet));
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(frame),
      Paint()..color = Colors.black.withOpacity(0.55),
    );

    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final reach = min(Corner.sheet + Space.md, window.width / 2);
    for (final corner in [
      window.topLeft,
      window.topRight,
      window.bottomLeft,
      window.bottomRight,
    ]) {
      // Each bracket is the part of the frame near one corner.
      canvas
        ..save()
        ..clipRect(Rect.fromCircle(center: corner, radius: reach))
        ..drawRRect(frame, stroke)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ViewfinderPainter old) => old.window != window;
}
