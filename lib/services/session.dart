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
    // Last, so nobody counts as signed in before all of it is saved.
    _user = user;
  }

  /// Whether the saved session is still this one. Browser tabs share it, so
  /// signing out in another tab has to end it here too.
  Future<bool> stillSignedIn() async => await _readSaved() != null;

  /// Takes over tokens another tab has renewed, which ends the ones held here.
  Future<bool> adoptSavedTokens() async {
    final saved = await _readSaved();
    if (saved == null) return false;
    _access = saved.$1;
    _refresh = saved.$2;
    return true;
  }

  /// The saved tokens, or null after leaving if they are gone or belong to
  /// someone else. What is saved then isn't ours to delete.
  Future<(String, String)?> _readSaved() async {
    final id = _user?.id;
    if (id == null) return null;
    try {
      final access = await storage.read(key: 'token');
      final refresh = await storage.read(key: 'refreshToken');
      final raw = await storage.read(key: 'user');
      final json = raw == null ? null : jsonDecode(raw);
      if (access != null &&
          refresh != null &&
          json is Map<String, dynamic> &&
          AppUser.fromJson(json)?.id == id) {
        return (access, refresh);
      }
    } catch (_) {
      // Unreadable is as good as gone.
    }
    if (_user?.id != id) return null;
    _forget();
    onExpired?.call();
    return null;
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
    _forget();
    try {
      await storage.deleteAll();
    } catch (_) {
      // Nothing readable was stored.
    }
  }

  void _forget() {
    _access = null;
    _refresh = null;
    _user = null;
    onCleared?.call();
  }
}
