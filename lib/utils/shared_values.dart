/// Settings passed with --dart-define. 10.0.2.2 is the computer from the Android
/// emulator.
class SharedValues {
  /// Scheme + host + port of the backend, e.g. `https://api.example.com`.
  static const String apiHost = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );

  /// Base URL for the versioned REST API.
  static const String baseUrl = '$apiHost/api/v1';

  /// Password-reset endpoints live under the auth namespace on the backend.
  static const String baseForgot = '$baseUrl/auth/password-reset';

  /// Razorpay test key id, used if the server does not send one.
  static const String razorpayKeyId = String.fromEnvironment(
    'RAZORPAY_KEY_ID',
    defaultValue: '',
  );

  /// Web client id from Google, same as on the backend. Empty hides the button.
  static const String googleClientId =
      String.fromEnvironment('GOOGLE_CLIENT_ID');
}
