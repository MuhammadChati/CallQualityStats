import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Design tokens for CallProgress.
///
/// The palette is deliberately close to the zinc / emerald scales used by
/// shadcn/ui and Tailwind (MIT licensed design tokens) so the app reads as a
/// modern SaaS dashboard rather than a default Material app.
class AppColors {
  AppColors._();

  static const emerald = Color(0xFF10B981);
  static const emeraldDeep = Color(0xFF059669);
  static const teal = Color(0xFF14B8A6);
  static const cyan = Color(0xFF22D3EE);
  static const sky = Color(0xFF38BDF8);
  static const violet = Color(0xFFA78BFA);
  static const amber = Color(0xFFF59E0B);
  static const rose = Color(0xFFF43F5E);
  static const slate = Color(0xFF94A3B8);

  /// Ordered categorical palette for charts.
  static const series = [emerald, sky, violet, amber, rose, teal, slate];

  static const brandGradient = LinearGradient(
    colors: [emerald, teal, cyan],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Surface colours that change between light and dark mode.
@immutable
class Surfaces extends ThemeExtension<Surfaces> {
  const Surfaces({
    required this.background,
    required this.card,
    required this.cardHover,
    required this.sidebar,
    required this.border,
    required this.muted,
    required this.subtle,
    required this.positive,
    required this.negative,
  });

  final Color background;
  final Color card;
  final Color cardHover;
  final Color sidebar;
  final Color border;

  /// Muted foreground text.
  final Color muted;

  /// Very low-contrast fill (chips, tracks, gridlines).
  final Color subtle;
  final Color positive;
  final Color negative;

  static const dark = Surfaces(
    background: Color(0xFF09090B),
    card: Color(0xFF111114),
    cardHover: Color(0xFF17171B),
    sidebar: Color(0xFF0C0C0F),
    border: Color(0xFF232329),
    muted: Color(0xFFA1A1AA),
    subtle: Color(0xFF1E1E24),
    positive: Color(0xFF34D399),
    negative: Color(0xFFFB7185),
  );

  static const light = Surfaces(
    background: Color(0xFFF7F8F8),
    card: Color(0xFFFFFFFF),
    cardHover: Color(0xFFF9FAFA),
    sidebar: Color(0xFFFFFFFF),
    border: Color(0xFFE4E4E7),
    muted: Color(0xFF71717A),
    subtle: Color(0xFFF1F2F3),
    positive: Color(0xFF059669),
    negative: Color(0xFFE11D48),
  );

  @override
  Surfaces copyWith() => this;

  @override
  Surfaces lerp(ThemeExtension<Surfaces>? other, double t) {
    if (other is! Surfaces) return this;
    return Surfaces(
      background: Color.lerp(background, other.background, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardHover: Color.lerp(cardHover, other.cardHover, t)!,
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      border: Color.lerp(border, other.border, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      subtle: Color.lerp(subtle, other.subtle, t)!,
      positive: Color.lerp(positive, other.positive, t)!,
      negative: Color.lerp(negative, other.negative, t)!,
    );
  }
}

extension ThemeX on BuildContext {
  Surfaces get surfaces => Theme.of(this).extension<Surfaces>()!;
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

class AppTheme {
  AppTheme._();

  /// Disabled in tests so no font files are fetched over the network.
  static bool useGoogleFonts = true;

  static const radius = 14.0;

  static ThemeData light() => _build(Brightness.light, Surfaces.light);
  static ThemeData dark() => _build(Brightness.dark, Surfaces.dark);

  static ThemeData _build(Brightness b, Surfaces s) {
    final isDark = b == Brightness.dark;
    final fg = isDark ? const Color(0xFFFAFAFA) : const Color(0xFF09090B);
    final scheme = ColorScheme(
      brightness: b,
      primary: isDark ? AppColors.emerald : AppColors.emeraldDeep,
      onPrimary: Colors.white,
      primaryContainer: AppColors.emerald.withValues(alpha: isDark ? .18 : .12),
      onPrimaryContainer: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46),
      secondary: AppColors.teal,
      onSecondary: Colors.white,
      tertiary: AppColors.sky,
      onTertiary: Colors.white,
      error: s.negative,
      onError: Colors.white,
      surface: s.card,
      onSurface: fg,
      onSurfaceVariant: s.muted,
      outline: s.border,
      outlineVariant: s.border,
      surfaceContainerHighest: s.subtle,
      surfaceContainerHigh: s.subtle,
      surfaceContainer: s.card,
      surfaceContainerLow: s.card,
      surfaceContainerLowest: s.background,
    );

    final base = ThemeData(brightness: b, useMaterial3: true);
    var textTheme = base.textTheme;
    if (useGoogleFonts) textTheme = GoogleFonts.interTextTheme(textTheme);
    textTheme = textTheme
        .apply(bodyColor: fg, displayColor: fg)
        .copyWith(
          headlineMedium: textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700, letterSpacing: -0.8, color: fg),
          headlineSmall: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700, letterSpacing: -0.5, color: fg),
          titleLarge: textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600, letterSpacing: -0.3, color: fg),
          titleMedium: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600, letterSpacing: -0.1, color: fg),
          titleSmall: textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w600, color: fg),
          bodySmall: textTheme.bodySmall?.copyWith(color: s.muted),
          labelSmall: textTheme.labelSmall
              ?.copyWith(color: s.muted, letterSpacing: 0.2),
        );

    final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: s.border));

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: s.background,
      canvasColor: s.background,
      textTheme: textTheme,
      extensions: [s],
      dividerColor: s.border,
      dividerTheme: DividerThemeData(color: s.border, space: 1, thickness: 1),
      splashFactory: InkSparkle.splashFactory,
      cardTheme: CardThemeData(
        color: s.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: s.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: s.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: s.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: s.card,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: s.card,
        surfaceTintColor: Colors.transparent,
        shape: shape,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF1F1F25) : const Color(0xFF18181B),
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        width: 420,
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: s.subtle.withValues(alpha: isDark ? .6 : 1),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: s.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: s.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        hintStyle: TextStyle(color: s.muted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          side: BorderSide(color: s.border),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: s.subtle,
        selectedColor: scheme.primaryContainer,
        side: BorderSide(color: s.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: textTheme.bodySmall?.copyWith(color: fg),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.primaryContainer,
          selectedForegroundColor: scheme.onPrimaryContainer,
          side: BorderSide(color: s.border),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((st) =>
            st.contains(WidgetState.selected) ? Colors.white : s.muted),
        trackColor: WidgetStateProperty.resolveWith((st) =>
            st.contains(WidgetState.selected) ? scheme.primary : s.subtle),
        trackOutlineColor: WidgetStateProperty.all(s.border),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF27272A) : const Color(0xFF18181B),
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: s.subtle,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      }),
    );
  }
}
