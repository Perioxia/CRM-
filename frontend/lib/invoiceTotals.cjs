// What an order comes to before it is saved, worked out as the server does it
// (backend/app/services/finance/invoice_totals.py): in paise, the discount comes
// off each line pro rata and that line is then taxed, rounding half up.

const paise = (value) => BigInt(Math.round((Number(value) || 0) * 100));
const rupees = (value) => Number(value) / 100;
const half = (numerator, denominator) => (2n * numerator + denominator) / (2n * denominator);

// A whole number above 0, or null.
function parseQuantity(value) {
    const text = String(value ?? '').trim();
    const quantity = /^\d+$/.test(text) ? Number(text) : 0;
    return quantity > 0 ? quantity : null;
}

// lines: [{ quantity, unitPrice, taxRate }]; a line with no rate of its own takes companyRate.
// tax is null while a rate is still unknown.
function orderTotals({ lines, discount = 0, taxOverride = null, companyRate = null }) {
    const amounts = lines.map((line) => paise(line.unitPrice) * BigInt(parseQuantity(line.quantity) ?? 0));
    const subtotal = amounts.reduce((sum, amount) => sum + amount, 0n);
    const off = paise(discount);
    let running = 0n;
    let given = 0n;
    let tax = 0n;
    lines.forEach((line, index) => {
        running += amounts[index];
        const due = subtotal > 0n && off <= subtotal ? half(off * running, subtotal) : 0n;
        const taxable = amounts[index] - (due - given);
        given = due;
        const rate = line.taxRate ?? companyRate;
        if (rate === null) tax = null;
        else if (tax !== null) tax += half(taxable * paise(rate), 10000n);
    });
    if (taxOverride !== null) tax = paise(taxOverride);
    return {
        subtotal: rupees(subtotal),
        tax: tax === null ? null : rupees(tax),
        discount: rupees(off),
        total: tax === null ? null : rupees(subtotal - off + tax),
    };
}

const formatRupees = (value) =>
    `₹${Number(value || 0).toLocaleString('en-IN', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;

module.exports = { orderTotals, parseQuantity, formatRupees };
