import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../domain/leave_request.dart';
import 'leave_providers.dart';

/// Bottom sheet form used to submit a new leave request, with client
/// side validation of date boundaries and balance availability.
class LeaveRequestSheet extends ConsumerStatefulWidget {
  const LeaveRequestSheet({super.key});

  @override
  ConsumerState<LeaveRequestSheet> createState() => _LeaveRequestSheetState();
}

class _LeaveRequestSheetState extends ConsumerState<LeaveRequestSheet> {
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool isStart) async {
    final form = ref.read(leaveRequestFormProvider);
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (isStart ? form.startDate : form.endDate) ??
          now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked == null) return;
    if (isStart) {
      ref.read(leaveRequestFormProvider.notifier).setStartDate(picked);
    } else {
      ref.read(leaveRequestFormProvider.notifier).setEndDate(picked);
    }
  }

  Future<void> _submit() async {
    final form = ref.read(leaveRequestFormProvider);
    final notifier = ref.read(leaveSubmissionControllerProvider.notifier);
    final ok = await notifier.submit(form);
    if (ok && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(leaveRequestFormProvider);
    final submission = ref.watch(leaveSubmissionControllerProvider);

    ref.listen(leaveSubmissionControllerProvider, (_, next) {
      if (next.hasError) {
        final message = next.error is Failure
            ? (next.error as Failure).message
            : 'Submission failed.';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      }
    });

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Request leave', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          DropdownButtonFormField<LeaveType>(
            initialValue: form.type,
            decoration: const InputDecoration(
              labelText: 'Leave type',
              border: OutlineInputBorder(),
            ),
            items: LeaveType.values
                .map((t) => DropdownMenuItem(value: t, child: Text(t.name)))
                .toList(),
            onChanged: (t) {
              if (t != null) {
                ref
                    .read(leaveRequestFormProvider.notifier)
                    .setType(t);
              }
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickDate(true),
                  icon: const Icon(Icons.today),
                  label: Text(
                    form.startDate == null
                        ? 'Start date'
                        : '${form.startDate!.year}-'
                            '${form.startDate!.month.toString().padLeft(2, '0')}-'
                            '${form.startDate!.day.toString().padLeft(2, '0')}',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickDate(false),
                  icon: const Icon(Icons.event),
                  label: Text(
                    form.endDate == null
                        ? 'End date'
                        : '${form.endDate!.year}-'
                            '${form.endDate!.month.toString().padLeft(2, '0')}-'
                            '${form.endDate!.day.toString().padLeft(2, '0')}',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reasonController,
            onChanged: (v) =>
                ref.read(leaveRequestFormProvider.notifier).setReason(v),
            decoration: const InputDecoration(
              labelText: 'Reason (optional)',
              border: OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: submission.isLoading ? null : _submit,
            child: submission.isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Submit request'),
          ),
        ],
      ),
    );
  }
}
