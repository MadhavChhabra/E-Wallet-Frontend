import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/services/auth_service.dart';
import 'package:flutter_ewallet/services/pin_service.dart';
import 'package:flutter_ewallet/services/session.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/keypad.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Asks for the PIN before money moves or a bank balance is shown, or has the
/// user create one if they haven't yet. Returns true once it is confirmed.
Future<bool> requirePin(BuildContext context, {required String reason}) async {
  // Without this, signing out in one browser tab would let anyone at another
  // choose a new PIN and pay.
  if (!await Session.instance.stillSignedIn()) return false;
  final hasPin = await PinService.instance.hasPin();
  if (!context.mounted) return false;
  return _open(
    context,
    hasPin
        ? PinPage._(mode: PinMode.verify, reason: reason)
        : const PinPage._(mode: PinMode.create),
  );
}

/// Creates the PIN, or replaces it after checking the current one.
Future<bool> setUpPin(BuildContext context) async {
  if (!await Session.instance.stillSignedIn()) return false;
  final hasPin = await PinService.instance.hasPin();
  if (!context.mounted) return false;
  if (hasPin) {
    final verified = await _open(
      context,
      const PinPage._(
        mode: PinMode.verify,
        reason: 'Enter your current PIN first',
      ),
    );
    if (!verified || !context.mounted) return false;
  }
  final done = await _open(
    context,
    PinPage._(mode: PinMode.create, replacing: hasPin),
  );
  if (done && context.mounted) {
    showMessage(context, hasPin ? 'PIN changed' : 'PIN created');
  }
  return done;
}

Future<bool> _open(BuildContext context, PinPage page) async =>
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => page),
    ) ??
    false;

enum PinMode { verify, create }

class PinPage extends StatefulWidget {
  const PinPage._({required this.mode, this.reason, this.replacing = false});

  final PinMode mode;
  final String? reason;
  final bool replacing;

  @override
  State<PinPage> createState() => _PinPageState();
}

