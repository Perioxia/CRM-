'use client';

import { useCallback, useEffect, useState } from 'react';
import { useAuth } from '../../../contexts/AuthContext';
import { useT } from '../../../contexts/LocaleContext';
import api from '../../../services/api';
import { formatMoney } from '../../../lib/money.cjs';

const STATUS_LABELS = { trialing: 'Trial', active: 'Active', past_due: 'Payment overdue', cancelled: 'Cancelled' };

function apiDetail(err, fallback) {
  const detail = err?.response?.data?.detail;
  return typeof detail === 'string' && detail.trim() ? detail : fallback;
}

const formatDate = (value) => (value ? new Date(value).toLocaleDateString('en-IN') : null);

export default function BillingPage() {
  const t = useT();
  const { user } = useAuth();
  const allowed = user?.role === 'admin';
  const [subscription, setSubscription] = useState(null);
  const [plans, setPlans] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [busyPlan, setBusyPlan] = useState(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError('');
    try {
      const planRes = await api.get('/billing/plans');
      setPlans(planRes.data.plans || []);
      const subRes = await api.get('/billing/subscription').catch((err) => {
        if (err.response?.status === 404) return { data: null };
        throw err;
      });
      setSubscription(subRes.data);
    } catch (err) {
      setError(apiDetail(err, t('Could not load billing.')));
    } finally {
      setLoading(false);
    }
  }, [t]);

  useEffect(() => {
    if (allowed) load();
    else setLoading(false);
  }, [allowed, load]);

  const choose = async (planId) => {
    setBusyPlan(planId);
    setError('');
    try {
      const res = await api.post('/billing/checkout', { plan_id: planId });
      if (res.data.short_url) window.location.assign(res.data.short_url);
      else setError(t('Online payment is not set up yet. Contact support to renew.'));
    } catch (err) {
      setError(apiDetail(err, t('Could not start the payment.')));
    } finally {
      setBusyPlan(null);
    }
  };

  if (!allowed) {
    return <p className="max-w-3xl mx-auto px-6 py-12 text-sm text-muted">{t('Only the company admin can manage billing.')}</p>;
  }

  return (
    <div className="max-w-3xl mx-auto px-6 py-8 space-y-5">
      <h1 className="text-xl font-bold text-primary">{t('Billing')}</h1>
      {error && <p className="text-sm text-error">{error}</p>}
      {loading && <p className="text-sm text-muted">{t('Loading…')}</p>}

      {!loading && subscription && (
        <div className="bg-surface border border-border rounded p-5 text-sm space-y-1">
          <p className="font-semibold text-primary">
            {subscription.plan.name} · {t(STATUS_LABELS[subscription.status] || subscription.status)}
          </p>
          {subscription.current_period_end && (
            <p className="text-muted">{t('Paid until')} {formatDate(subscription.current_period_end)}</p>
          )}
          {subscription.access_ends_at && (
            <p className="text-error">
              {t('Access stops on')} {formatDate(subscription.access_ends_at)} {t('unless the plan is renewed.')}
            </p>
          )}
        </div>
      )}

      {!loading && (
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
          {plans.map((plan) => (
            <div key={plan.id} className="bg-surface border border-border rounded p-5 flex flex-col gap-3">
              <div>
                <h2 className="font-semibold text-primary">{plan.name}</h2>
                <p className="text-2xl font-semibold text-primary">
                  {formatMoney(plan.price_monthly, plan.currency)}
                  <span className="text-sm font-normal text-muted"> / {t('month')}</span>
                </p>
              </div>
              <p className="text-xs text-muted">
                {plan.max_users} {t('users')} · {plan.max_teams} {t('teams')}
              </p>
              <button
                type="button"
                className="btn btn-primary mt-auto disabled:opacity-50"
                disabled={!plan.can_checkout || busyPlan !== null}
                onClick={() => choose(plan.id)}
              >
                {busyPlan === plan.id ? t('Loading…') : plan.can_checkout ? t('Pay for this plan') : t('Contact support')}
              </button>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
