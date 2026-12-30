/// Route names, with the argument each one takes.
abstract final class AppRoutes {
  static const String splash = '/';
  static const String welcome = '/welcome';
  static const String signIn = '/sign-in';
  static const String signUp = '/sign-up';
  static const String forgotPassword = '/forgot-password';
  static const String home = '/home';

  /// `SavedCard?`: opens with that card chosen as the way to pay.
  /// `Account?`: opens with that bank account chosen.
  static const String addMoney = '/add-money';

  /// `PaymentCode?`: skips straight to the amount.
  static const String send = '/send';

  /// `Account?`: the bank account to move money to.
  static const String toBank = '/to-bank';

  /// `Account?`: the account to be paid into. Defaults to the wallet.
  static const String receive = '/receive';
  static const String scan = '/scan';
  static const String linkBank = '/link-bank';
  static const String addCard = '/add-card';

  /// `int`: the transaction's id.
  static const String transaction = '/transaction';

  static const String profile = '/profile';
  static const String changePassword = '/change-password';
  static const String deleteAccount = '/delete-account';
  static const String help = '/help';
}
