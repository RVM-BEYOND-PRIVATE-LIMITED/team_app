const { HttpError, MESSAGES, asyncRoute } = require('../lib/errors');
const { bodyWith, idParam, invalid } = require('../lib/validate');
const { buildFormat1PayoutPdf } = require('../lib/payoutSlipPdf');
const { recordAfter } = require('../lib/audit');

/**
 * Format 1 payout slips in the Team RVM app.
 *
 * Same server-side gate as the Scheduler web route: the employee comes from the token, the
 * request must belong to them, and it must be approved. The PDF is generated here so the
 * Flutter app does not need a PDF package.
 */

const MONTH_RE = /^\d{4}-(0[1-9]|1[0-2])$/;
const monthLabel = (month) => new Date(`${month}-01T00:00:00Z`)
  .toLocaleDateString('en-IN', { month: 'long', year: 'numeric', timeZone: 'UTC' });

function monthOf(value) {
  if (typeof value !== 'string' || !MONTH_RE.test(value)) throw invalid('Use a pay month in YYYY-MM format.');
  return value;
}

const view = (r) => ({
  id: r.id,
  employee_id: r.employee_id,
  month: r.month,
  status: r.status,
  requested_at: r.requested_at,
  decided_by_name: r.decided_by_name ?? null,
  decided_at: r.decided_at ?? null,
  hr_remark: r.hr_remark ?? null,
  download_count: r.download_count ?? 0,
  last_downloaded_at: r.last_downloaded_at ?? null,
});

/** GET /api/ess/me/payout-slips */
function listMyPayoutSlips({ store }) {
  return asyncRoute(async (req, res) => {
    const employeeId = req.auth.employee.id;
    const [entries, requests] = await Promise.all([
      store.listMyPayoutEntries(employeeId),
      store.listMyPayoutRequests(employeeId),
    ]);
    const latest = new Map();
    for (const r of requests || []) if (!latest.has(r.month)) latest.set(r.month, r);
    const months = (entries || []).map((e) => {
      const req = latest.get(e.month);
      return {
        month: e.month,
        net_paid_inr: e.net_paid_inr,
        payment_date: e.payment_date ?? null,
        status: req?.status ?? 'none',
        request_id: req?.id ?? null,
        hr_remark: req?.hr_remark ?? null,
        download_count: req?.download_count ?? 0,
      };
    });
    res.json({ months });
  });
}

/** POST /api/ess/me/payout-slips/request { month } */
function requestMyPayoutSlip({ store, now }) {
  return asyncRoute(async (req, res) => {
    const employee = req.auth.employee;
    const body = bodyWith(req, ['month']);
    const month = monthOf(body.month);
    const [entry, payrollEmployee] = await Promise.all([
      store.getPayoutEntry(employee.id, month),
      store.getEmployeePayroll(employee.id),
    ]);
    if (!entry || entry.net_paid_inr == null) {
      throw new HttpError(400, 'PAYROLL_NOT_FINALIZED', 'Your payout for that month has not been finalised yet.');
    }
    if (!entry.payment_date) {
      throw new HttpError(400, 'PAYMENT_DATE_MISSING', 'The payment date for that month has not been recorded yet.');
    }
    if (!payrollEmployee?.pan_number) {
      throw new HttpError(400, 'PAN_MISSING', 'PAN is not on your employee record yet. Ask HR to add it.');
    }
    const active = await store.getActivePayoutRequest(employee.id, month);
    if (active) {
      if (active.status === 'approved') return res.json({ request: view(active) });
      throw new HttpError(409, 'REQUEST_PENDING', 'Your request is already waiting for HR approval.');
    }
    const created = await store.createPayoutRequest({
      employee_id: employee.id,
      month,
      status: 'pending',
      requested_at: now().toISOString(),
    });
    await recordAfter(store, req, {
      action: 'payout_slip.requested', targetEmployeeId: employee.id, details: { month, request_id: created.id },
    });
    res.status(201).json({ request: view(created) });
  });
}

/** GET /api/ess/me/payout-slips/:requestId/pdf */
function downloadMyPayoutSlip({ store }) {
  return asyncRoute(async (req, res) => {
    const employee = req.auth.employee;
    const request = await store.getPayoutRequest(idParam(req.params.requestId));
    if (!request || request.employee_id !== employee.id) {
      throw new HttpError(404, 'NOT_FOUND', MESSAGES.NOT_FOUND);
    }
    if (request.status !== 'approved') {
      throw new HttpError(403, 'NOT_APPROVED', 'This payout slip has not been approved by HR.');
    }
    const [entry, payrollEmployee] = await Promise.all([
      store.getPayoutEntry(employee.id, request.month),
      store.getEmployeePayroll(employee.id),
    ]);
    if (!entry || entry.net_paid_inr == null) {
      throw new HttpError(409, 'PAYROLL_NOT_FINALIZED', 'The payout record for that month is not available.');
    }
    if (!entry.payment_date) {
      throw new HttpError(409, 'PAYMENT_DATE_MISSING', 'The payment date for that month is not recorded.');
    }
    if (!payrollEmployee?.pan_number) {
      throw new HttpError(409, 'PAN_MISSING', 'PAN is missing from the employee record.');
    }

    const buffer = await buildFormat1PayoutPdf({
      employeeName: payrollEmployee.full_name,
      panNumber: payrollEmployee.pan_number,
      monthLabel: monthLabel(request.month),
      paymentDate: entry.payment_date,
      netPaidInr: entry.net_paid_inr,
      bonusInr: entry.bonus_inr,
      refCode: entry.payout_ref || `RVM-PAY-${request.month}`,
      hrApprovedBy: request.decided_by_name,
    });
    const count = Number(request.download_count || 0) + 1;
    await store.updatePayoutRequest(request.id, {
      download_count: count, last_downloaded_at: new Date().toISOString(),
    });
    await recordAfter(store, req, {
      action: 'payout_slip.downloaded', targetEmployeeId: employee.id,
      details: { month: request.month, request_id: request.id, download_count: count },
    });

    res.setHeader('Content-Type', 'application/pdf');
    res.setHeader('Content-Disposition', `attachment; filename="RVM-Payout-${request.month}.pdf"`);
    res.end(buffer);
  });
}

module.exports = { listMyPayoutSlips, requestMyPayoutSlip, downloadMyPayoutSlip };
