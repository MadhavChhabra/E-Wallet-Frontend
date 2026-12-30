/// The signed-in person.
class AppUser {
  const AppUser({
    required this.id,
    required this.username,
    this.firstName,
    this.lastName,
    this.email,
    this.photoUrl,
    bool? hasPassword,
  }) : _hasPassword = hasPassword;

  final int id;
  final String username;
  final String? firstName;
  final String? lastName;
  final String? email;

  /// Absolute URL of the profile photo, if one is set.
  final String? photoUrl;

  final bool? _hasPassword;

  bool get isDemo => username.startsWith('demo_');

  /// False for people who came in through Google or the demo.
  bool get hasPassword => _hasPassword ?? !isDemo;

  String get displayName {
    final full = [firstName, lastName]
        .whereType<String>()
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .join(' ');
    return full.isEmpty ? username : full;
  }

  String get greetingName {
    final first = firstName?.trim() ?? '';
    return first.isEmpty ? username : first;
  }

  AppUser copyWith({String? email, String? photoUrl, bool? hasPassword}) =>
      AppUser(
        id: id,
        username: username,
        firstName: firstName,
        lastName: lastName,
        email: email ?? this.email,
        photoUrl: photoUrl ?? this.photoUrl,
        hasPassword: hasPassword ?? _hasPassword,
      );

  static AppUser? fromJson(Map<String, dynamic> json) {
    final id = int.tryParse('${json['id']}');
    final username = json['username']?.toString();
    if (id == null || username == null) return null;
    return AppUser(
      id: id,
      username: username,
      firstName: json['firstName']?.toString(),
      lastName: json['lastName']?.toString(),
      email: json['email']?.toString(),
    );
  }
}
