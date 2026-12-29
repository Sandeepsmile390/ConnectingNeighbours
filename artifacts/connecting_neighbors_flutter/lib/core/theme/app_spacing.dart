import 'package:flutter/widgets.dart';

/// Consistent 4/8px spacing, border radius, and layout constants.
class AppSpacing {
  AppSpacing._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  static const double minTouchTarget = 48;
  static const double maxContentWidth = 1040;
  static const double maxNarrowWidth = 680;
  static const double sidebarWidth = 248;

  static const double radiusSm = 10;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusXl = 20;
  static const double radiusXxl = 24;
  static const double radiusPill = 999;

  static const BorderRadius cardRadius = BorderRadius.all(Radius.circular(radiusLg));
  static const BorderRadius sheetRadius =
      BorderRadius.vertical(top: Radius.circular(radiusXxl));
  static const BorderRadius controlRadius =
      BorderRadius.all(Radius.circular(radiusMd));
  static const BorderRadius pillRadius =
      BorderRadius.all(Radius.circular(radiusPill));
}

class AppBreakpoints {
  AppBreakpoints._();

  static const double tablet = 720;
  static const double desktop = 1080;

  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < tablet;

  static bool isTablet(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return w >= tablet && w < desktop;
  }

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktop;
}

