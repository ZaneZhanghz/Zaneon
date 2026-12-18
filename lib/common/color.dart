import 'dart:math';

import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

extension ColorExtension on Color {
  Color get opacity80 {
    return withAlpha(204);
  }

  Color get opacity60 {
    return withAlpha(153);
  }

  Color get opacity50 {
    return withAlpha(128);
  }

  Color get opacity38 {
    return withAlpha(97);
  }

  Color get opacity30 {
    return withAlpha(77);
  }

  Color get opacity12 {
    return withAlpha(31);
  }

  Color get opacity15 {
    return withAlpha(38);
  }

  Color get opacity10 {
    return withAlpha(15);
  }

  Color get opacity3 {
    return withAlpha(76);
  }

  Color get opacity0 {
    return withAlpha(0);
  }

  int get value32bit {
    return _floatToInt8(a) << 24 |
        _floatToInt8(r) << 16 |
        _floatToInt8(g) << 8 |
        _floatToInt8(b) << 0;
  }

  int get alpha8bit => (0xff000000 & value32bit) >> 24;

  int get red8bit => (0x00ff0000 & value32bit) >> 16;

  int get green8bit => (0x0000ff00 & value32bit) >> 8;

  int get blue8bit => (0x000000ff & value32bit) >> 0;

  int _floatToInt8(double x) {
    return (x * 255.0).round() & 0xff;
  }

  Color lighten([double amount = 10]) {
    if (amount <= 0) return this;
    if (amount > 100) return Colors.white;
    final HSLColor hsl = this == const Color(0xFF000000)
        ? HSLColor.fromColor(this).withSaturation(0)
        : HSLColor.fromColor(this);
    return hsl
        .withLightness(min(1, max(0, hsl.lightness + amount / 100)))
        .toColor();
  }

  String get hex {
    final value = toARGB32();
    final red = (value >> 16) & 0xFF;
    final green = (value >> 8) & 0xFF;
    final blue = value & 0xFF;
    return '#${red.toRadixString(16).padLeft(2, '0')}'
            '${green.toRadixString(16).padLeft(2, '0')}'
            '${blue.toRadixString(16).padLeft(2, '0')}'
        .toUpperCase();
  }

  Color darken([int amount = 10]) {
    if (amount <= 0) return this;
    if (amount > 100) return Colors.black;
    final HSLColor hsl = HSLColor.fromColor(this);
    return hsl
        .withLightness(min(1, max(0, hsl.lightness - amount / 100)))
        .toColor();
  }

  Color blendDarken(BuildContext context, {double factor = 0.1}) {
    final brightness = Theme.of(context).brightness;
    return Color.lerp(
      this,
      brightness == Brightness.dark ? Colors.white : Colors.black,
      factor,
    )!;
  }

  Color blendLighten(BuildContext context, {double factor = 0.1}) {
    final brightness = Theme.of(context).brightness;
    return Color.lerp(
      this,
      brightness == Brightness.dark ? Colors.black : Colors.white,
      factor,
    )!;
  }
}

extension ColorToneExtension on Color {
  Color mistOn(Color page) {
    final hct = Hct.fromInt(toARGB32());
    final tone = Hct.fromInt(page.toARGB32()).tone;
    return Color(Hct.from(hct.hue, min(hct.chroma * 0.6, 22), tone).toInt());
  }
}

Color _capChroma(Color color, double maxChroma) {
  final hct = Hct.fromInt(color.toARGB32());
  if (hct.chroma <= maxChroma) return color;
  return Color(Hct.from(hct.hue, maxChroma, hct.tone).toInt());
}

extension ColorSchemeExtension on ColorScheme {
  Color get pageColor =>
      brightness == Brightness.dark ? surface : surfaceContainer;

  Color get cardColor => brightness == Brightness.dark
      ? surfaceContainerHigh
      : Color.lerp(surface, surfaceContainerLowest, 0.5) ?? surface;

