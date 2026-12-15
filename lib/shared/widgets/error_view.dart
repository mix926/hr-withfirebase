import 'package:flutter/material.dart';

/// A polished, centered error view.
///
/// Shows an error icon, a fixed title, the error [message], and an optional
/// retry [FilledButton.tonal]. Content is constrained to 320 px wide.
///
/// ```dart
/// ErrorView(
///   message: failure.message,
///   onRetry: () => ref.invalidate(employeesProvider),
/// )
/// ```
class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.message,
    this.onRetry,
  });

  /// Developer-readable or user-friendly error description.
  final String message;

  /// If provided, renders a [FilledButton.tonal] that calls this callback.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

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
                  color: cs.errorContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.error_outline_rounded,
                  size: 40,
                  color: cs.onErrorContainer,
                ),
              ),

              const SizedBox(height: 24),

              // ── Title ──────────────────────────────────────────────
              Text(
                'Something went wrong',
                textAlign: TextAlign.center,
                style: tt.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),

              const SizedBox(height: 10),

              // ── Message ────────────────────────────────────────────
              Text(
                message,
                textAlign: TextAlign.center,
                style: tt.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                  height: 1.5,
                ),
              ),

              // ── Retry button ───────────────────────────────────────
              if (onRetry != null) ...[
                const SizedBox(height: 28),
                FilledButton.tonal(
                  onPressed: onRetry,
                  child: const Text('Retry'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
