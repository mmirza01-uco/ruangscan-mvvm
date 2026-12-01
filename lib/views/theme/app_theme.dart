import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ruangscan/views/theme/tokens.dart';

/// Type scale from the hi-fi: 14 / 16 / 19 / 23 / 28.
ThemeData buildTheme() {
  const text = TextTheme(
    headlineMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1.2, color: RsColors.ink),
    titleLarge: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: RsColors.ink),
    titleMedium: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: RsColors.ink),
    bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, height: 1.4, color: RsColors.ink),
    bodyMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, height: 1.4, color: RsColors.ink2),
    bodySmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: RsColors.ink2),
    labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: RsColors.ink),
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'IBM Plex Sans',
    scaffoldBackgroundColor: RsColors.page,
    colorScheme: ColorScheme.fromSeed(seedColor: RsColors.primary, primary: RsColors.primary, error: RsColors.danger, surface: RsColors.surface),
    textTheme: text,
    appBarTheme: const AppBarTheme(
      backgroundColor: RsColors.page,
      foregroundColor: RsColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 0,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      titleTextStyle: TextStyle(fontFamily: 'IBM Plex Sans', fontSize: 19, fontWeight: FontWeight.w700, color: RsColors.ink),
      shape: Border(bottom: BorderSide(color: RsColors.divider)),
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: RsColors.ink),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: RsColors.ink,
      contentTextStyle: TextStyle(fontFamily: 'IBM Plex Sans', fontSize: 15, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(RsSize.radius))),
    ),
  );
}