  /// Zaneon neutral-surface pass (HCT static ramp, v0.0.7).
  ///
  /// A gold seed makes [ColorScheme.fromSeed] tint every grey warm, so the
  /// whole UI reads yellow-brown. This replaces all surface / container /
  /// outline / on-surface roles with a fixed HCT neutral ramp and
  /// keeps the seed color only where it belongs: [primary] itself, a light
  /// wash of it in [primaryContainer] for selection, and the tertiary
  /// accent used by charts/info. Secondary roles go neutral grey, and the
  /// error family is left untouched so semantic red (and the hardcoded
  /// success green elsewhere) keep their meaning. Applies equally when the
  /// user picks a custom seed color: surfaces stay neutral, only the
  /// primary wash follows their color.
  ColorScheme toNeutralSurfaces() {
    final dark = brightness == Brightness.dark;
    // HCT neutral tonal ramp (prism_ui monochrome-style surface
    // generation, reimplemented on material_color_utilities): a fixed
    // near-zero-chroma palette evaluated once at theme build, so gold
    // never tints the greys and nothing is computed per frame. Hue is
    // a cool 255 at chroma 3, which reads as clean black-grey next to
    // the gold primary instead of warm brown-grey.
    final neutral = TonalPalette.of(255, 3);
    Color tone(int t) => Color(neutral.get(t));
    final surface = dark ? tone(4) : tone(98);
    final surfaceContainer = dark ? tone(9) : tone(94);
    final surfaceContainerHigh = dark ? tone(12) : tone(92);
    final onSurface = dark ? tone(90) : tone(10);
    final onSurfaceVariant = dark ? tone(70) : tone(40);
    final tertiaryAccent = _capChroma(tertiary, 40);
    return copyWith(
      surface: surface,
      surfaceDim: dark ? tone(3) : tone(87),
      surfaceBright: dark ? tone(20) : tone(98),
      surfaceContainerLowest: dark ? tone(2) : tone(100),
      surfaceContainerLow: dark ? tone(6) : tone(96),
      surfaceContainer: surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh,
      surfaceContainerHighest: dark ? tone(17) : tone(90),
      onSurface: onSurface,
      onSurfaceVariant: onSurfaceVariant,
      outline: dark ? tone(50) : tone(55),
      outlineVariant: dark ? tone(22) : tone(85),
      inverseSurface: dark ? tone(90) : tone(20),
      onInverseSurface: dark ? tone(10) : tone(95),
      inversePrimary: _capChroma(inversePrimary, 48),
      shadow: Colors.black,
      scrim: Colors.black,
      // No elevation tint: raised surfaces stay neutral instead of picking
      // up a gold wash from the seed.
      surfaceTint: Colors.transparent,
      // Selection wash: neutral card grey with a light tint of the primary,
      // not the saturated warm container fromSeed derives from gold.
      primaryContainer: Color.lerp(
        dark ? surfaceContainerHigh : surfaceContainer,
        primary,
        dark ? 0.24 : 0.16,
      )!,
      onPrimaryContainer: primary,
      secondary: onSurfaceVariant,
      onSecondary: dark ? tone(10) : Colors.white,
      secondaryContainer: dark ? tone(15) : tone(92),
      onSecondaryContainer: onSurface,
      tertiary: tertiaryAccent,
      tertiaryContainer: Color.lerp(
        surfaceContainer,
        tertiaryAccent,
        dark ? 0.20 : 0.16,
      )!,
      onTertiaryContainer: tertiaryAccent,
    );
  }
}

