import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/failure.dart';
import '../domain/onboarding_task.dart';

/// Firestore-backed onboarding checklist repository.
///
/// Default tasks are written as a single batch so either all 10 land
/// atomically or none do.  Completion stamps [FieldValue.serverTimestamp]
/// to avoid relying on the device clock.
class OnboardingRepositoryImpl {
  OnboardingRepositoryImpl(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _tasks =>
      _firestore.collection('onboarding_tasks');

  // ── Serialisation ────────────────────────────────────────────────────────

  Map<String, dynamic> _toMap(OnboardingTask t) => <String, dynamic>{
        'employeeId': t.employeeId,
        'title': t.title,
        'description': t.description,
        'category': t.category.name,
        'isCompleted': t.isCompleted,
        'dueDate':
            t.dueDate == null ? null : Timestamp.fromDate(t.dueDate!),
        'completedAt': t.completedAt == null
            ? null
            : Timestamp.fromDate(t.completedAt!),
        'assignedTo': t.assignedTo,
      };

  OnboardingTask _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return OnboardingTask(
      id: doc.id,
      employeeId: (data['employeeId'] as String?) ?? '',
      title: (data['title'] as String?) ?? '',
      description: data['description'] as String?,
      category: OnboardingCategory.values
              .asNameMap()[data['category'] as String?] ??
          OnboardingCategory.orientation,
      isCompleted: (data['isCompleted'] as bool?) ?? false,
      dueDate: (data['dueDate'] as Timestamp?)?.toDate(),
      completedAt: (data['completedAt'] as Timestamp?)?.toDate(),
      assignedTo: data['assignedTo'] as String?,
    );
  }

  // ── Queries ──────────────────────────────────────────────────────────────

  /// Live stream of all onboarding tasks for [employeeId].
  Stream<List<OnboardingTask>> watchEmployeeTasks(String employeeId) {
    return _tasks
        .where('employeeId', isEqualTo: employeeId)
        .orderBy('category')
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList());
  }

  // ── Mutations ────────────────────────────────────────────────────────────

  /// Marks [taskId] completed and stamps the server time.
  Future<void> completeTask(String taskId) {
    return _guard(() async {
      final ref = _tasks.doc(taskId);
      final snap = await ref.get();
      if (!snap.exists) throw NotFoundFailure();

      await ref.update(<String, dynamic>{
        'isCompleted': true,
        'completedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Creates a standard set of 10 onboarding tasks for [employeeId]
  /// in one atomic batch.
  Future<void> createDefaultTasks(String employeeId) {
    return _guard(() async {
      final batch = _firestore.batch();
      final now = DateTime.now();
      final week1 = now.add(const Duration(days: 7));
      final week2 = now.add(const Duration(days: 14));
      final week4 = now.add(const Duration(days: 28));

      final defaults = <OnboardingTask>[
        OnboardingTask(
          id: '',
          employeeId: employeeId,
          title: 'Sign employment contract',
          description: 'Review and sign the employment agreement.',
          category: OnboardingCategory.documents,
          isCompleted: false,
          dueDate: week1,
        ),
        OnboardingTask(
          id: '',
          employeeId: employeeId,
          title: 'Submit ID documents',
          description: 'Provide passport / national ID copy to HR.',
          category: OnboardingCategory.documents,
          isCompleted: false,
          dueDate: week1,
        ),
        OnboardingTask(
          id: '',
          employeeId: employeeId,
          title: 'Set up company email',
          description: 'Activate your corporate email account.',
          category: OnboardingCategory.it,
          isCompleted: false,
          dueDate: now.add(const Duration(days: 1)),
        ),
        OnboardingTask(
          id: '',
          employeeId: employeeId,
          title: 'Configure laptop & VPN',
          description: 'Install required software and connect to VPN.',
          category: OnboardingCategory.it,
          isCompleted: false,
          dueDate: now.add(const Duration(days: 2)),
        ),
        OnboardingTask(
          id: '',
          employeeId: employeeId,
          title: 'Office orientation tour',
          description:
              'Guided walkthrough of facilities, exits and key contacts.',
          category: OnboardingCategory.orientation,
          isCompleted: false,
          dueDate: now.add(const Duration(days: 1)),
        ),
        OnboardingTask(
          id: '',
          employeeId: employeeId,
          title: 'Meet the team',
          description: 'Introduction session with direct team members.',
          category: OnboardingCategory.orientation,
          isCompleted: false,
          dueDate: week1,
        ),
        OnboardingTask(
          id: '',
          employeeId: employeeId,
          title: 'Complete product training',
          description: 'Finish the core product e-learning modules.',
          category: OnboardingCategory.training,
          isCompleted: false,
          dueDate: week2,
        ),
        OnboardingTask(
          id: '',
          employeeId: employeeId,
          title: 'Shadow a colleague',
          description: 'Spend a day observing a senior team member.',
          category: OnboardingCategory.training,
          isCompleted: false,
          dueDate: week2,
        ),
        OnboardingTask(
          id: '',
          employeeId: employeeId,
          title: 'Read code-of-conduct policy',
          description:
              'Read and acknowledge the company code-of-conduct document.',
          category: OnboardingCategory.compliance,
          isCompleted: false,
          dueDate: week1,
        ),
        OnboardingTask(
          id: '',
          employeeId: employeeId,
          title: 'Complete data-privacy training',
          description: 'Finish the mandatory GDPR / data-privacy module.',
          category: OnboardingCategory.compliance,
          isCompleted: false,
          dueDate: week4,
        ),
      ];

      for (final task in defaults) {
        final ref = _tasks.doc();
        batch.set(ref, _toMap(task));
      }

      await batch.commit();
    });
  }

  Future<T> _guard<T>(Future<T> Function() action) {
    return action().catchError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }
}
