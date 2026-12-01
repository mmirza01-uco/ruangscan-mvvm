import 'package:flutter/material.dart';

/// Design tokens from the hi-fi (design/hifi/lib.py). One source of truth for colors and sizes.
class RsColors {
  RsColors._();

  // Concrete (semen) scale
  static const c50 = Color(0xFFF5F5F3);
  static const c100 = Color(0xFFECECE9);
  static const c200 = Color(0xFFDADAD6);
  static const c300 = Color(0xFFBDBDB8);
  static const c500 = Color(0xFF7C7C76);
  static const c600 = Color(0xFF5E5E59);
  static const c700 = Color(0xFF454541);
  static const c800 = Color(0xFF2E2E2B);
  static const c900 = Color(0xFF1C1C1A);

  // Roles
  static const ink = c900;
  static const ink2 = c700;
  static const muted = c600;
  static const primary = Color(0xFF1B5E3F);
  static const primaryDark = Color(0xFF164A31);
  static const primarySoft = Color(0xFFDCEBE2);
  static const page = c50;
  static const surface = Color(0xFFFFFFFF);
  static const subtle = c100;
  static const divider = c200;
  static const border = c500;
  static const danger = Color(0xFFB42318);
  static const dangerSoft = Color(0xFFFBE9E7);
  static const focus = Color(0xFFFFBF47);
  static const ok = primary;
  static const okSoft = primarySoft;
  static const warn = Color(0xFF7A4D00);
  static const warnSoft = Color(0xFFFBF1DC);
}

/// Measurement numbers are always IBM Plex Mono, so digits line up and read as figures.
const kMono = 'IBM Plex Mono';

class RsSize {
  RsSize._();

  static const radius = 4.0; // one radius for everything
  static const control = 48.0; // touch height for buttons and fields
  static const gutter = 24.0;
}
