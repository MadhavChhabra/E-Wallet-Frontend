import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Draws an outline around what is focused with Tab. The default highlight is too
/// faint and doesn't show on filled buttons.
class FocusRing extends StatefulWidget {
  const FocusRing({super.key, required this.child});

  final Widget child;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  /// Whether the last thing used was the keyboard. Someone clicking or tapping
  /// can see where they are.
  bool _byKeyboard = false;
  bool _watching = false;
  Rect? _rect;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    FocusManager.instance.addListener(_update);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    FocusManager.instance.removeListener(_update);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.tab) {
      _byKeyboard = true;
      _update();
    }
    return false;
  }

  void _onPointer(PointerDownEvent _) {
    _byKeyboard = false;
    _update();
  }

  void _update() {
    if (!mounted) return;
    final rect = _byKeyboard ? _focused() : null;
    if (rect != _rect) setState(() => _rect = rect);
    if (!_byKeyboard || _watching) return;
    // Checks again after each frame, to stay with it while it scrolls or its
    // page slides in. This asks for no frames of its own.
    _watching = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _watching = false;
      _update();
    });
  }

  Rect? _focused() {
    final node = FocusManager.instance.primaryFocus;
    final target = node?.context;
    if (node is FocusScopeNode || target == null || !target.mounted) {
      return null;
    }
    // A text box already draws its own border.
    if (target.findAncestorStateOfType<EditableTextState>() != null) {
      return null;
    }
    final box = target.findRenderObject();
    final own = context.findRenderObject();
    if (box is! RenderBox || own is! RenderBox) return null;
    if (!box.attached || !box.hasSize || !own.hasSize) return null;
    return MatrixUtils.transformRect(
      box.getTransformTo(own),
      Offset.zero & box.size,
    ).inflate(3).intersect((Offset.zero & own.size).deflate(3));
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: _onPointer,
        child: CustomPaint(
          foregroundPainter: _RingPainter(
            _rect,
            color: context.colors.ink,
            halo: context.colors.bg,
          ),
          child: widget.child,
        ),
      );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.rect, {required this.color, required this.halo});

  final Rect? rect;
  final Color color;

  /// Drawn underneath, so the ring stands out on any colour.
  final Color halo;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = this.rect;
    if (rect == null || rect.isEmpty) return;
    final shape =
        RRect.fromRectAndRadius(rect, const Radius.circular(Corner.control));
    final paint = Paint()..style = PaintingStyle.stroke;
    canvas
      ..drawRRect(
          shape,
          paint
            ..color = halo
            ..strokeWidth = 6)
      ..drawRRect(
          shape,
          paint
            ..color = color
            ..strokeWidth = 2.5);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      rect != old.rect || color != old.color || halo != old.halo;
}
