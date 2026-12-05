import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/failure.dart';
import '../domain/performance_review.dart';

/// Firestore-backed performance review repository.
///
/// All writes are optimistic: documents are upserted with [set] +
/// [SetOptions.merge] so a partial save never clobbers server-side
/// fields.  Status transitions use [update] with minimal field sets.
class PerformanceRepositoryImpl {
  PerformanceRepositoryImpl(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _reviews =>
      _firestore.collection('performance_reviews');

  // ── Serialisation ────────────────────────────────────────────────────────

  Map<String, dynamic> _kpiToMap(KPI k) => <String, dynamic>{
        'title': k.title,
        'target': k.target,
        'actual': k.actual,
        'weight': k.weight,
      };

  KPI _kpiFromMap(Map<String, dynamic> m) => KPI(
        title: (m['title'] as String?) ?? '',
        target: (m['target'] as num?)?.toDouble() ?? 1.0,
        actual: (m['actual'] as num?)?.toDouble() ?? 0.0,
        weight: (m['weight'] as num?)?.toDouble() ?? 0.0,
      );

  Map<String, dynamic> _toMap(PerformanceReview r) => <String, dynamic>{
        'employeeId': r.employeeId,
        'employeeName': r.employeeName,
        'reviewerId': r.reviewerId,
        'period': r.period.name,
        'year': r.year,
        'kpis': r.kpis.map(_kpiToMap).toList(),
        'overallRating': r.overallRating,
        'comments': r.comments,
        'status': r.status.name,
        'createdAt': Timestamp.fromDate(r.createdAt),
        'submittedAt':
            r.submittedAt == null ? null : Timestamp.fromDate(r.submittedAt!),
      };

  PerformanceReview _fromDoc(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final kpiList = (data['kpis'] as List<dynamic>?)
            ?.map((e) => _kpiFromMap(e as Map<String, dynamic>))
            .toList() ??
        const <KPI>[];
    return PerformanceReview(
      id: doc.id,
      employeeId: (data['employeeId'] as String?) ?? '',
      employeeName: (data['employeeName'] as String?) ?? '',
      reviewerId: (data['reviewerId'] as String?) ?? '',
      period: ReviewPeriod.values.asNameMap()[data['period'] as String?] ??
          ReviewPeriod.annual,
      year: (data['year'] as num?)?.toInt() ?? DateTime.now().year,
      kpis: kpiList,
      overallRating: (data['overallRating'] as num?)?.toDouble() ?? 1.0,
      comments: (data['comments'] as String?) ?? '',
      status: ReviewStatus.values.asNameMap()[data['status'] as String?] ??
          ReviewStatus.draft,
      createdAt:
          (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      submittedAt: (data['submittedAt'] as Timestamp?)?.toDate(),
    );
  }

  // ── Queries ──────────────────────────────────────────────────────────────

  /// Live stream of all reviews for a given [employeeId], newest first.
  Stream<List<PerformanceReview>> watchEmployeeReviews(String employeeId) {
    return _reviews
        .where('employeeId', isEqualTo: employeeId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList());
  }

  /// Live stream of all reviews authored by [reviewerId] (manager view).
  Stream<List<PerformanceReview>> watchTeamReviews(String reviewerId) {
    return _reviews
        .where('reviewerId', isEqualTo: reviewerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList());
  }

  // ── Mutations ────────────────────────────────────────────────────────────

  /// Creates or fully overwrites a review document.
  ///
  /// A new review should be passed with an empty [id]; the resulting
  /// Firestore auto-id is ignored since callers re-read via streams.
  Future<void> upsertReview(PerformanceReview review) {
    return _guard(() async {
      if (review.id.isEmpty) {
        await _reviews.add(_toMap(review));
      } else {
        await _reviews
            .doc(review.id)
            .set(_toMap(review), SetOptions(merge: true));
      }
    });
  }

  /// Transitions [id] from draft → submitted and stamps [submittedAt].
  Future<void> submitReview(String id) {
    return _guard(() async {
      final ref = _reviews.doc(id);
      final snap = await ref.get();
      if (!snap.exists) throw NotFoundFailure();

      final current = _fromDoc(snap);
      if (current.status != ReviewStatus.draft) {
        throw const ValidationFailure('Only draft reviews can be submitted.');
      }

      await ref.update(<String, dynamic>{
        'status': ReviewStatus.submitted.name,
        'submittedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<T> _guard<T>(Future<T> Function() action) {
    return action().catchError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }
}