extension DynamicSchemeExtension on DynamicScheme {
  ColorScheme toColorScheme() {
    return ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: Color(MaterialDynamicColors.primary.getArgb(this)),
      onPrimary: Color(MaterialDynamicColors.onPrimary.getArgb(this)),
      primaryContainer: Color(
        MaterialDynamicColors.primaryContainer.getArgb(this),
      ),
      onPrimaryContainer: Color(
        MaterialDynamicColors.onPrimaryContainer.getArgb(this),
      ),
      primaryFixed: Color(MaterialDynamicColors.primaryFixed.getArgb(this)),
      primaryFixedDim: Color(
        MaterialDynamicColors.primaryFixedDim.getArgb(this),
      ),
      onPrimaryFixed: Color(MaterialDynamicColors.onPrimaryFixed.getArgb(this)),
      onPrimaryFixedVariant: Color(
        MaterialDynamicColors.onPrimaryFixedVariant.getArgb(this),
      ),
      secondary: Color(MaterialDynamicColors.secondary.getArgb(this)),
      onSecondary: Color(MaterialDynamicColors.onSecondary.getArgb(this)),
      secondaryContainer: Color(
        MaterialDynamicColors.secondaryContainer.getArgb(this),
      ),
      onSecondaryContainer: Color(
        MaterialDynamicColors.onSecondaryContainer.getArgb(this),
      ),
      secondaryFixed: Color(MaterialDynamicColors.secondaryFixed.getArgb(this)),
      secondaryFixedDim: Color(
        MaterialDynamicColors.secondaryFixedDim.getArgb(this),
      ),
      onSecondaryFixed: Color(
        MaterialDynamicColors.onSecondaryFixed.getArgb(this),
      ),
      onSecondaryFixedVariant: Color(
        MaterialDynamicColors.onSecondaryFixedVariant.getArgb(this),
      ),
      tertiary: Color(MaterialDynamicColors.tertiary.getArgb(this)),
      onTertiary: Color(MaterialDynamicColors.onTertiary.getArgb(this)),
      tertiaryContainer: Color(
        MaterialDynamicColors.tertiaryContainer.getArgb(this),
      ),
      onTertiaryContainer: Color(
        MaterialDynamicColors.onTertiaryContainer.getArgb(this),
      ),
      tertiaryFixed: Color(MaterialDynamicColors.tertiaryFixed.getArgb(this)),
      tertiaryFixedDim: Color(
        MaterialDynamicColors.tertiaryFixedDim.getArgb(this),
      ),
      onTertiaryFixed: Color(
        MaterialDynamicColors.onTertiaryFixed.getArgb(this),
      ),
      onTertiaryFixedVariant: Color(
        MaterialDynamicColors.onTertiaryFixedVariant.getArgb(this),
      ),
      error: Color(MaterialDynamicColors.error.getArgb(this)),
      onError: Color(MaterialDynamicColors.onError.getArgb(this)),
      errorContainer: Color(MaterialDynamicColors.errorContainer.getArgb(this)),
      onErrorContainer: Color(
        MaterialDynamicColors.onErrorContainer.getArgb(this),
      ),
      outline: Color(MaterialDynamicColors.outline.getArgb(this)),
      outlineVariant: Color(MaterialDynamicColors.outlineVariant.getArgb(this)),
      surface: Color(MaterialDynamicColors.surface.getArgb(this)),
      surfaceDim: Color(MaterialDynamicColors.surfaceDim.getArgb(this)),
      surfaceBright: Color(MaterialDynamicColors.surfaceBright.getArgb(this)),
      surfaceContainerLowest: Color(
        MaterialDynamicColors.surfaceContainerLowest.getArgb(this),
      ),
      surfaceContainerLow: Color(
        MaterialDynamicColors.surfaceContainerLow.getArgb(this),
      ),
      surfaceContainer: Color(
        MaterialDynamicColors.surfaceContainer.getArgb(this),
      ),
      surfaceContainerHigh: Color(
        MaterialDynamicColors.surfaceContainerHigh.getArgb(this),
      ),
      surfaceContainerHighest: Color(
        MaterialDynamicColors.surfaceContainerHighest.getArgb(this),
      ),
      onSurface: Color(MaterialDynamicColors.onSurface.getArgb(this)),
      onSurfaceVariant: Color(
        MaterialDynamicColors.onSurfaceVariant.getArgb(this),
      ),
      inverseSurface: Color(MaterialDynamicColors.inverseSurface.getArgb(this)),
      onInverseSurface: Color(
        MaterialDynamicColors.inverseOnSurface.getArgb(this),
      ),
      inversePrimary: Color(MaterialDynamicColors.inversePrimary.getArgb(this)),
      shadow: Color(MaterialDynamicColors.shadow.getArgb(this)),
      scrim: Color(MaterialDynamicColors.scrim.getArgb(this)),
      surfaceTint: Color(MaterialDynamicColors.primary.getArgb(this)),
    );
  }
}
