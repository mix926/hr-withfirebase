import 'package:flutter_test/flutter_test.dart';

import 'package:hr_withfirebase/features/performance/domain/performance_review.dart';

KPI _kpi({
  required double target,
  required double actual,
  double weight = 1,
  String title = 'kpi',
}) {
  return KPI(title: title, target: target, actual: actual, weight: weight);
}

void main() {
  group('KPI.score', () {
    test('full achievement scores the full weight', () {
      final kpi = _kpi(target: 100, actual: 100, weight: 0.5);
      expect(kpi.score, closeTo(0.5, 1e-9));
    });

    test('partial achievement scores proportionally', () {
      final kpi = _kpi(target: 100, actual: 60, weight: 0.5);
      expect(kpi.score, closeTo(0.3, 1e-9));
    });

    test('overachievement is clamped to the weight', () {
      final kpi = _kpi(target: 100, actual: 250, weight: 0.4);
      expect(kpi.score, closeTo(0.4, 1e-9));
    });

    test('zero actual scores zero', () {
      final kpi = _kpi(target: 100, actual: 0, weight: 0.4);
      expect(kpi.score, 0);
    });
  });

  group('PerformanceReview.weightedScore', () {
    test('sums the weighted KPI scores', () {
      final review = _review([
        _kpi(target: 100, actual: 80, weight: 0.5, title: 'delivery'),
        _kpi(target: 50, actual: 40, weight: 0.3, title: 'quality'),
        _kpi(target: 10, actual: 10, weight: 0.2, title: 'uptime'),
      ]);
      // 0.5 * 0.8 + 0.3 * 0.8 + 0.2 * 1.0
      expect(review.weightedScore, closeTo(0.84, 1e-9));
    });

    test('weights summing to one keep the score in [0, 1]', () {
      final review = _review([
        _kpi(target: 5, actual: 100, weight: 0.6, title: 'a'),
        _kpi(target: 5, actual: 100, weight: 0.4, title: 'b'),
      ]);
      expect(review.weightedScore, lessThanOrEqualTo(1.0));
    });

    test('empty KPI list scores zero', () {
      expect(_review([]).weightedScore, 0);
    });
  });

  group('PerformanceReview lifecycle', () {
    test('isDraft / isSubmitted follow the status', () {
      final draft = _review([_kpi(target: 1, actual: 1)]);
      expect(draft.isDraft, isTrue);
      expect(draft.isSubmitted, isFalse);

      final submitted = draft.copyWith(status: ReviewStatus.submitted);
      expect(submitted.isSubmitted, isTrue);
      expect(submitted.isDraft, isFalse);
    });

    test('copyWith preserves KPIs and metadata', () {
      final base = _review([_kpi(target: 1, actual: 1, title: 'only')]);
      final submitted = base.copyWith(
        status: ReviewStatus.submitted,
        submittedAt: DateTime(2026, 3, 31),
      );
      expect(submitted.kpis.single.title, 'only');
      expect(submitted.overallRating, base.overallRating);
      expect(submitted.reviewerId, 'mgr1');
    });
  });
}

PerformanceReview _review(List<KPI> kpis) {
  return PerformanceReview(
    id: 'r1',
    employeeId: 'e1',
    employeeName: 'Test Employee',
    reviewerId: 'mgr1',
    period: ReviewPeriod.q1,
    year: 2026,
    kpis: kpis,
    overallRating: 4.5,
    comments: 'Solid quarter',
    status: ReviewStatus.draft,
    createdAt: DateTime(2026, 3, 1),
  );
}
