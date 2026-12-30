import 'package:flutter/material.dart';
import 'package:flutter_ewallet/models/account.dart';
import 'package:flutter_ewallet/models/app_user.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// Initials on a tint picked from the name, so a person keeps their colour.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar(this.name, {super.key, this.size = 44, this.imageUrl});

  final String name;
  final double size;
  final String? imageUrl;

  static String initialsOf(String name) {
    final words = name
        .replaceAll(RegExp(r'[_\-.]+'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    final first = words.first.characters.first;
    final last = words.length > 1 ? words.last.characters.first : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (background, foreground) = switch (name.hashCode % 3) {
      0 => (c.brandSoft, c.brandText),
      1 => (Color.alphaBlend(c.sky.withOpacity(0.22), c.surface), c.ink),
      _ => (Color.alphaBlend(c.pink.withOpacity(0.14), c.surface), c.ink),
    };
    final initials = Center(
      child: Text(
        initialsOf(name),
        textScaler: TextScaler.noScaling,
        style: context.type.labelStrong
            .copyWith(fontSize: size * 0.36, height: 1, color: foreground),
      ),
    );

    return ExcludeSemantics(
      child: ClipOval(
        child: Container(
          width: size,
          height: size,
          color: background,
          child: imageUrl == null
              ? initials
              : Image.network(
                  imageUrl!,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => initials,
                  loadingBuilder: (_, child, progress) =>
                      progress == null ? child : initials,
                ),
        ),
      ),
    );
  }
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar(this.user, {super.key, this.size = 44});

  final AppUser? user;
  final double size;

  @override
  Widget build(BuildContext context) => PersonAvatar(
        user?.displayName ?? '',
        imageUrl: user?.photoUrl,
        size: size,
      );
}

/// The wallet's purse icon, or a bank's coloured initials.
class AccountTile extends StatelessWidget {
  const AccountTile(this.account, {super.key, this.size = 44});

  final Account account;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (account.isWallet) {
      return IconTile(
        Icons.account_balance_wallet_rounded,
        size: size,
        background: c.brand,
        foreground: c.onBrand,
      );
    }
    final bank = account.bank;
    if (bank == null) {
      return IconTile(Icons.account_balance_rounded, size: size);
    }
    return BankTile(initials: bank.initials, color: bank.color, size: size);
  }
}

class BankTile extends StatelessWidget {
  const BankTile({
    super.key,
    required this.initials,
    required this.color,
    this.size = 44,
  });

  final String initials;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(size * 0.32),
          ),
          child: Text(
            initials,
            textScaler: TextScaler.noScaling,
            style: context.type.labelStrong.copyWith(
              color: Colors.white,
              height: 1,
              fontSize: size * (initials.length > 2 ? 0.28 : 0.34),
            ),
          ),
        ),
      );
}
