const { test } = require('node:test');
const assert = require('node:assert');
const { orderTotals, parseQuantity } = require('./invoiceTotals.cjs');

const mixed = [
    { quantity: '1', unitPrice: 900, taxRate: 18 },
    { quantity: '1', unitPrice: 100, taxRate: 0 },
    { quantity: '1', unitPrice: 750, taxRate: 28 },
];

test('the discount comes off each line before tax, as the server does it', () => {
    assert.deepStrictEqual(orderTotals({ lines: mixed, discount: 100 }),
        { subtotal: 1750, tax: 350.74, discount: 100, total: 2000.74 });
});

test('a line with no rate takes the company rate, and 0 stays 0', () => {
    const lines = [{ quantity: 1, unitPrice: 1000, taxRate: null }];
    assert.strictEqual(orderTotals({ lines, companyRate: 12 }).total, 1120);
    assert.strictEqual(orderTotals({ lines, companyRate: 0 }).total, 1000);
    assert.strictEqual(orderTotals({ lines }).tax, null);
});

test('tax is rounded to the paisa, half up', () => {
    assert.strictEqual(orderTotals({ lines: [{ quantity: 1, unitPrice: 4934.25, taxRate: 18 }] }).tax, 888.17);
});

test('a typed tax replaces the line taxes', () => {
    assert.strictEqual(orderTotals({ lines: mixed, discount: 100, taxOverride: 5 }).total, 1655);
});

test('only a whole number above 0 is a quantity', () => {
    for (const bad of ['0', '', '2.9', '-1', 'x', null]) assert.strictEqual(parseQuantity(bad), null, String(bad));
    assert.strictEqual(parseQuantity(' 3 '), 3);
});
