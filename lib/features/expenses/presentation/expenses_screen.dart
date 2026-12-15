import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/expense_claim.dart';
import 'expense_providers.dart';

/// Expense claims screen: personal history with a submit FAB, and an HR
/// approvals queue tab for privileged users.
class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final canReview = user?.canApproveLeave ?? false;

    // Snackbar feedback for review actions.
    ref.listen(expenseReviewControllerProvider, (_, next) {
      if (next.hasError) {
        final msg = next.error is Failure
            ? (next.error as Failure).message
            : 'Review failed.';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
      } else if (next.hasValue && !next.isRefreshing) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Claim updated.')),
          );
      }
    });

    return ResponsiveLayout(
      mobile: _MobileLayout(canReview: canReview),
      tablet: _DesktopLayout(canReview: canReview),
      desktop: _DesktopLayout(canReview: canReview),
    );
  }

  static void openSubmitSheet(BuildContext context) {
    showResponsiveModal<void>(
      context: context,
      builder: (_) => const _ExpenseSubmitSheet(),
    );
  }
}

// ── Mobile layout (original Stack + FAB approach) ─────────────────────────────

class _MobileLayout extends StatelessWidget {
  const _MobileLayout({required this.canReview});

  final bool canReview;

  @override
  Widget build(BuildContext context) {
    if (!canReview) {
      return Stack(
        children: [
          Positioned.fill(child: _MyExpensesBody()),
          Positioned(
            bottom: 16,
            right: 16,
            child: FloatingActionButton.extended(
              onPressed: () => ExpensesScreen.openSubmitSheet(context),
              icon: const Icon(Icons.add),
              label: const Text('Submit claim'),
            ),
          ),
        ],
      );
    }

    // Admin path: TabBar + TabBarView without an extra Scaffold.
    return DefaultTabController(
      length: 2,
      child: Stack(
        children: [
          Positioned.fill(
            child: Column(
              children: [
                Material(
                  color: Theme.of(context).colorScheme.surface,
                  child: const TabBar(
                    tabs: [
                      Tab(text: 'My Expenses'),
                      Tab(text: 'Pending Approvals'),
                    ],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _MyExpensesBody(),
                      _PendingApprovalsTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 16,
            right: 16,
            child: FloatingActionButton.extended(
              onPressed: () => ExpensesScreen.openSubmitSheet(context),
              icon: const Icon(Icons.add),
              label: const Text('Submit claim'),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Desktop / tablet two-column layout ───────────────────────────────────────

class _DesktopLayout extends StatelessWidget {
  const _DesktopLayout({required this.canReview});

  final bool canReview;

  @override
  Widget build(BuildContext context) {
    final padding = responsivePadding(context);

    return SingleChildScrollView(
      padding: padding,
      child: ContentConstraint(
        child: canReview
            ? _DesktopAdminLayout()
            : _DesktopEmployeeLayout(),
      ),
    );
  }
}

// Desktop layout for employees (non-admin).
class _DesktopEmployeeLayout extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header row with submit button.
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'My Expenses',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            FilledButton.icon(
              onPressed: () => ExpensesScreen.openSubmitSheet(context),
              icon: const Icon(Icons.add),
              label: const Text('Submit claim'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // My expenses in a fixed-height card.
        Card(
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: 560,
            child: _MyExpensesBody(),
          ),
        ),
      ],
    );
  }
}

// Desktop layout for admins: two-column side-by-side view.
class _DesktopAdminLayout extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header row with submit button.
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Expenses',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            FilledButton.icon(
              onPressed: () => ExpensesScreen.openSubmitSheet(context),
              icon: const Icon(Icons.add),
              label: const Text('Submit claim'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Two-column row.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left: My Expenses.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'My Expenses',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: SizedBox(
                        height: 560,
                        child: _MyExpensesBody(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              // Right: Pending Approvals.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Pending Approvals',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: SizedBox(
                        height: 560,
                        child: _PendingApprovalsTab(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── My expenses list body ─────────────────────────────────────────────────────

class _MyExpensesBody extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claims = ref.watch(myExpensesProvider);
    return claims.when(
      loading: () => const LoadingShimmer(),
      error: (error, _) => ErrorView(
        message:
            error is Failure ? error.message : 'Failed to load expenses.',
        onRetry: () => ref.invalidate(myExpensesProvider),
      ),
      data: (list) {
        if (list.isEmpty) {
          return const EmptyStateView(
            title: 'No expense claims yet',
            subtitle: 'Submit your first one!',
          );
        }
        final total =
            list.fold<double>(0, (sum, c) => sum + c.amount);
        final currency = list.first.currency;
        final fmt = NumberFormat.currency(symbol: '$currency ');

        return Column(
          children: [
            _TotalBanner(label: 'Total claimed', amount: fmt.format(total)),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: list.length,
                itemBuilder: (context, i) =>
                    _ExpenseClaimTile(claim: list[i]),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ── Pending approvals tab ─────────────────────────────────────────────────────

class _PendingApprovalsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claims = ref.watch(pendingExpensesProvider);
    return claims.when(
      loading: () => const LoadingShimmer(),
      error: (error, _) => ErrorView(
        message:
            error is Failure ? error.message : 'Failed to load queue.',
        onRetry: () => ref.invalidate(pendingExpensesProvider),
      ),
      data: (list) => list.isEmpty
          ? const EmptyStateView(
              title: 'No pending claims',
              subtitle: 'All caught up!')
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (context, i) =>
                  _PendingClaimCard(claim: list[i]),
            ),
    );
  }
}

// ── Claim tile (read-only) ────────────────────────────────────────────────────

class _ExpenseClaimTile extends StatelessWidget {
  const _ExpenseClaimTile({required this.claim});

  final ExpenseClaim claim;

  @override
  Widget build(BuildContext context) {
    final fmt =
        NumberFormat.currency(symbol: '${claim.currency} ');
    final color = switch (claim.status) {
      ExpenseStatus.pending => Colors.orange,
      ExpenseStatus.approved => Colors.green,
      ExpenseStatus.rejected => Colors.red,
    };
    return Card(
      child: ListTile(
        leading: Icon(_categoryIcon(claim.category), color: color),
        title: Text(claim.title),
        subtitle: Text(
          '${claim.category.name} · ${formatDate(claim.date)}',
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(fmt.format(claim.amount),
                style: Theme.of(context).textTheme.titleSmall),
            Chip(
              label: Text(claim.status.name),
              visualDensity: VisualDensity.compact,
              backgroundColor: color.withValues(alpha: 0.15),
              side: BorderSide.none,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Pending claim card with approve/reject ────────────────────────────────────

class _PendingClaimCard extends ConsumerWidget {
  const _PendingClaimCard({required this.claim});

  final ExpenseClaim claim;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fmt =
        NumberFormat.currency(symbol: '${claim.currency} ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    claim.employeeName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Chip(
                  label: Text(claim.category.name),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            Text(claim.title),
            Text(
              '${fmt.format(claim.amount)} · ${formatDate(claim.date)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (claim.notes != null && claim.notes!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '"${claim.notes}"',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: () => ref
                      .read(expenseReviewControllerProvider.notifier)
                      .review(claim.id, ExpenseStatus.rejected),
                  icon: const Icon(Icons.close),
                  label: const Text('Reject'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => ref
                      .read(expenseReviewControllerProvider.notifier)
                      .review(claim.id, ExpenseStatus.approved),
                  icon: const Icon(Icons.check),
                  label: const Text('Approve'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Total banner ──────────────────────────────────────────────────────────────

class _TotalBanner extends StatelessWidget {
  const _TotalBanner({required this.label, required this.amount});

  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          Text(amount,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                  )),
        ],
      ),
    );
  }
}

// ── Submission sheet (bottom sheet on mobile, dialog on desktop) ──────────────

class _ExpenseSubmitSheet extends ConsumerStatefulWidget {
  const _ExpenseSubmitSheet();

  @override
  ConsumerState<_ExpenseSubmitSheet> createState() =>
      _ExpenseSubmitSheetState();
}

class _ExpenseSubmitSheetState
    extends ConsumerState<_ExpenseSubmitSheet> {
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  ExpenseFormState _form = const ExpenseFormState();
  XFile? _receipt;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final submission = ref.watch(expenseSubmissionControllerProvider);
    final isLoading = submission.isLoading;

    // Close sheet and show success snackbar on completion.
    ref.listen(expenseSubmissionControllerProvider, (_, next) {
      if (next.hasError) {
        final msg = next.error is Failure
            ? (next.error as Failure).message
            : 'Submission failed.';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
      } else if (next.hasValue && !next.isRefreshing) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Claim submitted.')),
          );
      }
    });

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Submit Expense Claim',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) =>
                  _form = _form.copyWith(title: v),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amountCtrl,
              decoration: const InputDecoration(
                labelText: 'Amount',
                border: OutlineInputBorder(),
                prefixText: 'USD ',
              ),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (v) =>
                  _form = _form.copyWith(amount: v),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Required';
                if (double.tryParse(v) == null) return 'Enter a number';
                if (double.parse(v) <= 0) return 'Must be > 0';
                return null;
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ExpenseCategory>(
              initialValue: _form.category,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: ExpenseCategory.values
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text(c.name),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  setState(() => _form = _form.copyWith(category: v));
                }
              },
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Date',
                  border: OutlineInputBorder(),
                  suffixIcon: Icon(Icons.calendar_today),
                ),
                child: Text(
                  _form.date == null
                      ? 'Select date'
                      : formatDate(_form.date),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
              onChanged: (v) =>
                  _form = _form.copyWith(notes: v),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickReceipt,
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(
                _receipt == null
                    ? 'Attach receipt photo'
                    : 'Receipt: ${_receipt!.name}',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: isLoading ? null : _submit,
              child: isLoading
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Submit'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _form.date ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _form = _form.copyWith(date: picked));
    }
  }

  Future<void> _pickReceipt() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file != null) {
      setState(() => _receipt = file);
    }
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    ref
        .read(expenseSubmissionControllerProvider.notifier)
        .submit(_form, _receipt);
  }
}

// ── Helpers ───────────────────────────────────────────────────────────────────

IconData _categoryIcon(ExpenseCategory category) {
  return switch (category) {
    ExpenseCategory.travel => Icons.flight_outlined,
    ExpenseCategory.meal => Icons.restaurant_outlined,
    ExpenseCategory.accommodation => Icons.hotel_outlined,
    ExpenseCategory.other => Icons.receipt_outlined,
  };
}
