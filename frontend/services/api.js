import axios from 'axios';
import { createRenewer, shouldRenew } from '../lib/authRefresh.cjs';
import { isCustomerPath } from '../lib/publicPaths.cjs';

// Always same-origin `/api` so Next.js rewrites (next.config.mjs → BACKEND_URL) handle the hop.
// The browser never calls AWS directly → no CORS. Do not set NEXT_PUBLIC_API_URL to another host
// unless you also configure CORS on the API for https://crm.perioxia.com.
const API_BASE_URL = '';
const ACTIVE_TEAM_KEY = 'crm.activeTeamId';
const api = axios.create({
  baseURL: `${API_BASE_URL}/api`,
  withCredentials: true,
  headers: {
    'Content-Type': 'application/json',
  },
});

api.interceptors.request.use((config) => {
  if (typeof FormData !== 'undefined' && config.data instanceof FormData) {
    if (config.headers && typeof config.headers.delete === 'function') {
      config.headers.delete('Content-Type');
    } else if (config.headers) {
      delete config.headers['Content-Type'];
    }
  }
  if (typeof window !== 'undefined') {
    const teamId = window.localStorage.getItem(ACTIVE_TEAM_KEY);
    if (teamId) {
      config.headers = config.headers || {};
      config.headers['X-Team-Id'] = teamId;
    }
  }
  return config;
});

const renewLogin = createRenewer({
  refresh: () => api.post('/auth/refresh'),
  locks: typeof navigator !== 'undefined' ? navigator.locks : undefined,
});

// Response interceptor: renew an expired login once and retry, otherwise handle 401 globally
// The server sends this to a company admin whose plan has lapsed (services/billing/lapse.py).
const PAYMENT_OVERDUE = 'Subscription payment overdue. Renew your plan to continue.';

api.interceptors.response.use(
  (response) => response,
  async (error) => {
    if (!error.response) {
      console.warn('NETWORK_ERROR: Backend unreachable (check /api rewrite and BACKEND_URL)');
    }

    if (shouldRenew(error)) {
      error.config._authRetried = true;
      const renewed = await renewLogin().then(() => true, () => false);
      if (renewed) return api(error.config);
    }

    if (error.response?.status === 403 && error.response.data?.detail === PAYMENT_OVERDUE) {
      if (typeof window !== 'undefined' && window.location.pathname !== '/settings/billing') {
        window.location.href = '/settings/billing';
      }
    }

    if (error.response?.status === 401) {
      if (typeof window !== 'undefined') {
        // Do not force redirect if we are already on a public auth page
        const publicPaths = ['/login', '/signup', '/accept-invite', '/forgot-password', '/reset-password', '/platform/login', '/settings/security', '/privacy'];
        const path = window.location.pathname;
        const isPublicPath = path === '/' || isCustomerPath(path) || publicPaths.some(p => path.startsWith(p));

        if (!isPublicPath) {
          window.location.href = '/login';
        }
      }
    }
    return Promise.reject(error);
  }
);

export default api;

export function setActiveTeamId(teamId) {
  if (typeof window === 'undefined') return;
  if (teamId === null || teamId === undefined || teamId === '') {
    window.localStorage.removeItem(ACTIVE_TEAM_KEY);
  } else {
    window.localStorage.setItem(ACTIVE_TEAM_KEY, String(teamId));
  }
}

export function getActiveTeamId() {
  if (typeof window === 'undefined') return null;
  return window.localStorage.getItem(ACTIVE_TEAM_KEY);
}

export const twoFactor = {
  status: () => api.get('/auth/2fa/status').then(r => r.data),
  setup: (setupToken) => api.post('/auth/2fa/setup', {}, setupToken ? { headers: { 'X-Setup-Token': setupToken } } : {}).then(r => r.data),
  confirm: (code, setupToken) => api.post('/auth/2fa/confirm', { code }, setupToken ? { headers: { 'X-Setup-Token': setupToken } } : {}).then(r => r.data),
  disable: (password) => api.post('/auth/2fa/disable', { password }).then(r => r.data),
  regenerate: (password) => api.post('/auth/2fa/recovery-codes/regenerate', { password }).then(r => r.data),
  verify: (mfa_token, code) => api.post('/auth/2fa/verify', { mfa_token, code }).then(r => r.data),
};

export const companySecurity = {
  getRequire2FA: () => api.get('/company/security').then(r => r.data),
  setRequire2FA: (require_2fa) => api.patch('/company/security', { require_2fa }).then(r => r.data),
};

export const apiKeys = {
  list: () => api.get('/api-keys').then(r => r.data),
  create: (name, access) => api.post('/api-keys', { name, access }).then(r => r.data),
  revoke: (id) => api.delete(`/api-keys/${id}`),
};

export const outboundWebhooks = {
  list: () => api.get('/webhooks/endpoints').then(r => r.data),
  create: (url, events) => api.post('/webhooks/endpoints', { url, events }).then(r => r.data),
  remove: (id) => api.delete(`/webhooks/endpoints/${id}`),
};
