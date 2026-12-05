import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/failure.dart';
import '../domain/leave_repository.dart';
import '../domain/leave_request.dart';

/// Firestore-backed [LeaveRepository].
///
/// Reviews run inside `runTransaction` so the leave request document and
/// the `leave_balances/{employeeId}_{type}` document are updated
/// atomically, preventing race conditions during balance deductions.
class LeaveRepositoryImpl implements LeaveRepository {
  LeaveRepositoryImpl(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _requests =>
      _firestore.collection('leave_requests');

  CollectionReference<Map<String, dynamic>> get _balances =>
      _firestore.collection('leave_balances');

  Map<String, dynamic> _toMap(LeaveRequest r) => <String, dynamic>{
        'employeeId': r.employeeId,
        'employeeName': r.employeeName,
        'type': r.type.name,
        'startDate': Timestamp.fromDate(r.startDate),
        'endDate': Timestamp.fromDate(r.endDate),
        'status': r.status.name,
        'requestedAt': FieldValue.serverTimestamp(),
        'reason': r.reason,
        'reviewedBy': r.reviewedBy,
        'reviewedAt': r.reviewedAt == null
            ? null
            : Timestamp.fromDate(r.reviewedAt!),
      };

  LeaveRequest _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return LeaveRequest(
      id: doc.id,
      employeeId: (data['employeeId'] as String?) ?? '',
      employeeName: (data['employeeName'] as String?) ?? '',
      type: LeaveType.values.asNameMap()[data['type'] as String?] ??
          LeaveType.annual,
      startDate: (data['startDate'] as Timestamp?)?.toDate() ??
          DateTime.now(),
      endDate: (data['endDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: LeaveStatus.values.asNameMap()[data['status'] as String?] ??
          LeaveStatus.pending,
      requestedAt: (data['requestedAt'] as Timestamp?)?.toDate() ??
          DateTime.now(),
      reason: data['reason'] as String?,
      reviewedBy: data['reviewedBy'] as String?,
      reviewedAt: (data['reviewedAt'] as Timestamp?)?.toDate(),
    );
  }

  @override
  Stream<List<LeaveRequest>> watchPending() {
    return _requests
        .where('status', isEqualTo: 'pending')
        .orderBy('requestedAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs.map(_fromDoc).toList(),
        );
  }

  @override
  Stream<List<LeaveRequest>> watchEmployeeRequests(String employeeId) {
    return _requests
        .where('employeeId', isEqualTo: employeeId)
        .orderBy('requestedAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs.map(_fromDoc).toList(),
        );
  }

  @override
  Future<LeaveRequest> submit(LeaveRequest request) {
    return _guard(() async {
      final doc = await _requests.add(_toMap(request));
      return request.copyWith(id: doc.id);
    });
  }

  @override
  Future<void> review({
    required String requestId,
    required LeaveStatus newStatus,
    required String reviewerId,
  }) {
    return _guard(() async {
      // The whole transition is one atomic unit: read the request, check
      // it is pending, update status, and decrement the balance only on
      // approval.
      await _firestore.runTransaction((tx) async {
        final requestRef = _requests.doc(requestId);
        final requestSnap = await tx.get(requestRef);

        if (!requestSnap.exists) {
          throw NotFoundFailure();
        }
        final current = _fromDoc(requestSnap);
        if (!current.isPending) {
          throw const ValidationFailure(
            'Only pending requests can be reviewed.',
          );
        }

        tx.update(requestRef, <String, dynamic>{
          'status': newStatus.name,
          'reviewedBy': reviewerId,
          'reviewedAt': FieldValue.serverTimestamp(),
        });

        if (newStatus == LeaveStatus.approved) {
          final balanceRef =
              _balances.doc('${current.employeeId}_${current.type.name}');
          final balanceSnap = await tx.get(balanceRef);
          final data = balanceSnap.data() ?? const <String, dynamic>{};
          final used = (data['usedDays'] as num?)?.toInt() ?? 0;
          final total = (data['totalDays'] as num?)?.toInt() ?? 0;

          if (current.workingDays > total - used) {
            throw const ValidationFailure(
              'Insufficient leave balance to approve this request.',
            );
          }

          tx.set(
            balanceRef,
            <String, dynamic>{
              'employeeId': current.employeeId,
              'type': current.type.name,
              'totalDays': total,
              'usedDays': used + current.workingDays,
            },
            SetOptions(merge: true),
          );
        }
      });
    });
  }

  @override
  Future<LeaveBalance> balance({
    required String employeeId,
    required LeaveType type,
  }) {
    return _guard(() async {
      final doc =
          await _balances.doc('${employeeId}_${type.name}').get();
      final data = doc.data() ?? const <String, dynamic>{};
      return LeaveBalance(
        employeeId: employeeId,
        type: type,
        totalDays: (data['totalDays'] as num?)?.toInt() ?? 0,
        usedDays: (data['usedDays'] as num?)?.toInt() ?? 0,
      );
    });
  }

  Future<T> _guard<T>(Future<T> Function() action) {
    return action().catchError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }
}
