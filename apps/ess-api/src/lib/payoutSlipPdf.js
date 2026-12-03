const PDFDocument = require('pdfkit');

/**
 * Format 1 — Salary Payout Confirmation.
 *
 * Deliberately minimal: company, name, PAN, pay period, payment date, net paid, and the
 * footer that sends the employee to HR for the itemised slip. No HRA, no component
 * breakups, no deductions. Generated server-side so the approval gate and download audit
 * cannot be bypassed by a client.
 */

const COMPANY = 'RVM Beyond Private Limited';
const ADDRESS = '5R/5, 3rd Floor, Neelam Chowk, NIT 5, Faridabad, Haryana';
const TEAL = '#0F766E';
const INK = '#0F172A';
const MUTED = '#64748B';
const HAIR = '#CBD5E1';

const inr = (n) => `Rs ${Number(n).toLocaleString('en-IN', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
const dt = (d) => {
  if (!d) return '—';
  return new Date(`${String(d).slice(0, 10)}T00:00:00Z`).toLocaleDateString('en-IN', {
    day: '2-digit', month: 'short', year: 'numeric', timeZone: 'UTC',
  });
};

function buildFormat1PayoutPdf({
  employeeName, panNumber, monthLabel, paymentDate, netPaidInr, bonusInr = 0, refCode, hrApprovedBy,
}) {
  return new Promise((resolve, reject) => {
    try {
      const doc = new PDFDocument({
        size: 'A4',
        margin: 56,
        info: {
          Title: `Salary Payout Confirmation — ${monthLabel}`,
          Author: COMPANY,
          Subject: 'Format 1 Salary Payout Confirmation',
        },
      });
      const chunks = [];
      doc.on('data', (c) => chunks.push(c));
      doc.on('end', () => resolve(Buffer.concat(chunks)));
      doc.on('error', reject);

      const left = 56;
      const right = 539;
      const width = right - left;

      // Header
      doc.fillColor(INK).font('Helvetica-Bold').fontSize(18).text(COMPANY, left, 54, { width });
      doc.fillColor(MUTED).font('Helvetica').fontSize(9).text(ADDRESS, left, 78, { width });
      doc.fillColor(TEAL).font('Helvetica-Bold').fontSize(12).text('Salary Payout Confirmation', left, 108, { width, align: 'right' });
      doc.fillColor(MUTED).font('Helvetica').fontSize(8.5).text('Payment Advice', left, 126, { width, align: 'right' });
      doc.fillColor(MUTED).font('Helvetica').fontSize(8.5).text(`Ref: ${refCode || '—'}`, left, 140, { width, align: 'right' });

      doc.moveTo(left, 158).lineTo(right, 158).strokeColor(INK).lineWidth(1.5).stroke();

      // 2 x 2 field grid
      const top = 180;
      const rowH = 64;
      const colW = width / 2;
      const field = (label, value, x, y, mono = false) => {
        doc.fillColor(MUTED).font('Helvetica').fontSize(8).text(label.toUpperCase(), x, y, { width: colW - 18 });
        doc.fillColor(INK).font(mono ? 'Courier-Bold' : 'Helvetica-Bold').fontSize(12)
          .text(value || '—', x, y + 16, { width: colW - 18 });
      };
      field('Employee Name', employeeName, left, top);
      field('PAN Number', panNumber, left + colW, top, true);
      field('Pay Period', monthLabel, left, top + rowH);
      field('Date of Payment', dt(paymentDate), left + colW, top + rowH, true);

      doc.moveTo(left, top + rowH * 2 - 8).lineTo(right, top + rowH * 2 - 8).strokeColor(HAIR).lineWidth(0.8).stroke();

      // Net paid band
      const bandY = top + rowH * 2 + 18;
      doc.roundedRect(left, bandY, width, 74, 8).fillColor('#F0FDFA').fill();
      doc.fillColor(TEAL).font('Helvetica-Bold').fontSize(8.5)
        .text('NET AMOUNT PAID (BANK TRANSFER / NEFT)', left + 18, bandY + 16, { width: width - 36 });
      doc.fillColor(TEAL).font('Helvetica-Bold').fontSize(24)
        .text(inr(netPaidInr), left + 18, bandY + 32, { width: width - 36, align: 'right' });
      if (Number(bonusInr) > 0) {
        doc.fillColor(MUTED).font('Helvetica').fontSize(8.5)
          .text(`Bonus included: ${inr(bonusInr)}`, left + 18, bandY + 60, { width: width - 36, align: 'right' });
      }

      // Notices
      doc.fillColor(INK).font('Helvetica-Bold').fontSize(8.5)
        .text('Note', left, bandY + 104, { width });
      doc.fillColor(MUTED).font('Helvetica').fontSize(9)
        .text('For complete salary slip with details, contact hr@rvmcat.org.', left, bandY + 118, { width });

      doc.moveTo(left, bandY + 152).lineTo(right, bandY + 152).strokeColor(HAIR).lineWidth(0.8).stroke();
      doc.fillColor(MUTED).font('Helvetica').fontSize(8)
        .text('HR Approved · System-generated payment advice', left, bandY + 164, { width });
      if (hrApprovedBy) {
        doc.fillColor(MUTED).font('Helvetica').fontSize(8)
          .text(`Approved by: ${hrApprovedBy}`, left, bandY + 178, { width });
      }

      // Footer
      doc.fillColor('#94A3B8').font('Helvetica').fontSize(7.5)
        .text(`${COMPANY} · ${ADDRESS}`, left, 790, { width, align: 'center' });
      doc.fillColor('#94A3B8').font('Helvetica').fontSize(7.5)
        .text('This is a payment advice, not an itemised statutory wage slip.', left, 802, { width, align: 'center' });

      doc.end();
    } catch (err) {
      reject(err);
    }
  });
}

module.exports = { buildFormat1PayoutPdf, COMPANY, ADDRESS };
