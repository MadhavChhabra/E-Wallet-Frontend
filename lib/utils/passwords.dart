/// What is wrong with a new password, or null if it will do.
String? newPasswordProblem(String? value) {
  final text = value ?? '';
  if (text.length < 6) return 'Use at least 6 characters';
  // The server drops spaces at either end when signing in, so a password with
  // one could be saved but never used.
  return text == text.trim() ? null : 'Don\'t start or end with a space';
}
