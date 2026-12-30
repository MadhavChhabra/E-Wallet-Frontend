import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Spacing scale. Every gap and inset in the app comes from here.
abstract final class Space {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 28;

  /// Left and right page margin.
  static const double gutter = 20;

  /// Widest a phone layout may grow on tablets and foldables.
  static const double maxContentWidth = 520;
}

/// Corner radii: controls are tighter than the surfaces that hold them.
abstract final class Corner {
  static const double control = 16;
  static const double card = 22;
  static const double sheet = 28;
}

/// Timing for state changes. Everything eases out; nothing bounces.
abstract final class Motion {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration base = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 620);
  static const Curve curve = Curves.easeOutCubic;

  /// Honours the system "reduce motion" setting.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.maybeDisableAnimationsOf(context) == true
          ? Duration.zero
          : duration;
}

/// The palette, resolved for light or dark. Read it with `context.colors`.
///
/// The three disc colours come from the logo. Indigo is the only action colour;
/// green means money arriving, and nothing else.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.line,
    required this.ink,
    required this.inkMuted,
    required this.brand,
    required this.onBrand,
    required this.brandText,
    required this.brandSoft,
    required this.hero,
    required this.onHeroMuted,
    required this.sky,
    required this.pink,
    required this.positive,
    required this.positiveSoft,
    required this.danger,
    required this.dangerSoft,
    required this.chartIn,
    required this.chartOut,
  });

  /// Page background.
  final Color bg;

  /// Cards, sheets and the navigation bar.
  final Color surface;

  /// Inputs, chips, keypad keys and icon tiles.
  final Color surfaceAlt;

  /// Hairline dividers and borders.
  final Color line;

  final Color ink;
  final Color inkMuted;

  /// Filled buttons and the selected state.
  final Color brand;
  final Color onBrand;

  /// Brand-coloured text and icons on [bg] or [surface].
  final Color brandText;
  final Color brandSoft;

  /// The balance card, and secondary text on it.
  final Color hero;
  final Color onHeroMuted;

  final Color sky;
  final Color pink;

  final Color positive;
  final Color positiveSoft;
  final Color danger;
  final Color dangerSoft;

  /// Bars for money in and money out. Checked for contrast on [surface] and
  /// for telling apart with colour blindness, in each mode.
  final Color chartIn;
  final Color chartOut;

  static const light = AppColors(
    bg: Color(0xffF4F5FC),
    surface: Color(0xffFFFFFF),
    surfaceAlt: Color(0xffE9EBF8),
    line: Color(0xffE0E3F3),
    ink: Color(0xff14163A),
    inkMuted: Color(0xff575C80),
    brand: Color(0xff5142E6),
    onBrand: Color(0xffFFFFFF),
    brandText: Color(0xff4435D6),
    brandSoft: Color(0xffE7E4FF),
    hero: Color(0xff4636DC),
    onHeroMuted: Color(0xffD9D5FF),
    sky: Color(0xff53C1F9),
    pink: Color(0xffFF2566),
    positive: Color(0xff0A7551),
    positiveSoft: Color(0xffDDF5EB),
    danger: Color(0xffC4174C),
    dangerSoft: Color(0xffFFE3EB),
    chartIn: Color(0xff0E9468),
    chartOut: Color(0xff5142E6),
  );

  static const dark = AppColors(
    bg: Color(0xff0B0C1E),
    surface: Color(0xff15172D),
    surfaceAlt: Color(0xff20233F),
    line: Color(0xff2A2E4E),
    ink: Color(0xffF0F1FF),
    inkMuted: Color(0xffA2A7CC),
    brand: Color(0xff6455F0),
    onBrand: Color(0xffFFFFFF),
    brandText: Color(0xffA8A0FF),
    brandSoft: Color(0xff272457),
    hero: Color(0xff4B3BDD),
    onHeroMuted: Color(0xffD9D5FF),
    sky: Color(0xff53C1F9),
    pink: Color(0xffFF4D83),
    positive: Color(0xff4FD3A0),
    positiveSoft: Color(0xff12362D),
    danger: Color(0xffFF7A9D),
    dangerSoft: Color(0xff3F1A2B),
    chartIn: Color(0xff22A67A),
    chartOut: Color(0xff7B6EF6),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      bg: mix(bg, other.bg),
      surface: mix(surface, other.surface),
      surfaceAlt: mix(surfaceAlt, other.surfaceAlt),
      line: mix(line, other.line),
      ink: mix(ink, other.ink),
      inkMuted: mix(inkMuted, other.inkMuted),
      brand: mix(brand, other.brand),
      onBrand: mix(onBrand, other.onBrand),
      brandText: mix(brandText, other.brandText),
      brandSoft: mix(brandSoft, other.brandSoft),
      hero: mix(hero, other.hero),
      onHeroMuted: mix(onHeroMuted, other.onHeroMuted),
      sky: mix(sky, other.sky),
      pink: mix(pink, other.pink),
      positive: mix(positive, other.positive),
      positiveSoft: mix(positiveSoft, other.positiveSoft),
      danger: mix(danger, other.danger),
      dangerSoft: mix(dangerSoft, other.dangerSoft),
      chartIn: mix(chartIn, other.chartIn),
      chartOut: mix(chartOut, other.chartOut),
    );
  }
}

