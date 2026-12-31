import 'package:flutter/foundation.dart';
import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/models/txn.dart';
import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/services/session.dart';
import 'package:flutter_ewallet/utils/api_config.dart';
import 'package:flutter_ewallet/utils/iban.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Signing in, signing up and passwords.
class AuthService {
  AuthService._();

  /// Google sign-in appears once a client id is configured.
  static bool get googleEnabled => ApiConfig.googleClientId.isNotEmpty;

  /// The server accepts only tokens issued for the web client id, so phones
  /// name it as the server they are asking on behalf of.
  static final GoogleSignIn _google = GoogleSignIn(
    scopes: const ['email', 'profile'],
    clientId: kIsWeb ? ApiConfig.googleClientId : null,
    serverClientId: kIsWeb ? null : ApiConfig.googleClientId,
  );

  static Future<void> signIn(String username, String password) async {
    try {
      await _open('/auth/login', {
        // Sign-up saves usernames in lower case.
        'username': username.trim().toLowerCase(),
        'password': password,
      });
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        throw ApiException(
          'That username and password don\'t match. Check both and try again.',
          statusCode: 401,
        );
      }
      rethrow;
    }
  }

  /// Opens a throwaway account that already has money and activity.
  static Future<void> startDemo() => _open('/auth/demo', {});

  /// Opens a second demo account for a demo user to pay, since they have no
  /// friends here yet. This session is not affected.
  static Future<PaymentCode> createPracticeFriend() async {
    final friend =
        (await HttpService.postPublic('/auth/demo', {}))['data'] as Map;
    final response = await HttpService.getAs(
        '${friend['token']}', '/bank-accounts/users/${friend['id']}');
    final accounts = [
      for (final raw in response['data'] as List)
        if (raw is Map<String, dynamic>) Account.fromJson(raw)
    ].whereType<Account>().toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return PaymentCode(iban: accounts.first.iban, name: Txn.practiceFriend);
  }

  /// Creates the account, then signs in with it.
  static Future<void> signUp({
    required String firstName,
    required String lastName,
    required String email,
    required String username,
    required String password,
  }) async {
    await HttpService.postPublic('/auth/signup', {
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'username': username,
      'password': password,
    });
    try {
      await signIn(username, password);
    } on ApiException {
      throw ApiException(
        'Your wallet is ready, but we couldn\'t sign you in. '
        'Go to Sign in and use your new password.',
      );
    }
  }

  /// Accounts chosen with Google's own button, the only way on the web.
  static Stream<GoogleSignInAccount?> get googleAccounts =>
      _google.onCurrentUserChanged;

  /// Opens Google's account picker on a phone. Null if the user closed it.
  static Future<GoogleSignInAccount?> pickGoogleAccount() => _google.signIn();

  static Future<void> signInWithGoogle(GoogleSignInAccount account) async {
    try {
      final idToken = (await account.authentication).idToken;
      if (idToken == null || idToken.isEmpty) {
        throw ApiException('Google didn\'t confirm your account. Try again.');
      }
      await _open('/auth/oauth/google', {'idToken': idToken});
    } catch (_) {
      // Otherwise choosing the same account again would do nothing.
      await _leaveGoogle();
      rethrow;
    }
  }

  static Future<void> _open(String path, Map<String, dynamic> body) async {
    final response = await HttpService.postPublic(path, body);
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw ApiException('Sign-in didn\'t complete. Please try again.');
    }
    try {
      await Session.instance.start(data);
    } on FormatException {
      throw ApiException('Sign-in didn\'t complete. Please try again.');
    }
  }

  static Future<void> requestPasswordCode(String email) =>
      HttpService.postPublic('/auth/password-reset/request', {'email': email});

  static Future<void> verifyPasswordCode(String email, String code) =>
      HttpService.postPublic(
          '/auth/password-reset/verify', {'email': email, 'otp': code});

  static Future<void> resetPassword(
    String email,
    String code,
    String newPassword,
  ) =>
      HttpService.postPublic('/auth/password-reset/confirm',
          {'email': email, 'otp': code, 'newPassword': newPassword});

  static Future<void> changePassword(String current, String next) async {
    await HttpService.put('/users/me/change-password',
        {'currentPassword': current, 'newPassword': next});

    // The server ends every session when the password changes. Renew this one
    // so the user stays signed in here, and keeps their PIN.
    final username = Session.instance.user?.username;
    try {
      final response = await HttpService.postPublic(
          '/auth/login', {'username': username, 'password': next});
      final data = response['data'];
      if (data is Map) {
        await Session.instance.updateTokens(
          access: '${data['token']}',
          refresh: data['refreshToken']?.toString(),
        );
      }
    } on ApiException {
      // The password did change; they'll be asked to sign in again later.
    }
  }

  /// Ends the session here and, when reachable, on the server.
  static Future<void> signOut() async {
    try {
      await HttpService.post('/auth/logout', {})
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      // Offline: the device still forgets the session.
    }
    await _leaveGoogle();
    await Session.instance.clear();
  }

  /// Closes the account for good and forgets it on this device. [password] is
  /// null for people who never had one.
  static Future<void> deleteAccount(String? password) async {
    await HttpService.delete('/users/me',
        body: {if (password != null) 'password': password});
    await _leaveGoogle();
    await Session.instance.clear();
  }

  static Future<void> _leaveGoogle() async {
    if (!googleEnabled) return;
    try {
      await _google.signOut();
    } catch (_) {
      // Never signed in with Google.
    }
  }
}
