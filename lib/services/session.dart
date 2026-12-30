import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_ewallet/models/app_user.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:jwt_decoder/jwt_decoder.dart';

/// Who is signed in on this device, and their tokens.
class Session {
  Session._();

  static final Session instance = Session._();

  static const FlutterSecureStorage storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  String? _access;
  String? _refresh;
  AppUser? _user;

  /// Set by the app: leaves the signed-in screens after the server ends the
  /// session.
  VoidCallback? onExpired;

  /// Set by the app: drops everything cached for the previous user.
  VoidCallback? onCleared;

  String? get accessToken => _access;
  String? get refreshToken => _refresh;
  AppUser? get user => _user;
  bool get isSignedIn => _refresh != null && _user != null;

  bool get accessTokenExpired {
    final token = _access;
    if (token == null) return true;
    try {
      return JwtDecoder.isExpired(token);
    } on FormatException {
      return true;
    }
  }

  /// Reads the saved session. Returns whether someone is signed in.
  Future<bool> restore() async {
    try {
      _access = await storage.read(key: 'token');
      _refresh = await storage.read(key: 'refreshToken');
      final raw = await storage.read(key: 'user');
      final json = raw == null ? null : jsonDecode(raw);
      _user = json is Map<String, dynamic> ? AppUser.fromJson(json) : null;
    } catch (_) {
      // Unreadable storage (a restored backup, say) means signing in again.
      await clear();
    }
    return isSignedIn;
  }

  /// Saves the response of sign-in, sign-up or the demo.
  Future<void> start(Map<String, dynamic> data) async {
    final user = AppUser.fromJson(data);
    final access = data['token']?.toString() ?? '';
    final refresh = data['refreshToken']?.toString() ?? '';
    if (user == null || access.isEmpty || refresh.isEmpty) {
      throw const FormatException('Incomplete sign-in response');
    }
    await clear();
    _user = user;
    await updateTokens(access: access, refresh: refresh);
    await storage.write(
      key: 'user',
      value: jsonEncode({
        'id': user.id,
        'username': user.username,
        'firstName': user.firstName,
        'lastName': user.lastName,
        'email': user.email,
      }),
    );
  }

  Future<void> updateTokens({required String access, String? refresh}) async {
    _access = access;
    await storage.write(key: 'token', value: access);
    if (refresh != null && refresh.isNotEmpty) {
      _refresh = refresh;
      await storage.write(key: 'refreshToken', value: refresh);
    }
  }

  void updateUser(AppUser user) => _user = user;

  Future<void> expire() async {
    if (_refresh == null && _user == null) return;
    await clear();
    onExpired?.call();
  }

  /// Forgets the user, their tokens and their PIN on this device.
  Future<void> clear() async {
    _access = null;
    _refresh = null;
    _user = null;
    onCleared?.call();
    try {
      await storage.deleteAll();
    } catch (_) {
      // Nothing readable was stored.
    }
  }
}