/// Type scale. Read it with `context.type`; colours default to [AppColors.ink].
@immutable
class AppType {
  const AppType(this._colors);

  final AppColors _colors;

  /// Bundled with the app, so text never flashes in a fallback font.
  static const String fontFamily = 'Poppins';

  static TextStyle _font(double size, FontWeight weight, double height,
          {double spacing = 0}) =>
      TextStyle(
        fontFamily: fontFamily,
        leadingDistribution: TextLeadingDistribution.even,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: spacing,
      );

  /// The amount being typed on a payment screen.
  TextStyle get amount =>
      _font(48, FontWeight.w600, 1.1, spacing: -1).copyWith(color: _colors.ink);

  /// Balances and receipt totals.
  TextStyle get balance => _font(34, FontWeight.w600, 1.15, spacing: -0.6)
      .copyWith(color: _colors.ink);

  /// Page titles.
  TextStyle get title => _font(24, FontWeight.w600, 1.25, spacing: -0.3)
      .copyWith(color: _colors.ink);

  /// Section headings and app-bar titles.
  TextStyle get heading =>
      _font(17, FontWeight.w600, 1.3).copyWith(color: _colors.ink);

  /// List-row titles, buttons and input text.
  TextStyle get label =>
      _font(15, FontWeight.w500, 1.35).copyWith(color: _colors.ink);

  /// Button text and names that lead a row.
  TextStyle get labelStrong =>
      _font(15, FontWeight.w600, 1.35).copyWith(color: _colors.ink);

  /// Paragraphs.
  TextStyle get body =>
      _font(14, FontWeight.w400, 1.5).copyWith(color: _colors.ink);

  /// Money in lists and tables: digits line up between rows.
  TextStyle get figure => _font(15, FontWeight.w600, 1.35).copyWith(
        color: _colors.ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Supporting text under a title or row.
  TextStyle get caption =>
      _font(12.5, FontWeight.w400, 1.4).copyWith(color: _colors.inkMuted);
}

extension AppThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  AppType get type => AppType(colors);
}

