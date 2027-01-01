const { test } = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { formatMoney } = require("./money.cjs");

const read = (file) => fs.readFileSync(path.join(__dirname, "..", file), "utf8");

test("money is shown in the record's own currency, rupees by default", () => {
  assert.equal(formatMoney(29, "INR"), "₹29");
  assert.equal(formatMoney(125000), "₹1,25,000");
  assert.equal(formatMoney(1180, "INR", 2), "₹1,180.00");
  assert.equal(formatMoney(29, "USD"), "$29");
});

test("platform plans and client invoices use it, not a dollar sign", () => {
  const plans = read("app/platform/plans/page.jsx");
  assert.match(plans, /formatMoney\(plan\.price_monthly, plan\.currency\)/);
  const client = read("components/clients/ClientDetailPage.jsx");
  assert.match(client, /formatMoney\(inv\.total, 'INR', 2\)/);
  assert.doesNotMatch(client, /\$\{inv\.total/);
});

test("clearing a GSTIN sends an empty string; the server ignores null", () => {
  const field = read("components/clients/ClientGstinField.jsx");
  assert.match(field, /\{ gstin: value\.trim\(\) \}/);
});

test("ticking a follow-up completes it; PUT has no status field", () => {
  const page = read("app/sales/follow-ups/page.jsx");
  assert.match(page, /api\.post\(`\/follow-ups\/\$\{id\}\/complete`, \{ outcome \}\)/);
  assert.doesNotMatch(page, /api\.put\(`\/follow-ups/);
});

test("making a quote share link refreshes the quotes only, so the card keeps the new URL", () => {
  const deal = read("components/deals/DealDetailPage.jsx");
  assert.match(deal, /shareActive=\{q\.share_active\}\s+onChange=\{refreshQuotes\}/);
});

test("the quote form reads the company validity from the endpoint every role may call", () => {
  const form = read("components/quotes/QuotationWizard.jsx");
  assert.match(form, /api\.get\('\/quotes\/defaults'\)/);
  assert.doesNotMatch(form, /admin\/settings/);
});