class _PinPageState extends State<PinPage> with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );

  String _pin = '';

  /// The PIN chosen on the first step, while waiting for it to be repeated.
  String? _chosen;
  String? _error;
  bool _busy = false;
  Duration _lockedFor = Duration.zero;
  Timer? _ticker;

  bool get _locked => _lockedFor > Duration.zero;

  @override
  void initState() {
    super.initState();
    if (widget.mode == PinMode.verify) _readLock();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _shake.dispose();
    super.dispose();
  }

  Future<void> _readLock() async {
    final left = await PinService.instance.lockedFor();
    if (!mounted) return;
    setState(() {
      _lockedFor = left;
      if (!_locked && (_ticker?.isActive ?? false)) _error = null;
    });
    if (!_locked) {
      _ticker?.cancel();
    } else if (!(_ticker?.isActive ?? false)) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _readLock());
    }
  }

  void _onKey(String key) {
    if (_busy || _locked) return;
    setState(() {
      _error = null;
      if (key == 'back') {
        if (_pin.isNotEmpty) _pin = _pin.substring(0, _pin.length - 1);
      } else if (_pin.length < PinService.length) {
        _pin += key;
      }
    });
    if (_pin.length == PinService.length) _submit();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    // Let the last dot fill before moving on.
    await Future<void>.delayed(Motion.fast);
    if (!mounted) return;
    if (widget.mode == PinMode.verify) {
      await _verify();
    } else {
      await _create();
    }
  }

  Future<void> _verify() async {
    final result = await PinService.instance.check(_pin);
    if (!mounted) return;
    switch (result) {
      case PinCheck.correct:
        Navigator.pop(context, true);
      case PinCheck.wrong:
        final left = await PinService.instance.attemptsLeft();
        if (!mounted) return;
        _reject(left == 1
            ? 'Wrong PIN. One try left.'
            : 'Wrong PIN. $left tries left.');
      case PinCheck.locked:
        _reject(null);
        await _readLock();
    }
  }

  Future<void> _create() async {
    final chosen = _chosen;
    if (chosen == null) {
      setState(() {
        _chosen = _pin;
        _pin = '';
        _busy = false;
      });
      return;
    }
    if (chosen != _pin) {
      _chosen = null;
      _reject('Those didn\'t match. Choose your PIN again.');
      return;
    }
    await PinService.instance.setPin(_pin);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  void _reject(String? message) {
    HapticFeedback.mediumImpact();
    setState(() {
      _pin = '';
      _busy = false;
      _error = message;
    });
    if (MediaQuery.maybeDisableAnimationsOf(context) != true) {
      _shake.forward(from: 0);
    }
  }

  Future<void> _forgot() async {
    final user = WalletStore.instance.user;
    final way = (user?.hasPassword ?? true) ? 'your password' : 'Google';
    final ok = await confirmAction(
      context,
      title: 'Forgot your PIN?',
      message: (user?.isDemo ?? false)
          ? 'Demo accounts can\'t be recovered. Signing out lets you start a '
              'fresh demo with a new PIN.'
          : 'Sign out, then sign back in with $way. You can choose a new PIN '
              'the next time you pay.',
      confirmLabel: 'Sign out',
    );
    if (!ok || !mounted) return;
    final navigator = Navigator.of(context);
    await AuthService.signOut();
    navigator.pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
  }

  String get _title {
    if (widget.mode == PinMode.verify) return 'Enter your PIN';
    if (_chosen != null) return 'Enter it again';
    return widget.replacing ? 'Choose a new PIN' : 'Create a PIN';
  }

  String get _message {
    if (widget.mode == PinMode.verify) {
      return widget.reason ?? 'Confirm it\'s you';
    }
    if (_chosen != null) return 'So we know it\'s the one you meant';
    return 'Six digits you\'ll use to approve payments on this device';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.type;
    final error = _locked
        ? 'Too many tries. Wait ${_lockedFor.inSeconds + 1} seconds.'
        : _error;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context, false),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ContentWidth(
          child: LayoutBuilder(
            builder: (context, box) => Column(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: box.maxWidth,
                      child: Padding(
                        padding:
                            const EdgeInsets.symmetric(horizontal: Space.xxl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _title,
                              textAlign: TextAlign.center,
                              style: t.title,
                            ),
                            const SizedBox(height: Space.xs),
                            Text(
                              _message,
                              textAlign: TextAlign.center,
                              style: t.body.copyWith(color: c.inkMuted),
                            ),
                            const SizedBox(height: Space.xxl),
                            AnimatedBuilder(
                              animation: _shake,
                              builder: (context, child) => Transform.translate(
                                offset: Offset(
                                  math.sin(_shake.value * math.pi * 5) *
                                      9 *
                                      (1 - _shake.value),
                                  0,
                                ),
                                child: child,
                              ),
                              child: _PinDots(
                                filled: _pin.length,
                                error: error != null && _pin.isEmpty,
                              ),
                            ),
                            const SizedBox(height: Space.lg),
                            // Keeps its height when empty. The key is needed for
                            // screen readers to read every message.
                            Semantics(
                              key: ValueKey(error),
                              liveRegion: error != null,
                              child: Text(
                                error ?? ' ',
                                textAlign: TextAlign.center,
                                style: t.body.copyWith(color: c.danger),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: Keypad.heightFor(box.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.xxl),
                    child: Keypad(onKey: _onKey, enabled: !_locked),
                  ),
                ),
                SizedBox(
                  height: 60,
                  child: widget.mode == PinMode.verify
                      ? Center(
                          child: TextButton(
                            onPressed: _forgot,
                            child: const Text('Forgot PIN?'),
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PinDots extends StatelessWidget {
  const _PinDots({required this.filled, required this.error});

  final int filled;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: '$filled of ${PinService.length} digits entered',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < PinService.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: AnimatedContainer(
                duration: Motion.of(context, Motion.fast),
                curve: Motion.curve,
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < filled ? c.brand : Colors.transparent,
                  border: Border.all(
                    width: 2,
                    color: i < filled
                        ? c.brand
                        : (error ? c.danger : c.inkMuted.withOpacity(0.55)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
