'use strict';

const test = require('node:test');
const assert = require('node:assert');

const {
  LEAVE_ENTITLEMENTS,
  leaveWorkingDays,
  hasSufficientBalance,
  computePay,
  previousPeriod,
  payrollDocId,
  isValidRole,
} = require('../src/domain');

// ── Leave ─────────────────────────────────────────────────────────────────

test('working days are inclusive of both endpoints', () => {
  const days = leaveWorkingDays({
    startDate: '2026-03-02T00:00:00Z',
    endDate: '2026-03-06T00:00:00Z',
  });
  assert.strictEqual(days, 5);
});

test('same-day leave counts as one working day', () => {
  assert.strictEqual(
    leaveWorkingDays({ startDate: '2026-03-02', endDate: '2026-03-02' }),
    1,
  );
});

test('reversed range yields zero working days', () => {
  assert.strictEqual(
    leaveWorkingDays({ startDate: '2026-03-06', endDate: '2026-03-02' }),
    0,
  );
});

test('balance guard accepts a request that fits', () => {
  assert.strictEqual(
    hasSufficientBalance({
      type: 'annual',
      totalDays: 20,
      usedDays: 15,
      startDate: '2026-03-01',
      endDate: '2026-03-05',
    }),
    true,
  );
});

test('balance guard rejects a request that exceeds remaining days', () => {
  assert.strictEqual(
    hasSufficientBalance({
      type: 'annual',
      totalDays: 20,
      usedDays: 15,
      startDate: '2026-03-01',
      endDate: '2026-03-10',
    }),
    false,
  );
});

test('missing balance document falls back to entitlement', () => {
  assert.strictEqual(
    hasSufficientBalance({
      type: 'sick',
      totalDays: undefined,
      usedDays: 0,
      startDate: '2026-03-01',
      endDate: '2026-03-09',
    }),
    true,
  );
});

test('default entitlements are the statutory defaults', () => {
  assert.deepStrictEqual(LEAVE_ENTITLEMENTS, {
    annual: 20,
    sick: 10,
    maternity: 90,
    paternity: 5,
    unpaid: 0,
  });
});

// ── Payroll ────────────────────────────────────────────────────────────────

test('computePay matches the Flutter gross/net getters', () => {
  const { gross, net } = computePay({
    baseSalary: 3000,
    transportAllowance: 200,
    housingAllowance: 500,
    mealAllowance: 100,
    overtimePay: 50,
    bonus: 300,
    taxDeduction: 400,
    nssf: 180,
    unpaidLeaveDeduction: 70,
  });
  assert.strictEqual(gross, 4150);
  assert.strictEqual(net, 3500);
});

test('computePay tolerates missing fields and float dust', () => {
  const { gross, net } = computePay({
    baseSalary: 1000.005,
    bonus: 0.004,
    taxDeduction: 100.10,
  });
  assert.strictEqual(gross, 1000.01);
  assert.strictEqual(net, 899.91);
});

test('previousPeriod rolls January back to December', () => {
  assert.deepStrictEqual(previousPeriod(2026, 1), { year: 2025, month: 12 });
  assert.deepStrictEqual(previousPeriod(2026, 6), { year: 2026, month: 5 });
});

test('payroll doc id is deterministic per employee and period', () => {
  assert.strictEqual(payrollDocId('abc', 2026, 3), 'abc_2026-03');
  assert.strictEqual(payrollDocId('abc', 2026, 11), 'abc_2026-11');
});

// ── Roles ──────────────────────────────────────────────────────────────────

test('role validation accepts the three canonical roles only', () => {
  for (const role of ['hr_admin', 'manager', 'employee']) {
    assert.ok(isValidRole(role));
  }
  for (const bad of ['admin', 'HR', '', null, undefined]) {
    assert.ok(!isValidRole(bad));
  }
});
