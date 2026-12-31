/** Pages a company shares with its own customers: no login and no CRM chrome. */
const CUSTOMER_PREFIXES = ['/f', '/w', '/p', '/book', '/c'];

function isCustomerPath(pathname) {
  return CUSTOMER_PREFIXES.some((prefix) => pathname === prefix || pathname.startsWith(`${prefix}/`));
}

module.exports = { isCustomerPath };
