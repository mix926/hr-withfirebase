/// Review cycle cadence.
enum ReviewPeriod { q1, q2, q3, q4, annual, probation }

/// Lifecycle state of a review document.
enum ReviewStatus { draft, submitted, acknowledged }

/// A single key performance indicator inside a review.
class KPI {
  const KPI({
    required this.title,
    required this.target,
    required this.actual,
    required this.weight,
  });

  final String title;

  /// The numeric goal (e.g. 100 units, 95 %).
  final double target;

  /// What was actually achieved.
  final double actual;

  /// Contribution weight in the range [0, 1]; weights should sum to 1.
  final double weight;

  /// Weighted score for this KPI (0 – weight).
  double get score => weight * (actual / target).clamp(0.0, 1.0);

  KPI copyWith({
    String? title,
    double? target,
    double? actual,
    double? weight,
  }) {
    return KPI(
      title: title ?? this.title,
      target: target ?? this.target,
      actual: actual ?? this.actual,
      weight: weight ?? this.weight,
    );
  }
}

/// Immutable performance review entity.
class PerformanceReview {
  const PerformanceReview({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.reviewerId,
    required this.period,
    required this.year,
    required this.kpis,
    required this.overallRating,
    required this.comments,
    required this.status,
    required this.createdAt,
    this.submittedAt,
  });

  final String id;
  final String employeeId;
  final String employeeName;

  /// UID of the manager / HR admin authoring the review.
  final String reviewerId;

  final ReviewPeriod period;
  final int year;
  final List<KPI> kpis;

  /// Overall manager rating on a 1–5 scale.
  final double overallRating;

  final String comments;
  final ReviewStatus status;
  final DateTime createdAt;
  final DateTime? submittedAt;

  /// Sum of all KPI weighted scores (0 – 1 when weights sum to 1).
  double get weightedScore =>
      kpis.fold(0.0, (sum, k) => sum + k.score);

  bool get isDraft => status == ReviewStatus.draft;
  bool get isSubmitted => status == ReviewStatus.submitted;

  PerformanceReview copyWith({
    String? id,
    String? employeeId,
    String? employeeName,
    String? reviewerId,
    ReviewPeriod? period,
    int? year,
    List<KPI>? kpis,
    double? overallRating,
    String? comments,
    ReviewStatus? status,
    DateTime? createdAt,
    DateTime? submittedAt,
  }) {
    return PerformanceReview(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      reviewerId: reviewerId ?? this.reviewerId,
      period: period ?? this.period,
      year: year ?? this.year,
      kpis: kpis ?? this.kpis,
      overallRating: overallRating ?? this.overallRating,
      comments: comments ?? this.comments,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      submittedAt: submittedAt ?? this.submittedAt,
    );
  }
}
