import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/audit_log.dart';
import 'audit_providers.dart';

/// Audit log screen — HR admins only.
///
/// Displays a filterable timeline of sensitive system events. Each row
/// shows an action-specific icon, actor/target names, a timestamp, and
/// a details chip with the first key/value pair from the details map.
class AuditScreen extends ConsumerStatefulWidget {
  const AuditScreen({super.key});

  @override
  ConsumerState<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends ConsumerState<AuditScreen> {
  AuditAction? _filter;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);

    if (user == null || !user.canViewAuditLogs) {
      return const EmptyStateView(
        message: 'You do not have permission to view audit logs.',
      );
    }

    final logsAsync = ref.watch(recentAuditLogsProvider);

    return Column(
      children: [
        // ── Filter bar ──────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              const Text('Filter:'),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButton<AuditAction?>(
                  isExpanded: true,
                  value: _filter,
                  hint: const Text('All actions'),
                  items: [
                    const DropdownMenuItem<AuditAction?>(
                      value: null,
                      child: Text('All actions'),
                    ),
                    for (final action in AuditAction.values)
                      DropdownMenuItem(
                        value: action,
                        child: Text(_actionLabel(action)),
                      ),
                  ],
                  onChanged: (v) => setState(() => _filter = v),
                ),
              ),
            ],
          ),
        ),

        // ── Timeline list ───────────────────────────────────────────
        Expanded(
          child: logsAsync.when(
            loading: () => const LoadingShimmer(),
            error: (error, _) => ErrorView(
              message: error is Failure
                  ? error.message
                  : 'Failed to load audit logs.',
              onRetry: () => ref.invalidate(recentAuditLogsProvider),
            ),
            data: (logs) {
              final filtered = _filter == null
                  ? logs
                  : logs.where((l) => l.action == _filter).toList();

              if (filtered.isEmpty) {
                return const EmptyStateView(message: 'No audit entries found.');
              }

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: filtered.length,
                itemBuilder: (context, index) =>
                    _AuditTile(log: filtered[index]),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Single timeline tile
// ────────────────────────────────────────────────────────────────────────────

class _AuditTile extends StatelessWidget {
  const _AuditTile({required this.log});

  final AuditLog log;

  @override
  Widget build(BuildContext context) {
    final color = _actionColor(log.action);
    final detailsEntry = log.details.entries.isNotEmpty
        ? log.details.entries.first
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Timeline icon
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _actionIcon(log.action),
                color: color,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Action label + timestamp
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _actionLabel(log.action),
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        formatDateTime(log.timestamp),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  // Actor → target
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: log.actorName,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        const TextSpan(text: ' → '),
                        TextSpan(text: log.targetName),
                      ],
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  // Details chip (first entry)
                  if (detailsEntry != null) ...[
                    const SizedBox(height: 4),
                    Chip(
                      label: Text(
                        '${detailsEntry.key}: ${detailsEntry.value}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      side: BorderSide.none,
                      backgroundColor:
                          color.withValues(alpha: 0.1),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Helpers
// ────────────────────────────────────────────────────────────────────────────

String _actionLabel(AuditAction action) => switch (action) {
      AuditAction.roleChanged => 'Role changed',
      AuditAction.salaryUpdated => 'Salary updated',
      AuditAction.leaveApproved => 'Leave approved',
      AuditAction.leaveRejected => 'Leave rejected',
      AuditAction.employeeCreated => 'Employee created',
      AuditAction.employeeUpdated => 'Employee updated',
      AuditAction.expenseApproved => 'Expense approved',
    };

IconData _actionIcon(AuditAction action) => switch (action) {
      AuditAction.roleChanged => Icons.manage_accounts,
      AuditAction.salaryUpdated => Icons.attach_money,
      AuditAction.leaveApproved => Icons.check_circle_outline,
      AuditAction.leaveRejected => Icons.cancel_outlined,
      AuditAction.employeeCreated => Icons.person_add_outlined,
      AuditAction.employeeUpdated => Icons.edit_outlined,
      AuditAction.expenseApproved => Icons.receipt_long_outlined,
    };

Color _actionColor(AuditAction action) => switch (action) {
      AuditAction.roleChanged => Colors.purple,
      AuditAction.salaryUpdated => Colors.teal,
      AuditAction.leaveApproved => Colors.green,
      AuditAction.leaveRejected => Colors.red,
      AuditAction.employeeCreated => Colors.blue,
      AuditAction.employeeUpdated => Colors.orange,
      AuditAction.expenseApproved => Colors.indigo,
    };
