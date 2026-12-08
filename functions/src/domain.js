/**
 * Pure domain helpers shared by the Cloud Functions — no Firebase imports
 * so they stay unit-testable with plain `node --test`.
 */

'use strict';

// ── Leave ─────────────────────────────────────────────────────────────────────

const LEAVE_ENTITLEMENTS = Object.freeze({
  annual: 20,
  sick: 10,
  maternity: 90,
  paternity: 5,
  unpaid: 0,
});

/** Working days spanned by a request (inclusive of both endpoints). */
function leaveWorkingDays({ startDate, endDate }) {
  const start = toUtcMidnight(startDate);
  const end = toUtcMidnight(endDate);
  if (end < start) return 0;
  return Math.round((end - start) / 86_400_000) + 1;
}

/** True when the request fits within the remaining balance for its type. */
function hasSufficientBalance({ type, totalDays, usedDays, startDate, endDate }) {
  const remaining = (totalDays ?? LEAVE_ENTITLEMENTS[type] ?? 0) - (usedDays ?? 0);
  return leaveWorkingDays({ startDate, endDate }) <= remaining;
}

function toUtcMidnight(dateLike) {
  const d = new Date(dateLike);
  return Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate());
}

// ── Payroll ───────────────────────────────────────────────────────────────────

/** Rounds to 2 decimals in a way safe for money (avoids float dust). */
function money(value) {
  return Math.round((Number(value) || 0) * 100) / 100;
}

/**
 * Computes gross / net pay from a flat salary map, matching the Flutter
 * `SalaryStructure.grossSalary` / `netSalary` getters exactly.
 */
function computePay(salary) {
  const gross =
    (salary.baseSalary || 0) +
    (salary.transportAllowance || 0) +
    (salary.housingAllowance || 0) +
    (salary.mealAllowance || 0) +
    (salary.overtimePay || 0) +
    (salary.bonus || 0);

  const deductions =
    (salary.taxDeduction || 0) +
    (salary.nssf || 0) +
    (salary.unpaidLeaveDeduction || 0);

  return { gross: money(gross), net: money(gross - deductions) };
}

/** Previous (year, month) of a given UTC year/month pair. */
function previousPeriod(year, month) {
  return month === 1 ? { year: year - 1, month: 12 } : { year, month: month - 1 };
}

/** Deterministic payroll doc id: one draft per employee per period. */
function payrollDocId(employeeId, year, month) {
  return `${employeeId}_${year}-${String(month).padStart(2, '0')}`;
}

// ── Validation ───────────────────────────────────────────────────────────────

const ROLES = ['hr_admin', 'manager', 'employee'];

function isValidRole(role) {
  return ROLES.includes(role);
}

module.exports = {
  LEAVE_ENTITLEMENTS,
  leaveWorkingDays,
  hasSufficientBalance,
  computePay,
  money,
  previousPeriod,
  payrollDocId,
  isValidRole,
};
