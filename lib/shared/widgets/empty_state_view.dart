import 'package:flutter/material.dart';

/// A polished, centered empty-state view.
///
/// Shows a large icon, a title, a subtitle, and an optional call-to-action
/// button. All content is constrained to 320 px wide so it looks right on
/// every screen size.
///
/// ```dart
/// EmptyStateView(
///   title: 'No employees found',
///   subtitle: 'Try adjusting your search or filters.',
///   icon: Icons.people_outline,
///   actionLabel: 'Clear filters',
///   onAction: () => ref.read(filterProvider.notifier).reset(),
/// )
/// ```
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.actionLabel,
    this.onAction,
    // Legacy compat — mapped to subtitle
    String? message,
    VoidCallback? onReset,
  })  : _legacyMessage = message,
        _legacyOnReset = onReset;

  /// Primary heading, displayed in [TextTheme.titleLarge].
  final String title;

  /// Secondary body copy, displayed in [TextTheme.bodyMedium] with
  /// [ColorScheme.onSurfaceVariant].
  final String? subtitle;

  /// Icon override. Defaults to [Icons.inbox_outlined].
  final IconData? icon;

  /// Label for the optional [FilledButton] action.
  final String? actionLabel;

  /// Callback for the [FilledButton] action.
  final VoidCallback? onAction;

  // Legacy API —————————————————————————————————————————————————
  final String? _legacyMessage;
  final VoidCallback? _legacyOnReset;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    // Legacy compat: if only `message` was supplied, use it as the subtitle.
    final effectiveSubtitle = subtitle ?? _legacyMessage;
    final effectiveAction = onAction ?? _legacyOnReset;
    final effectiveLabel =
        actionLabel ?? (_legacyOnReset != null ? 'Reset filters' : null);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Icon ───────────────────────────────────────────────
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon ?? Icons.inbox_outlined,
                  size: 40,
                  color: cs.primary.withValues(alpha: 0.5),
                ),
              ),

              const SizedBox(height: 24),

              // ── Title ──────────────────────────────────────────────
              Text(
                title,
                textAlign: TextAlign.center,
                style: tt.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),

              // ── Subtitle ───────────────────────────────────────────
              if (effectiveSubtitle != null) ...[
                const SizedBox(height: 10),
                Text(
                  effectiveSubtitle,
                  textAlign: TextAlign.center,
                  style: tt.bodyMedium?.copyWith(
                    color: cs.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ],

              // ── Action button ──────────────────────────────────────
              if (effectiveAction != null && effectiveLabel != null) ...[
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: effectiveAction,
                  child: Text(effectiveLabel),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
