/** An amount in the currency it is stored in, grouped the Indian way. */
function formatMoney(amount, currency = "INR", minimumFractionDigits = 0) {
  return new Intl.NumberFormat("en-IN", {
    style: "currency",
    currency,
    minimumFractionDigits,
    maximumFractionDigits: 2,
  }).format(Number(amount) || 0);
}

module.exports = { formatMoney };