ThemeData buildAppTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final c = isDark ? AppColors.dark : AppColors.light;
  final type = AppType(c);

  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.light.brand,
    brightness: brightness,
  ).copyWith(
    primary: c.brand,
    onPrimary: c.onBrand,
    primaryContainer: c.brandSoft,
    onPrimaryContainer: c.brandText,
    surface: c.surface,
    onSurface: c.ink,
    onSurfaceVariant: c.inkMuted,
    outline: c.line,
    outlineVariant: c.line,
    error: c.danger,
    surfaceTint: Colors.transparent,
  );

  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Corner.control),
  );

  OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(Corner.control),
        borderSide: BorderSide(color: color, width: width),
      );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [c],
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    dividerColor: c.line,
    splashFactory: InkSparkle.splashFactory,
    splashColor: c.brand.withOpacity(0.08),
    highlightColor: c.brand.withOpacity(0.05),
    hoverColor: c.brand.withOpacity(0.04),
    focusColor: c.brand.withOpacity(0.10),
    fontFamily: AppType.fontFamily,
    iconTheme: IconThemeData(color: c.ink, size: 22),
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.ink,
      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: type.heading,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: c.surface,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.brand,
        foregroundColor: c.onBrand,
        disabledBackgroundColor: c.surfaceAlt,
        disabledForegroundColor: c.inkMuted,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: Space.xl),
        textStyle: type.labelStrong,
        shape: controlShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.ink,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: Space.xl),
        side: BorderSide(color: c.line, width: 1.2),
        textStyle: type.labelStrong,
        shape: controlShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.brandText,
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: Space.md),
        textStyle: type.labelStrong.copyWith(fontSize: 14),
        shape: controlShape,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: Space.lg, vertical: 15),
      hintStyle: type.label
          .copyWith(color: c.inkMuted, fontWeight: FontWeight.w400),
      helperStyle: type.caption,
      helperMaxLines: 2,
      errorStyle: type.caption.copyWith(color: c.danger),
      errorMaxLines: 3,
      prefixIconColor: c.inkMuted,
      suffixIconColor: c.inkMuted,
      border: inputBorder(c.line),
      enabledBorder: inputBorder(c.line),
      focusedBorder: inputBorder(c.brand, 1.6),
      errorBorder: inputBorder(c.danger),
      focusedErrorBorder: inputBorder(c.danger, 1.6),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.brand,
      selectionColor: c.brand.withOpacity(0.24),
      selectionHandleColor: c.brand,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.surface,
      selectedColor: c.brandSoft,
      disabledColor: c.surfaceAlt,
      side: BorderSide(color: c.line),
      labelStyle: type.caption
          .copyWith(color: c.ink, fontSize: 13, fontWeight: FontWeight.w500),
      padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 6),
      showCheckmark: false,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      modalBackgroundColor: c.surface,
      elevation: 0,
      modalElevation: 0,
      modalBarrierColor: const Color(0xff05061A).withOpacity(0.55),
      showDragHandle: true,
      dragHandleColor: c.line,
      constraints: const BoxConstraints(maxWidth: Space.maxContentWidth),
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(Corner.sheet)),
      ),
    ),
    dialogTheme: DialogTheme(
      backgroundColor: c.surface,
      elevation: 0,
      titleTextStyle: type.heading,
      contentTextStyle: type.body.copyWith(color: c.inkMuted),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corner.card),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.brand,
      linearTrackColor: c.surfaceAlt,
    ),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(c.inkMuted.withOpacity(0.35)),
      thickness: const WidgetStatePropertyAll(4),
      radius: const Radius.circular(4),
    ),
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final platform in TargetPlatform.values)
          platform: const _SlideFadeTransitions(),
      },
    ),
  );
}

/// One transition for every route: the new page slides a short way in while
/// the old one eases back, so forward and back feel like opposite directions.
class _SlideFadeTransitions extends PageTransitionsBuilder {
  const _SlideFadeTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) return child;

    // One page is gone before the next appears, so the two never show through
    // each other.
    final enter =
        CurvedAnimation(parent: animation, curve: const Interval(0.3, 1));
    final leave = CurvedAnimation(
        parent: secondaryAnimation, curve: const Interval(0, 0.3));

    return FadeTransition(
      opacity: enter,
      child: SlideTransition(
        position: Tween(begin: const Offset(0.06, 0), end: Offset.zero)
            .animate(CurvedAnimation(parent: animation, curve: Motion.curve)),
        child: ColoredBox(
          color: context.colors.bg,
          child: FadeTransition(
            opacity: ReverseAnimation(leave),
            child: child,
          ),
        ),
      ),
    );
  }
}
