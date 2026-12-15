import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/department.dart';
import 'departments_providers.dart';

/// Departments list screen.
///
/// HR admins see FAB to add, plus per-tile edit/delete icon buttons.
/// Regular employees see a read-only list.
class DepartmentsScreen extends ConsumerWidget {
  const DepartmentsScreen({super.key});

  void _showUpsertDialog(
    BuildContext context,
    WidgetRef ref, {
    Department? existing,
  }) {
    showDialog<void>(
      context: context,
      builder: (_) => _DepartmentDialog(existing: existing),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final canEdit = user?.canEditEmployeeProfiles ?? false;
    final departments = ref.watch(departmentsStreamProvider);

    ref.listen(departmentsControllerProvider, (_, next) {
      if (!context.mounted) return;
      if (next.hasError) {
        final msg = next.error is Failure
            ? (next.error as Failure).message
            : 'Operation failed.';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
      } else if (next.hasValue && !next.isLoading) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Department saved.')),
          );
      }
    });

    // No inner Scaffold — AppShell already provides one.
    // FAB is rendered via Stack/Positioned to avoid a nested Scaffold.
    return Stack(
      children: [
        departments.when(
          loading: () => const LoadingShimmer(),
          error: (error, _) => ErrorView(
            message:
                error is Failure ? error.message : 'Failed to load departments.',
            onRetry: () => ref.invalidate(departmentsStreamProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return EmptyStateView(
                title: 'No departments yet.',
                onReset: canEdit
                    ? () => _showUpsertDialog(context, ref)
                    : null,
              );
            }
            // Responsive: grid on tablet/desktop, list on mobile.
            if (context.isDesktop || context.isTablet) {
              return SingleChildScrollView(
                padding: responsivePadding(context),
                child: ContentConstraint(
                  child: AdaptiveGrid(
                    mobileColumns:  1,
                    tabletColumns:  2,
                    desktopColumns: 3,
                    spacing:        16,
                    children: list
                        .map(
                          (dept) => _DepartmentCard(
                            department: dept,
                            canEdit:    canEdit,
                            onEdit:     () =>
                                _showUpsertDialog(context, ref, existing: dept),
                            onDelete:   () =>
                                _confirmDelete(context, ref, dept),
                          ),
                        )
                        .toList(),
                  ),
                ),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: list.length,
              itemBuilder: (context, index) {
                final dept = list[index];
                return _DepartmentTile(
                  department: dept,
                  canEdit:    canEdit,
                  onEdit:     () =>
                      _showUpsertDialog(context, ref, existing: dept),
                  onDelete:   () => _confirmDelete(context, ref, dept),
                );
              },
            );
          },
        ),
        if (canEdit)
          Positioned(
            bottom: 16,
            right: 16,
            child: FloatingActionButton(
              onPressed: () => _showUpsertDialog(context, ref),
              tooltip: 'Add department',
              child: const Icon(Icons.add),
            ),
          ),
      ],
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Department dept,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete department'),
        content: Text('Remove "${dept.name}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      ref.read(departmentsControllerProvider.notifier).delete(dept.id);
    }
  }
}

/// A single department tile with optional edit/delete actions.
class _DepartmentTile extends StatelessWidget {
  const _DepartmentTile({
    required this.department,
    required this.canEdit,
    required this.onEdit,
    required this.onDelete,
  });

  final Department department;
  final bool canEdit;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          child: Text(
            department.name.isNotEmpty ? department.name[0].toUpperCase() : '?',
          ),
        ),
        title: Text(department.name),
        subtitle: department.description != null &&
                department.description!.isNotEmpty
            ? Text(department.description!)
            : null,
        trailing: canEdit
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Edit',
                    onPressed: onEdit,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Delete',
                    onPressed: onDelete,
                  ),
                ],
              )
            : null,
      ),
    );
  }
}

/// Card-style department widget for desktop/tablet grid.
class _DepartmentCard extends StatelessWidget {
  const _DepartmentCard({
    required this.department,
    required this.canEdit,
    required this.onEdit,
    required this.onDelete,
  });

  final Department department;
  final bool canEdit;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final initial =
        department.name.isNotEmpty ? department.name[0].toUpperCase() : '?';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: colorScheme.primaryContainer,
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const Spacer(),
                if (department.headCount > 0)
                  Chip(
                    label: Text('${department.headCount}'),
                    avatar: const Icon(Icons.people_outline, size: 14),
                    visualDensity: VisualDensity.compact,
                    side: BorderSide.none,
                    backgroundColor: colorScheme.secondaryContainer,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(department.name,
                style: Theme.of(context).textTheme.titleMedium),
            if (department.description != null &&
                department.description!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                department.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (canEdit) ...[
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    tooltip: 'Edit',
                    onPressed: onEdit,
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18),
                    tooltip: 'Delete',
                    onPressed: onDelete,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Dialog for creating or editing a department.
class _DepartmentDialog extends ConsumerStatefulWidget {
  const _DepartmentDialog({this.existing});

  final Department? existing;

  @override
  ConsumerState<_DepartmentDialog> createState() => _DepartmentDialogState();
}

class _DepartmentDialogState extends ConsumerState<_DepartmentDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descController;

  @override
  void initState() {
    super.initState();
    _nameController =
        TextEditingController(text: widget.existing?.name ?? '');
    _descController =
        TextEditingController(text: widget.existing?.description ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final existing = widget.existing;
    final dept = Department(
      id: existing?.id ?? '',
      name: _nameController.text.trim(),
      description: _descController.text.trim().isEmpty
          ? null
          : _descController.text.trim(),
      headCount: existing?.headCount ?? 0,
    );

    final ok = await ref
        .read(departmentsControllerProvider.notifier)
        .upsert(dept);

    if (ok && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final saving = ref.watch(departmentsControllerProvider).isLoading;

    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Add department' : 'Edit department',
      ),
      content: SizedBox(
        width: 360,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Name *',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.words,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descController,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: saving ? null : _save,
          child: saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}
