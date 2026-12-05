import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/errors/failure.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../departments/presentation/departments_providers.dart';
import '../domain/employee.dart';
import 'employees_providers.dart';

/// Employee profile edit screen — HR admins only.
///
/// Covers all editable fields and provides a photo upload flow:
/// gallery pick → Storage upload → Firestore update.
class EmployeeEditScreen extends ConsumerStatefulWidget {
  const EmployeeEditScreen({super.key, required this.employee});

  final Employee employee;

  @override
  ConsumerState<EmployeeEditScreen> createState() => _EmployeeEditScreenState();
}

class _EmployeeEditScreenState extends ConsumerState<EmployeeEditScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _firstNameCtrl;
  late final TextEditingController _lastNameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _jobTitleCtrl;

  late String _selectedDepartmentId;
  late EmploymentType _selectedEmploymentType;
  late EmployeeStatus _selectedStatus;

  File? _pendingPhoto;

  @override
  void initState() {
    super.initState();
    final e = widget.employee;
    _firstNameCtrl = TextEditingController(text: e.firstName);
    _lastNameCtrl = TextEditingController(text: e.lastName);
    _emailCtrl = TextEditingController(text: e.email);
    _jobTitleCtrl = TextEditingController(text: e.jobTitle);
    _selectedDepartmentId = e.departmentId;
    _selectedEmploymentType = e.employmentType;
    _selectedStatus = e.status;
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _emailCtrl.dispose();
    _jobTitleCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 800,
    );
    if (picked != null) {
      setState(() => _pendingPhoto = File(picked.path));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final updated = widget.employee.copyWith(
      firstName: _firstNameCtrl.text.trim(),
      lastName: _lastNameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      jobTitle: _jobTitleCtrl.text.trim(),
      departmentId: _selectedDepartmentId,
      employmentType: _selectedEmploymentType,
      status: _selectedStatus,
    );

    final repo = ref.read(employeeRepositoryProvider);
    await repo.upsert(updated);

    if (_pendingPhoto != null) {
      await ref
          .read(photoUploadControllerProvider(widget.employee.id).notifier)
          .upload(_pendingPhoto!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);

    // Guard: only HR admins should reach this screen.
    if (user == null || !user.canEditEmployeeProfiles) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Employee')),
        body: const Center(child: Text('Access restricted.')),
      );
    }

    final departments = ref.watch(departmentsStreamProvider);
    final saveState = ref.watch(
      photoUploadControllerProvider(widget.employee.id),
    );

    ref.listen(photoUploadControllerProvider(widget.employee.id), (_, next) {
      if (!context.mounted) return;
      if (next.hasError) {
        final msg = next.error is Failure
            ? (next.error as Failure).message
            : 'Photo upload failed.';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
      } else if (next.hasValue && !next.isLoading) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Employee updated.')),
          );
        if (mounted) Navigator.of(context).pop();
      }
    });

    final isSaving = saveState.isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Employee'),
        actions: [
          TextButton(
            onPressed: isSaving ? null : _save,
            child: isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Photo upload section
              Center(
                child: GestureDetector(
                  onTap: _pickPhoto,
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 48,
                        backgroundImage: _pendingPhoto != null
                            ? FileImage(_pendingPhoto!) as ImageProvider
                            : (widget.employee.photoUrl != null &&
                                    widget.employee.photoUrl!.isNotEmpty
                                ? NetworkImage(widget.employee.photoUrl!)
                                : null),
                        child: _pendingPhoto == null &&
                                (widget.employee.photoUrl == null ||
                                    widget.employee.photoUrl!.isEmpty)
                            ? Text(
                                '${widget.employee.firstName.isNotEmpty ? widget.employee.firstName[0] : ''}'
                                '${widget.employee.lastName.isNotEmpty ? widget.employee.lastName[0] : ''}'
                                    .toUpperCase(),
                                style: const TextStyle(fontSize: 28),
                              )
                            : null,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor:
                              Theme.of(context).colorScheme.primary,
                          child: const Icon(
                            Icons.camera_alt,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_pendingPhoto != null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Photo selected — will upload on save',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ),
              const SizedBox(height: 24),

              // Name fields
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _firstNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'First name *',
                        border: OutlineInputBorder(),
                      ),
                      textCapitalization: TextCapitalization.words,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _lastNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Last name *',
                        border: OutlineInputBorder(),
                      ),
                      textCapitalization: TextCapitalization.words,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _emailCtrl,
                decoration: const InputDecoration(
                  labelText: 'Email *',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.emailAddress,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Required';
                  if (!v.contains('@')) return 'Enter a valid email';
                  return null;
                },
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _jobTitleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Job title *',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.words,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),

              // Department dropdown
              departments.maybeWhen(
                data: (list) => DropdownButtonFormField<String>(
                  initialValue: list.any((d) => d.id == _selectedDepartmentId)
                      ? _selectedDepartmentId
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Department *',
                    border: OutlineInputBorder(),
                  ),
                  items: list
                      .map(
                        (d) => DropdownMenuItem(value: d.id, child: Text(d.name)),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _selectedDepartmentId = v);
                    }
                  },
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Required' : null,
                ),
                orElse: () => TextFormField(
                  initialValue: _selectedDepartmentId,
                  decoration: const InputDecoration(
                    labelText: 'Department ID',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => _selectedDepartmentId = v,
                ),
              ),
              const SizedBox(height: 12),

              // Employment type dropdown
              DropdownButtonFormField<EmploymentType>(
                initialValue: _selectedEmploymentType,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Employment type *',
                  border: OutlineInputBorder(),
                ),
                items: EmploymentType.values
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(_formatEmploymentType(t)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _selectedEmploymentType = v);
                },
              ),
              const SizedBox(height: 12),

              // Status dropdown
              DropdownButtonFormField<EmployeeStatus>(
                initialValue: _selectedStatus,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Status *',
                  border: OutlineInputBorder(),
                ),
                items: EmployeeStatus.values
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(_formatStatus(s)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _selectedStatus = v);
                },
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  String _formatEmploymentType(EmploymentType type) => switch (type) {
        EmploymentType.fullTime => 'Full-time',
        EmploymentType.partTime => 'Part-time',
        EmploymentType.contract => 'Contract',
        EmploymentType.probation => 'Probation',
      };

  String _formatStatus(EmployeeStatus status) => switch (status) {
        EmployeeStatus.active => 'Active',
        EmployeeStatus.onLeave => 'On Leave',
        EmployeeStatus.terminated => 'Terminated',
      };
}
