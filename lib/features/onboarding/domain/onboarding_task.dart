/// Categorises onboarding tasks by their operational domain.
enum OnboardingCategory { documents, it, orientation, training, compliance }

/// Immutable onboarding checklist task.
class OnboardingTask {
  const OnboardingTask({
    required this.id,
    required this.employeeId,
    required this.title,
    required this.category,
    required this.isCompleted,
    this.description,
    this.dueDate,
    this.completedAt,
    this.assignedTo,
  });

  final String id;
  final String employeeId;
  final String title;
  final String? description;
  final OnboardingCategory category;
  final bool isCompleted;
  final DateTime? dueDate;
  final DateTime? completedAt;

  /// UID of the HR admin or manager who assigned the task.
  final String? assignedTo;

  OnboardingTask copyWith({
    String? id,
    String? employeeId,
    String? title,
    String? description,
    OnboardingCategory? category,
    bool? isCompleted,
    DateTime? dueDate,
    DateTime? completedAt,
    String? assignedTo,
  }) {
    return OnboardingTask(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      isCompleted: isCompleted ?? this.isCompleted,
      dueDate: dueDate ?? this.dueDate,
      completedAt: completedAt ?? this.completedAt,
      assignedTo: assignedTo ?? this.assignedTo,
    );
  }
}
