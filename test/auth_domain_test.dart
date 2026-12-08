import 'package:flutter_test/flutter_test.dart';

import 'package:hr_withfirebase/features/auth/domain/user.dart';
import 'package:hr_withfirebase/features/auth/domain/user_permissions.dart';

AuthenticatedUser _user(UserRole role, {String? departmentId}) {
  return AuthenticatedUser(
    uid: 'u1',
    email: 'user@example.com',
    role: role,
    departmentId: departmentId,
  );
}

void main() {
  group('UserRole parsing', () {
    test('accepts the canonical claim strings', () {
      expect(UserRole.fromClaim('hr_admin'), UserRole.hrAdmin);
      expect(UserRole.fromClaim('hrAdmin'), UserRole.hrAdmin);
      expect(UserRole.fromClaim('manager'), UserRole.manager);
      expect(UserRole.fromClaim('employee'), UserRole.employee);
    });

    test('falls back to employee for unknown or missing values', () {
      expect(UserRole.fromClaim(null), UserRole.employee);
      expect(UserRole.fromClaim(''), UserRole.employee);
      expect(UserRole.fromClaim('superuser'), UserRole.employee);
    });

    test('claimName round-trips through fromClaim', () {
      for (final role in UserRole.values) {
        expect(UserRole.fromClaim(role.claimName), role);
      }
    });
  });

  group('UserRolePermissions', () {
    test('leave approval is HR + manager only', () {
      expect(_user(UserRole.hrAdmin).canApproveLeave, isTrue);
      expect(_user(UserRole.manager).canApproveLeave, isTrue);
      expect(_user(UserRole.employee).canApproveLeave, isFalse);
    });

    test('profile editing, compensation and audit are HR only', () {
      final hr = _user(UserRole.hrAdmin);
      expect(hr.canEditEmployeeProfiles, isTrue);
      expect(hr.canViewCompensation, isTrue);
      expect(hr.canViewAuditLogs, isTrue);

      final manager = _user(UserRole.manager);
      expect(manager.canEditEmployeeProfiles, isFalse);
      expect(manager.canViewCompensation, isFalse);
      expect(manager.canViewAuditLogs, isFalse);
    });

    test('directory visibility includes manager', () {
      expect(_user(UserRole.employee).canViewFullDirectory, isFalse);
      expect(_user(UserRole.manager).canViewFullDirectory, isTrue);
    });

    test('reviewable department scope: null for HR, own for manager', () {
      expect(_user(UserRole.hrAdmin).reviewableDepartmentId, isNull);
      expect(
        _user(UserRole.manager, departmentId: 'd2').reviewableDepartmentId,
        'd2',
      );
    });
  });
}
