import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart';

/// Google's button, drawn by Google. In a browser nothing else gives the app
/// the ID token the server checks.
Widget googleWebButton({required bool dark, required double width}) =>
    renderButton(
      configuration: GSIButtonConfiguration(
        theme: dark ? GSIButtonTheme.filledBlack : GSIButtonTheme.outline,
        size: GSIButtonSize.large,
        shape: GSIButtonShape.pill,
        text: GSIButtonText.continueWith,
        logoAlignment: GSIButtonLogoAlignment.center,
        minimumWidth: width,
      ),
    );
