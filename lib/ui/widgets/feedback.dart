import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Turns any caught error into a sentence a person can act on.
String friendlyError(Object error) => error is ApiException
    ? error.message
    : 'Something went wrong. Please try again.';

OverlayEntry? _message;

/// The app's only transient message. Drops in from the top, where it can't
/// cover a button or the keypad, and stays put if the page changes under it.
void showMessage(BuildContext context, String message, {bool error = false}) {
  final overlay = Navigator.maybeOf(context, rootNavigator: true)?.overlay;
  if (overlay == null) return;
  if (_message?.mounted ?? false) _message!.remove();

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Message(
      message,
      error: error,
      onDone: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  _message = entry;
  overlay.insert(entry);
}

class _Message extends StatefulWidget {
  const _Message(this.text, {required this.error, required this.onDone});

  final String text;
  final bool error;
  final VoidCallback onDone;

  @override
  State<_Message> createState() => _MessageState();
}

class _MessageState extends State<_Message>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this);
  late final Animation<double> _shown =
      CurvedAnimation(parent: _controller, curve: Motion.curve);
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = Motion.of(context, Motion.base);
    if (_timer != null) return;
    _controller.forward();
    _timer = Timer(Duration(seconds: widget.error ? 5 : 3), _close);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    _timer?.cancel();
    await _controller.reverse();
    if (mounted) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Align(
      alignment: Alignment.topCenter,
      child: SafeArea(
        child: FadeTransition(
          opacity: _shown,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, -0.6), end: Offset.zero)
                .animate(_shown),
            child: GestureDetector(
              onTap: _close,
              onVerticalDragEnd: (_) => _close(),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 480),
                margin: const EdgeInsets.symmetric(
                    horizontal: Space.md, vertical: Space.sm),
                child: Material(
                  color: c.ink,
                  elevation: 6,
                  shadowColor: Colors.black.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(Corner.control),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: Space.lg, vertical: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.error
                              ? Icons.error_outline_rounded
                              : Icons.check_circle_rounded,
                          size: 20,
                          color: c.bg,
                        ),
                        const SizedBox(width: Space.md),
                        Flexible(
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              widget.text,
                              style: context.type.body.copyWith(color: c.bg),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks before something that cannot be undone. Returns true on confirm.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = false,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
            Space.gutter, Space.xs, Space.gutter, Space.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: sheet.type.title.copyWith(fontSize: 20)),
            const SizedBox(height: Space.sm),
            Text(
              message,
              style: sheet.type.body.copyWith(color: sheet.colors.inkMuted),
            ),
            const SizedBox(height: Space.xl),
            AppButton(
              label: confirmLabel,
              kind: danger ? AppButtonKind.danger : AppButtonKind.primary,
              onPressed: () => Navigator.pop(sheet, true),
            ),
            const SizedBox(height: Space.sm),
            AppButton(
              label: 'Cancel',
              kind: AppButtonKind.secondary,
              onPressed: () => Navigator.pop(sheet, false),
            ),
          ],
        ),
      ),
    ),
  );
  return result ?? false;
}

/// Shown where a list would be: says what belongs here and how to start.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: Space.xl, vertical: Space.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconTile(icon, size: 56),
            const SizedBox(height: Space.lg),
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.type.heading,
            ),
            const SizedBox(height: Space.xs),
            Text(
              message,
              textAlign: TextAlign.center,
              style:
                  context.type.body.copyWith(color: context.colors.inkMuted),
            ),
            if (onAction != null) ...[
              const SizedBox(height: Space.lg),
              AppButton(
                label: actionLabel ?? 'Continue',
                onPressed: onAction,
                expand: false,
              ),
            ],
            if (onSecondary != null) ...[
              const SizedBox(height: Space.sm),
              TextButton(
                onPressed: onSecondary,
                child: Text(secondaryLabel ?? 'Cancel'),
              ),
            ],
          ],
        ),
      );
}

/// Shown when loading failed, always with a way to try again.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Couldn’t load this',
        message: message,
        actionLabel: 'Try again',
        onAction: onRetry,
      );
}

/// Placeholder block that breathes gently while content loads.
class Skeleton extends StatefulWidget {
  const Skeleton({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 8,
    this.color,
  });

  const Skeleton.circle(double size, {super.key, this.color})
      : width = size,
        height = size,
        radius = size / 2;

  final double? width;
  final double height;
  final double radius;
  final Color? color;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.45,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) {
      _pulse.value = 0.8;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: FadeTransition(
          opacity: _pulse,
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: widget.color ?? context.colors.surfaceAlt,
              borderRadius: BorderRadius.circular(widget.radius),
            ),
          ),
        ),
      );
}

/// Placeholder in the shape of [AppRow] and the transaction rows.
class SkeletonRow extends StatelessWidget {
  const SkeletonRow({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding:
            EdgeInsets.symmetric(horizontal: Space.lg, vertical: Space.md),
        child: Row(
          children: [
            Skeleton(width: 44, height: 44, radius: 14),
            SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Skeleton(width: 128),
                  SizedBox(height: Space.sm),
                  Skeleton(width: 84, height: 11),
                ],
              ),
            ),
            SizedBox(width: Space.md),
            Skeleton(width: 60),
          ],
        ),
      );
}
