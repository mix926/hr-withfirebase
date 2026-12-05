import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/failure.dart';
import '../domain/expense_claim.dart';

/// Firestore-backed expense claim repository with Firebase Storage receipt
/// uploads.
///
/// Receipts are stored at `receipts/{employeeId}/{uuid}.jpg`.  The download
/// URL is persisted alongside the claim document so the UI can display or
/// share it without an extra round-trip.
class ExpenseRepositoryImpl {
  ExpenseRepositoryImpl(this._firestore, this._storage);

  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;

  static const _uuid = Uuid();

  CollectionReference<Map<String, dynamic>> get _claims =>
      _firestore.collection('expense_claims');

  // ── Serialization ────────────────────────────────────────────────────────────

  Map<String, dynamic> _toMap(ExpenseClaim c) => {
        'employeeId': c.employeeId,
        'employeeName': c.employeeName,
        'title': c.title,
        'amount': c.amount,
        'currency': c.currency,
        'category': c.category.name,
        'date': Timestamp.fromDate(c.date),
        'receiptUrl': c.receiptUrl,
        'status': c.status.name,
        'submittedAt': FieldValue.serverTimestamp(),
        'reviewedBy': c.reviewedBy,
        'reviewedAt':
            c.reviewedAt == null ? null : Timestamp.fromDate(c.reviewedAt!),
        'notes': c.notes,
      };

  ExpenseClaim _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ExpenseClaim(
      id: doc.id,
      employeeId: (data['employeeId'] as String?) ?? '',
      employeeName: (data['employeeName'] as String?) ?? '',
      title: (data['title'] as String?) ?? '',
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
      currency: (data['currency'] as String?) ?? 'USD',
      category: ExpenseCategory.values.asNameMap()[
              data['category'] as String?] ??
          ExpenseCategory.other,
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      receiptUrl: data['receiptUrl'] as String?,
      status: ExpenseStatus.values.asNameMap()[data['status'] as String?] ??
          ExpenseStatus.pending,
      submittedAt:
          (data['submittedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      reviewedBy: data['reviewedBy'] as String?,
      reviewedAt: (data['reviewedAt'] as Timestamp?)?.toDate(),
      notes: data['notes'] as String?,
    );
  }

  // ── Queries ──────────────────────────────────────────────────────────────────

  /// Live stream of an employee's own claims, newest first.
  Stream<List<ExpenseClaim>> watchMyExpenses(String employeeId) {
    return _claims
        .where('employeeId', isEqualTo: employeeId)
        .orderBy('submittedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList())
        .handleError((Object error, StackTrace stack) {
      throw mapFirebaseError(error, stackTrace: stack);
    });
  }

  /// Live stream of all pending claims (HR / finance queue).
  Stream<List<ExpenseClaim>> watchPendingExpenses() {
    return _claims
        .where('status', isEqualTo: 'pending')
        .orderBy('submittedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList())
        .handleError((Object error, StackTrace stack) {
      throw mapFirebaseError(error, stackTrace: stack);
    });
  }

  // ── Mutations ────────────────────────────────────────────────────────────────

  /// Submits a new claim, optionally uploading [receipt] to Firebase Storage
  /// first.  The download URL is embedded in the Firestore document.
  Future<void> submitClaim(ExpenseClaim claim, [File? receipt]) {
    return _guard(() async {
      String? receiptUrl;
      if (receipt != null) {
        final ext = receipt.path.split('.').last;
        final path =
            'receipts/${claim.employeeId}/${_uuid.v4()}.$ext';
        final ref = _storage.ref(path);
        await ref.putFile(receipt);
        receiptUrl = await ref.getDownloadURL();
      }
      await _claims.add(_toMap(claim.copyWith(receiptUrl: receiptUrl)));
    });
  }

  /// Updates the status of a claim and records the reviewer.
  Future<void> reviewClaim(
    String id,
    ExpenseStatus status,
    String reviewerId,
  ) {
    return _guard(() async {
      final ref = _claims.doc(id);
      final snap = await ref.get();
      if (!snap.exists) throw NotFoundFailure();

      final current = _fromDoc(snap);
      if (!current.isPending) {
        throw const ValidationFailure(
          'Only pending claims can be reviewed.',
        );
      }

      await ref.update(<String, dynamic>{
        'status': status.name,
        'reviewedBy': reviewerId,
        'reviewedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<T> _guard<T>(Future<T> Function() action) {
    return action().catchError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }
}
