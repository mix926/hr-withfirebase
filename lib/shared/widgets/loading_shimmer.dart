import 'package:flutter/material.dart';

/// The shape variant of shimmer placeholder to render.
enum ShimmerType {
  /// A vertical list of card-shaped rows (default).
  list,

  /// A single wide card placeholder (e.g. a detail panel).
  card,

  /// A responsive grid of square tiles.
  grid,
}

/// Full-screen shimmer placeholder that slides a gradient left-to-right
/// using a [LinearGradient] driven by an [AnimationController].
///
/// ```dart
/// LoadingShimmer(itemCount: 8, type: ShimmerType.list)
/// LoadingShimmer(itemCount: 6, type: ShimmerType.grid,  itemHeight: 160)
/// LoadingShimmer(itemCount: 1, type: ShimmerType.card,  itemHeight: 240)
/// ```
class LoadingShimmer extends StatefulWidget {
  const LoadingShimmer({
    super.key,
    this.itemCount = 6,
    this.itemHeight = 72.0,
    this.type = ShimmerType.list,
  });

  final int itemCount;

  /// Height of each shimmer tile (ignored for [ShimmerType.card] which fills
  /// the available height).
  final double itemHeight;

  final ShimmerType type;

  @override
  State<LoadingShimmer> createState() => _LoadingShimmerState();
}

class _LoadingShimmerState extends State<LoadingShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return switch (widget.type) {
          ShimmerType.list => _ListShimmer(
              itemCount: widget.itemCount,
              itemHeight: widget.itemHeight,
              progress: _controller.value,
            ),
          ShimmerType.card => _CardShimmer(
              itemCount: widget.itemCount,
              itemHeight: widget.itemHeight,
              progress: _controller.value,
            ),
          ShimmerType.grid => _GridShimmer(
              itemCount: widget.itemCount,
              itemHeight: widget.itemHeight,
              progress: _controller.value,
            ),
        };
      },
    );
  }
}

// ── Shared gradient painter ───────────────────────────────────────────────

/// Returns the shimmer [LinearGradient] centered around [progress] ∈ [0, 1].
///
/// The sweep goes from -1 to +2 so the highlight fully enters and exits the
/// widget no matter its width.
LinearGradient _shimmerGradient(BuildContext context, double progress) {
  final cs = Theme.of(context).colorScheme;
  final base = cs.surfaceContainerHighest;
  final highlight = cs.surface;

  // Map progress [0,1] to sweep position [-0.5, 1.5]
  final pos = -0.5 + progress * 2.0;

  return LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    stops: [
      (pos - 0.3).clamp(0.0, 1.0),
      pos.clamp(0.0, 1.0),
      (pos + 0.3).clamp(0.0, 1.0),
    ],
    colors: [base, highlight, base],
  );
}

/// A single shimmer box with the sliding gradient applied.
class _ShimmerBox extends StatelessWidget {
  const _ShimmerBox({
    required this.progress,
    this.width,
    this.height,
    this.borderRadius = 12.0,
  });

  final double progress;
  final double? width;
  final double? height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: _shimmerGradient(context, progress),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

// ── List shimmer ──────────────────────────────────────────────────────────

class _ListShimmer extends StatelessWidget {
  const _ListShimmer({
    required this.itemCount,
    required this.itemHeight,
    required this.progress,
  });

  final int itemCount;
  final double itemHeight;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: itemCount,
      itemBuilder: (context, index) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          height: itemHeight,
          decoration: BoxDecoration(
            gradient: _shimmerGradient(context, progress),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              // Avatar placeholder
              _ShimmerBox(
                progress: progress,
                width: itemHeight - 28,
                height: itemHeight - 28,
                borderRadius: (itemHeight - 28) / 2,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _ShimmerBox(
                      progress: progress,
                      width: double.infinity,
                      height: 13,
                    ),
                    const SizedBox(height: 8),
                    _ShimmerBox(
                      progress: progress,
                      width: 140,
                      height: 11,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _ShimmerBox(
                progress: progress,
                width: 48,
                height: 24,
                borderRadius: 8,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Card shimmer ──────────────────────────────────────────────────────────

class _CardShimmer extends StatelessWidget {
  const _CardShimmer({
    required this.itemCount,
    required this.itemHeight,
    required this.progress,
  });

  final int itemCount;
  final double itemHeight;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: itemCount,
      itemBuilder: (context, _) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Container(
          height: itemHeight,
          decoration: BoxDecoration(
            gradient: _shimmerGradient(context, progress),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _ShimmerBox(progress: progress, width: 56, height: 56, borderRadius: 28),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ShimmerBox(progress: progress, width: double.infinity, height: 15),
                        const SizedBox(height: 8),
                        _ShimmerBox(progress: progress, width: 180, height: 12),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _ShimmerBox(progress: progress, width: double.infinity, height: 11),
              const SizedBox(height: 8),
              _ShimmerBox(progress: progress, width: double.infinity, height: 11),
              const SizedBox(height: 8),
              _ShimmerBox(progress: progress, width: 220, height: 11),
              const Spacer(),
              Row(
                children: [
                  _ShimmerBox(progress: progress, width: 80, height: 32, borderRadius: 8),
                  const SizedBox(width: 10),
                  _ShimmerBox(progress: progress, width: 80, height: 32, borderRadius: 8),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Grid shimmer ──────────────────────────────────────────────────────────

class _GridShimmer extends StatelessWidget {
  const _GridShimmer({
    required this.itemCount,
    required this.itemHeight,
    required this.progress,
  });

  final int itemCount;
  final double itemHeight;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final columns = w >= 1200 ? 4 : w >= 720 ? 3 : 2;
    const spacing = 12.0;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: List.generate(itemCount, (index) {
          return LayoutBuilder(
            builder: (context, constraints) {
              // Approximate tile width from parent; fall back to fraction.
              final parentWidth = w - 32; // subtract horizontal padding
              final tileWidth =
                  (parentWidth - spacing * (columns - 1)) / columns;
              return Container(
                width: tileWidth,
                height: itemHeight,
                decoration: BoxDecoration(
                  gradient: _shimmerGradient(context, progress),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ShimmerBox(
                        progress: progress, width: 48, height: 48, borderRadius: 12),
                    const SizedBox(height: 14),
                    _ShimmerBox(
                        progress: progress, width: double.infinity, height: 13),
                    const SizedBox(height: 8),
                    _ShimmerBox(progress: progress, width: 80, height: 11),
                  ],
                ),
              );
            },
          );
        }),
      ),
    );
  }
}
