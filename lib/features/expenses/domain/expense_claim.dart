/// Expense claim lifecycle.
enum ExpenseStatus { pending, approved, rejected }

/// Supported expense categories.
enum ExpenseCategory { travel, meal, accommodation, other }

/// An expense reimbursement claim submitted by an employee.
class ExpenseClaim {
  const ExpenseClaim({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.title,
    required this.amount,
    required this.currency,
    required this.category,
    required this.date,
    required this.submittedAt,
    this.receiptUrl,
    this.status = ExpenseStatus.pending,
    this.reviewedBy,
    this.reviewedAt,
    this.notes,
  });

  final String id;
  final String employeeId;
  final String employeeName;
  final String title;
  final double amount;
  final String currency;
  final ExpenseCategory category;

  /// The date the expense was incurred.
  final DateTime date;

  /// URL of the uploaded receipt image, if any.
  final String? receiptUrl;

  final ExpenseStatus status;
  final DateTime submittedAt;

  /// UID of the HR/finance reviewer.
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? notes;

  bool get isPending => status == ExpenseStatus.pending;

  ExpenseClaim copyWith({
    String? id,
    String? employeeId,
    String? employeeName,
    String? title,
    double? amount,
    String? currency,
    ExpenseCategory? category,
    DateTime? date,
    String? receiptUrl,
    ExpenseStatus? status,
    DateTime? submittedAt,
    String? reviewedBy,
    DateTime? reviewedAt,
    String? notes,
  }) {
    return ExpenseClaim(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      category: category ?? this.category,
      date: date ?? this.date,
      receiptUrl: receiptUrl ?? this.receiptUrl,
      status: status ?? this.status,
      submittedAt: submittedAt ?? this.submittedAt,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      notes: notes ?? this.notes,
    );
  }
}
