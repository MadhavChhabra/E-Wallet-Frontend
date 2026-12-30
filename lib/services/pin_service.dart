import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_ewallet/services/session.dart';

enum PinCheck { correct, wrong, locked }

/// The six-digit PIN that approves payments on this device.
///
/// Only a salted, stretched hash is stored. The PIN is checked on the device,
/// not by the server, so signing out clears it.
class PinService {
  PinService._();

  static final PinService instance = PinService._();

  static const int length = 6;
  static const int maxAttempts = 5;
  static const Duration lockout = Duration(seconds: 30);

  static const String _hashKey = 'pinHash';
  static const String _failsKey = 'pinFails';
  static const String _lockKey = 'pinLockedUntil';

  /// Where earlier versions kept the PIN as plain text.
  static const String _legacyKey = 'securityPin';

  static const int _rounds = 2000;

  Future<bool> hasPin() async {
    await _migrateLegacyPin();
    return await Session.storage.read(key: _hashKey) != null;
  }

  Future<void> setPin(String pin) async {
    final random = Random.secure();
    final salt =
        base64Url.encode(List.generate(16, (_) => random.nextInt(256)));
    await Session.storage
        .write(key: _hashKey, value: '$salt:${_hash(pin, salt)}');
    await _resetAttempts();
  }

  Future<PinCheck> check(String pin) async {
    if (await lockedFor() > Duration.zero) return PinCheck.locked;

    final stored = await Session.storage.read(key: _hashKey);
    final parts = stored?.split(':') ?? const [];
    if (parts.length == 2 && _hash(pin, parts[0]) == parts[1]) {
      await _resetAttempts();
      return PinCheck.correct;
    }

    final fails =
        (int.tryParse(await Session.storage.read(key: _failsKey) ?? '') ?? 0) +
            1;
    if (fails >= maxAttempts) {
      final until = DateTime.now().add(lockout).millisecondsSinceEpoch;
      await Session.storage.write(key: _lockKey, value: '$until');
      await Session.storage.write(key: _failsKey, value: '0');
      return PinCheck.locked;
    }
    await Session.storage.write(key: _failsKey, value: '$fails');
    return PinCheck.wrong;
  }

  Future<int> attemptsLeft() async =>
      maxAttempts -
      (int.tryParse(await Session.storage.read(key: _failsKey) ?? '') ?? 0);

  /// Time left before another attempt is allowed.
  Future<Duration> lockedFor() async {
    final until =
        int.tryParse(await Session.storage.read(key: _lockKey) ?? '') ?? 0;
    final left = until - DateTime.now().millisecondsSinceEpoch;
    // A clock moved backwards must not lock the user out for longer.
    return Duration(milliseconds: left.clamp(0, lockout.inMilliseconds));
  }

  Future<void> _resetAttempts() async {
    await Session.storage.delete(key: _failsKey);
    await Session.storage.delete(key: _lockKey);
  }

  Future<void> _migrateLegacyPin() async {
    final legacy = await Session.storage.read(key: _legacyKey);
    if (legacy == null) return;
    if (RegExp('^\\d{$length}\$').hasMatch(legacy)) await setPin(legacy);
    await Session.storage.delete(key: _legacyKey);
  }

  static String _hash(String pin, String salt) {
    final hmac = Hmac(sha256, utf8.encode(pin));
    var block = hmac.convert(utf8.encode(salt)).bytes;
    for (var i = 1; i < _rounds; i++) {
      block = hmac.convert(block).bytes;
    }
    return base64Url.encode(block);
  }
}
