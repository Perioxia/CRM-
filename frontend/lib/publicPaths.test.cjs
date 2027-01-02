const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const { isCustomerPath } = require('./publicPaths.cjs');

test('every page a company shares with its customers works without a login', () => {
  for (const pathname of ['/f/acme', '/w/acme', '/p/invoice/t', '/p/quote/t', '/p/pay/t', '/book/acme', '/c/acme']) {
    assert.ok(isCustomerPath(pathname), pathname);
    assert.ok(fs.existsSync(path.join(__dirname, '..', 'app', pathname.split('/')[1])), pathname);
  }
});

test('CRM pages that start with the same letters stay private', () => {
  for (const pathname of ['/cases', '/campaigns', '/chat', '/profile', '/finance', '/platform/login', '/booking']) {
    assert.ok(!isCustomerPath(pathname), pathname);
  }
});
