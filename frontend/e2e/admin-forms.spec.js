const { test, expect } = require('@playwright/test');

/** The API is mocked in these tests; the shapes follow backend/app/schemas. */

const admin = { id: 1, role: 'admin', email: 'admin@example.com', full_name: 'Ada Admin', company_id: 1, status: 'active' };

const transfer = {
  id: 7,
  company_id: 1,
  user_id: 3,
  requested_by_id: 4,
  current_team_id: 1,
  target_team_id: 2,
  reason: 'Rebalance',
  status: 'pending',
  admin_comment: null,
  created_at: '2026-12-31T10:00:00Z',
  updated_at: null,
  target_user: { id: 3, full_name: 'Sam Seller', email: 'sam@example.com', role: 'sales' },
  requested_by: { id: 4, full_name: 'Mia Manager', email: 'mia@example.com', role: 'manager' },
  current_team: { id: 1, name: 'North' },
  target_team: { id: 2, name: 'South' },
};

const team = (id, name, manager) => ({ id, name, member_count: 1, manager, created_at: '2026-12-01' });

const responses = {
  '/auth/me': admin,
  '/admin/approvals': {
    approvals: [{ id: 9, name: 'Pat Pending', email: 'pat@example.com', role: 'sales', requested_at: '2026-12-31' }],
    total: 1,
  },
  '/admin/transfer-requests': { requests: [transfer], total: 1 },
  '/admin/teams': {
    teams: [team(1, 'North', { id: 4, name: 'Mia Manager' }), team(2, 'South', { id: 5, name: 'Noor Lead' })],
    total: 2,
  },
};

const user = (user_id, name, role, teamName) => ({
  id: `ACM00${user_id}`, user_id, name, email: `u${user_id}@example.com`, role, team: teamName,
  status: 'Active', joined_at: '2026-12-01', last_active: null,
});

async function mockApi(page, context) {
  const writes = [];
  await context.addCookies([{ name: 'access_token', value: 'mocked', url: 'http://127.0.0.1:3001' }]);
  await page.route('**/api/**', async (route) => {
    const request = route.request();
    const { pathname, searchParams } = new URL(request.url());
    const path = pathname.replace(/^\/api/, '');
    if (request.method() !== 'GET') {
      writes.push({ method: request.method(), path, body: request.postDataJSON() });
      return route.fulfill({ json: { message: 'ok' } });
    }
    if (path === '/admin/users') {
      const all = [
        user(3, 'Sam Seller', 'Sales', 'North'),
        user(4, 'Mia Manager', 'Manager', 'North'),
        user(5, 'Noor Lead', 'Manager', 'South'),
      ];
      const role = searchParams.get('role');
      const users = role ? all.filter((u) => u.role.toLowerCase() === role) : all;
      return route.fulfill({ json: { users, total: users.length } });
    }
    return route.fulfill({ json: responses[path] ?? {} });
  });
  return writes;
}

test('choosing "No Team" for a user sends team 0', async ({ page, context }) => {
  const writes = await mockApi(page, context);
  await page.goto('/admin/users');
  const row = page.getByRole('row', { name: /Sam Seller/ });

  await row.getByRole('combobox').nth(1).selectOption({ label: 'No Team' });

  await expect.poll(() => writes).toEqual([{ method: 'PUT', path: '/admin/users/3', body: { team_id: 0 } }]);
});

test('the transfers tab names the person and approves with a status', async ({ page, context }) => {
  const writes = await mockApi(page, context);
  await page.goto('/admin/approvals');
  await page.getByRole('button', { name: /Team Transfers/ }).click();
  const row = page.getByRole('row', { name: /Rebalance/ });
  await expect(row).toContainText('Sam Seller');
  await expect(row).toContainText('sales');

  await row.getByTitle('Approve Transfer').click();
  await expect(page.getByText('Confirming transfer for Sam Seller to South.')).toBeVisible();
  await page.getByRole('button', { name: 'Confirm Approve' }).click();

  await expect.poll(() => writes).toEqual([
    { method: 'POST', path: '/admin/transfer-requests/7/approve', body: { status: 'approved', admin_comment: '' } },
  ]);
});

test('approving a signup offers real managers and saves the choice', async ({ page, context }) => {
  const writes = await mockApi(page, context);
  await page.goto('/admin/approvals');
  await page.getByTitle('Approve', { exact: true }).click();
  const dialog = page.getByRole('heading', { name: 'Approve User' }).locator('..');
  const [, teamSelect, managerSelect] = await dialog.getByRole('combobox').all();

  await expect(managerSelect.getByRole('option')).toHaveText(['Select manager...', 'Mia Manager', 'Noor Lead']);
  await teamSelect.selectOption({ label: 'South' });
  await expect(managerSelect.getByRole('option')).toHaveText(['Select manager...', 'Noor Lead']);
  await managerSelect.selectOption({ label: 'Noor Lead' });
  await dialog.getByRole('button', { name: 'Approve' }).click();

  await expect.poll(() => writes).toEqual([
    { method: 'POST', path: '/admin/approvals/9/approve', body: null },
    { method: 'PUT', path: '/admin/users/9', body: { role: 'sales', team_id: '2', manager_id: 5 } },
  ]);
});
