import 'package:flutter/widgets.dart';

enum ScreenSize { mobile, tablet, laptop, desktop }

abstract final class ResponsiveBreakpoints {
  static const double tablet = 768;
  static const double laptop = 1024;
  static const double desktop = 1440;

  static ScreenSize of(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= desktop) return ScreenSize.desktop;
    if (width >= laptop) return ScreenSize.laptop;
    if (width >= tablet) return ScreenSize.tablet;
    return ScreenSize.mobile;
  }

  static bool isExpandedSidebar(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= laptop;
}
