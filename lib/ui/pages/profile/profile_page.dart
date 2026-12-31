import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/models/app_user.dart';
import 'package:flutter_ewallet/services/auth_service.dart';
import 'package:flutter_ewallet/services/http_service.dart';
import 'package:flutter_ewallet/services/pin_service.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/pages/pin/pin_page.dart';
import 'package:flutter_ewallet/ui/pages/profile/crop_photo_page.dart';
import 'package:flutter_ewallet/ui/widgets/avatars.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/ui/widgets/feedback.dart';
import 'package:flutter_ewallet/ui/widgets/layout.dart';
import 'package:flutter_ewallet/utils/theme.dart';
import 'package:image_picker/image_picker.dart';

/// Who is signed in, their photo, security settings, help and sign-out.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool? _hasPin;
  bool _pickingPhoto = false;
  bool _uploading = false;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    _readPin();
  }

  Future<void> _readPin() async {
    final hasPin = await PinService.instance.hasPin();
    if (mounted) setState(() => _hasPin = hasPin);
  }

  Future<void> _changePin() async {
    await setUpPin(context);
    if (mounted) await _readPin();
  }

  Future<void> _changePhoto() async {
    if (_pickingPhoto) return;
    _pickingPhoto = true;
    try {
      final file = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 1600);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final cropped = await Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(builder: (_) => CropPhotoPage(bytes: bytes)),
      );
      if (cropped == null || !mounted) return;
      setState(() => _uploading = true);
      await WalletStore.instance.setPhoto(cropped);
      if (mounted) showMessage(context, 'Photo updated');
    } catch (e) {
      if (!mounted) return;
      showMessage(
        context,
        e is ApiException
            ? e.message
            : 'Couldn\'t use that photo. Please try another.',
        error: true,
      );
    } finally {
      _pickingPhoto = false;
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _signOut(AppUser? user) async {
    if (_signingOut) return;
    final ok = await confirmAction(
      context,
      title: 'Sign out?',
      message: (user?.isDemo ?? false)
          ? 'This demo account and its activity can\'t be opened again.'
          : (user?.hasPassword ?? true)
              ? 'You\'ll need your password to sign back in, and you\'ll choose '
                  'a new PIN.'
              : 'Sign back in with Google whenever you like. You\'ll choose a '
                  'new PIN.',
      confirmLabel: 'Sign out',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _signingOut = true);
    final navigator = Navigator.of(context);
    await AuthService.signOut();
    await navigator.pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
  }

  Widget _photo(AppUser? user) {
    final c = context.colors;
    return Center(
      child: Tooltip(
        message: 'Change photo',
        child: Semantics(
          button: true,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _changePhoto,
            child: SizedBox.square(
              dimension: 96,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  ProfileAvatar(user, size: 88),
                  if (_uploading)
                    const Positioned.fill(
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        semanticsLabel: 'Uploading photo',
                      ),
                    ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: IconTile(
                      Icons.photo_camera_rounded,
                      size: 32,
                      background: c.brand,
                      foreground: c.onBrand,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _identity(String text, TextStyle style) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: style,
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: WalletStore.instance,
      builder: (context, _) {
        final user = WalletStore.instance.user;
        final email = user?.email ?? '';
        final hasPin = _hasPin;
        final c = context.colors;
        final t = context.type;
        final muted = t.body.copyWith(color: c.inkMuted);
        return FormPage(
          title: 'Profile',
          children: [
            _photo(user),
            const SizedBox(height: Space.md),
            if (user != null) ...[
              _identity(user.displayName, t.title),
              _identity('@${user.username}', muted),
              if (email.isNotEmpty) _identity(email, muted),
            ],
            const SizedBox(height: Space.xl),
            const SectionHeader('Security'),
            AppCard.rows(
              children: [
                AppRow(
                  leading: const IconTile(Icons.pin_rounded),
                  title: 'Payment PIN',
                  subtitle: hasPin == null
                      ? null
                      : (hasPin ? 'Change your six-digit PIN' : 'Set up'),
                  onTap: _changePin,
                ),
                if (user?.hasPassword ?? true)
                  AppRow(
                    leading: const IconTile(Icons.password_rounded),
                    title: 'Password',
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.changePassword),
                  ),
              ],
            ),
            const SizedBox(height: Space.xl),
            const SectionHeader('Support'),
            AppCard.rows(
              children: [
                AppRow(
                  leading: const IconTile(Icons.help_outline_rounded),
                  title: 'Help',
                  onTap: () => Navigator.pushNamed(context, AppRoutes.help),
                ),
              ],
            ),
            const SizedBox(height: Space.xl),
            AppCard.rows(
              children: [
                AppRow(
                  leading: IconTile(
                    Icons.logout_rounded,
                    background: c.dangerSoft,
                    foreground: c.danger,
                  ),
                  title: 'Sign out',
                  subtitle: _signingOut ? 'Signing out' : null,
                  danger: true,
                  onTap: () => _signOut(user),
                ),
                AppRow(
                  leading: IconTile(
                    Icons.person_remove_rounded,
                    background: c.dangerSoft,
                    foreground: c.danger,
                  ),
                  title: 'Delete account',
                  danger: true,
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.deleteAccount),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
