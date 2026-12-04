import 'package:flutter/material.dart';

class RxBreakpoints {
  RxBreakpoints._();

  static const double phone = 600.0;
  static const double tablet = 1024.0;
  static const double maxContentWidth = 1200.0;

  static bool isPhone(BuildContext context) =>
      MediaQuery.sizeOf(context).width < phone;

  static bool isTablet(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= phone && width < tablet;
  }

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= tablet;
}

