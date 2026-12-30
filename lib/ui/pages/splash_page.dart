import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_ewallet/app_routes.dart';
import 'package:flutter_ewallet/services/session.dart';
import 'package:flutter_ewallet/services/wallet_store.dart';
import 'package:flutter_ewallet/ui/widgets/brand.dart';
import 'package:flutter_ewallet/ui/widgets/controls.dart';
import 'package:flutter_ewallet/utils/theme.dart';
import 'package:local_auth/error_codes.dart' as auth_error;
import 'package:local_auth/local_auth.dart';

/// Decides where to start: the welcome screen, or, for someone already signed
/// in, a device unlock and then home.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  bool _needsUnlock = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final signedIn = await Session.instance.restore();
    if (!mounted) return;
    if (!signedIn) {
      Navigator.pushReplacementNamed(context, AppRoutes.welcome);
      return;
    }
    await _unlock();
  }

  Future<void> _unlock() async {
    setState(() => _needsUnlock = false);
    final unlocked = await _confirmOwner();
    if (!mounted) return;
    if (!unlocked) {
      setState(() => _needsUnlock = true);
      return;
    }
    WalletStore.instance.refresh();
    Navigator.pushReplacementNamed(context, AppRoutes.home);
  }

  /// Uses the phone's own screen lock. A phone with none set up goes straight
  /// in, and so does the web, but failed or blocked attempts do not.
  Future<bool> _confirmOwner() async {
    if (kIsWeb) return true;
    final auth = LocalAuthentication();
    try {
      if (!await auth.isDeviceSupported()) return true;
      return await auth.authenticate(
        localizedReason: 'Unlock your wallet',
        options: const AuthenticationOptions(stickyAuth: true),
      );
    } on PlatformException catch (e) {
      return const {
        auth_error.notAvailable,
        auth_error.notEnrolled,
        auth_error.passcodeNotSet,
        auth_error.otherOperatingSystem,
      }.contains(e.code);
    } on MissingPluginException {
      return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: _needsUnlock
                    ? const BrandLogo(size: 40)
                    : const DiscProgress(size: 56),
              ),
            ),
            if (_needsUnlock)
              Padding(
                padding: const EdgeInsets.all(Space.gutter),
                child: AppButton(
                  label: 'Unlock',
                  icon: Icons.lock_open_rounded,
                  onPressed: _unlock,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
