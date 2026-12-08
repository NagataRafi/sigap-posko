/// Token spacing, radius, dan target sentuh dari `docs/design/tokens.json`.
abstract final class AppSpacing {
  static const double s0 = 0;
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s8 = 32;
  static const double s10 = 40;
  static const double s12 = 48;

  /// Standar minimum target sentuh WCAG 2.1 AA / Material 3.
  static const double minTouchTarget = 48;
}

abstract final class AppRadius {
  static const double none = 0;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double full = 999;
}

abstract final class AppBreakpoints {
  /// Lebar minimum untuk layout desktop/web (Web-01, Web-02, Web-03).
  static const double webDesktop = 840;
}
