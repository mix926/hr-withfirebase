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

  /// Horizontal + vertical padding tuned for tablet viewports.
  EdgeInsets get tabletPadding => const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 24,
      );

  /// Compact padding for mobile viewports.
  EdgeInsets get mobilePadding => const EdgeInsets.all(16);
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

/// A [Wrap]-based grid that changes column count per breakpoint.
///
/// ```dart
/// AdaptiveGrid(
///   mobileColumns:  1,
///   tabletColumns:  2,
///   desktopColumns: 3,
///   spacing: 16,
///   children: cards,
/// )
/// ```
///
/// Each child is wrapped in a [SizedBox] whose width is calculated from the
/// available [LayoutBuilder] width, the column count, and the [spacing] gap.
class AdaptiveGrid extends StatelessWidget {
  const AdaptiveGrid({
    super.key,
    required this.children,
    this.mobileColumns = 1,
    this.tabletColumns = 2,
    this.desktopColumns = 3,
    this.spacing = 16.0,
  });

  final List<Widget> children;
  final int mobileColumns;
  final int tabletColumns;
  final int desktopColumns;

  /// Gap between tiles, applied both horizontally and vertically.
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth;

      final columns = w >= 1200
          ? desktopColumns
          : w >= 720
              ? tabletColumns
              : mobileColumns;

      // Width of a single tile given [columns] and [spacing] gutters.
      final tileWidth =
          (w - spacing * (columns - 1)).clamp(0.0, double.infinity) / columns;

      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final child in children)
            SizedBox(width: tileWidth, child: child),
        ],
      );
    });
  }
}
