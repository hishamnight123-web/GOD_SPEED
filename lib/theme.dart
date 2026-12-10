import 'package:flutter/cupertino.dart';

/// Colours with light, dark and increased-contrast variants.
class P {
  static const accent = CupertinoDynamicColor.withBrightnessAndContrast(
      color: Color(0xFF3451D1), darkColor: Color(0xFF8EA2FF),
      highContrastColor: Color(0xFF1F349C), darkHighContrastColor: Color(0xFFB3C0FF));
  static const onAccent = CupertinoDynamicColor.withBrightness(color: Color(0xFFFFFFFF), darkColor: Color(0xFF0A1033));
  static const background = CupertinoDynamicColor.withBrightness(color: Color(0xFFF2F3F7), darkColor: Color(0xFF000000));
  static const card = CupertinoDynamicColor.withBrightness(color: Color(0xFFFFFFFF), darkColor: Color(0xFF1C1C1E));
  static const field = CupertinoDynamicColor.withBrightness(color: Color(0xFFEBECF1), darkColor: Color(0xFF2C2C2E));
  static const label = CupertinoColors.label;
  static const secondary = CupertinoDynamicColor.withBrightness(color: Color(0xFF5F6068), darkColor: Color(0xFFAEAEB4));
  static const separator = CupertinoColors.separator;
  static const good = CupertinoDynamicColor.withBrightness(color: Color(0xFF1B7A3A), darkColor: Color(0xFF4CD47A));
  static const warn = CupertinoDynamicColor.withBrightness(color: Color(0xFF945200), darkColor: Color(0xFFFFB340));
  static const bad = CupertinoDynamicColor.withBrightness(color: Color(0xFFC4251C), darkColor: Color(0xFFFF6961));
}

Color c(BuildContext context, Color color) => CupertinoDynamicColor.resolve(color, context);

enum Type { hero, large, title, headline, body, subhead, footnote }

/// Apple's type scale; tracking tightens as size grows.
TextStyle t(BuildContext context, Type type, {Color color = P.label, FontWeight? weight}) {
  final (double size, double height, double tracking, FontWeight w) = switch (type) {
    Type.hero => (48, 1.04, -1.6, FontWeight.w800),
    Type.large => (30, 1.15, -0.8, FontWeight.w700),
    Type.title => (22, 1.25, -0.4, FontWeight.w700),
    Type.headline => (17, 1.3, -0.2, FontWeight.w600),
    Type.body => (17, 1.4, -0.1, FontWeight.w400),
    Type.subhead => (15, 1.35, 0, FontWeight.w400),
    Type.footnote => (13, 1.35, 0.05, FontWeight.w400),
  };
  return TextStyle(
      inherit: false, fontSize: size, height: height, letterSpacing: tracking,
      fontWeight: weight ?? w, color: c(context, color), textBaseline: TextBaseline.alphabetic);
}

const appTheme = CupertinoThemeData(
  primaryColor: P.accent,
  primaryContrastingColor: P.onAccent,
  scaffoldBackgroundColor: P.background,
  barBackgroundColor: CupertinoDynamicColor.withBrightness(color: Color(0xD9F2F3F7), darkColor: Color(0xCC000000)),
);
