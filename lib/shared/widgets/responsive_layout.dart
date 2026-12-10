import 'package:flutter/material.dart';

/// Three-tier breakpoint system used across the web app.
///
///  mobile  → width < 720
///  tablet  → 720 ≤ width < 1200
///  desktop → width ≥ 1200
enum ScreenSize { mobile, tablet, desktop }

extension ScreenSizeX on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;

  ScreenSize get screenSize {
    final w = screenWidth;
    if (w >= 1200) return ScreenSize.desktop;
    if (w >= 720) return ScreenSize.tablet;
    return ScreenSize.mobile;
  }

  bool get isMobile => screenSize == ScreenSize.mobile;
  bool get isTablet => screenSize == ScreenSize.tablet;
  bool get isDesktop => screenSize == ScreenSize.desktop;
  bool get isWide => screenWidth >= 720;
}

/// Builds different widgets per breakpoint.
///
/// ```dart
/// ResponsiveLayout(
///   mobile:  MobileView(),
///   tablet:  TabletView(),
///   desktop: DesktopView(),   // falls back to tablet if omitted
/// )
/// ```
class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({
    super.key,
    required this.mobile,
    this.tablet,
    this.desktop,
  });

  final Widget mobile;
  final Widget? tablet;
  final Widget? desktop;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth;
      if (w >= 1200) return desktop ?? tablet ?? mobile;
      if (w >= 720) return tablet ?? mobile;
      return mobile;
    });
  }
}

/// Responsive horizontal padding — tighter on mobile, comfortable on desktop.
EdgeInsets responsivePadding(BuildContext context) {
  return switch (context.screenSize) {
    ScreenSize.desktop => const EdgeInsets.symmetric(
        horizontal: 48,
        vertical: 32,
      ),
    ScreenSize.tablet => const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 24,
      ),
    ScreenSize.mobile => const EdgeInsets.all(16),
  };
}

/// Max content width on wide screens — keeps long paragraphs readable.
const double kContentMaxWidth = 1280;

/// Wraps a child in a horizontally-centered container that never exceeds
/// [kContentMaxWidth].  Pass [padding] to add responsive gutters.
class ContentConstraint extends StatelessWidget {
  const ContentConstraint({
    super.key,
    required this.child,
    this.padding,
    this.maxWidth = kContentMaxWidth,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: padding != null
            ? Padding(padding: padding!, child: child)
            : child,
      ),
    );
  }
}
