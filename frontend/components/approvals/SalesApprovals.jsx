'use client';

import { Suspense, useCallback, useEffect, useState } from 'react';
import Link from 'next/link';
import { usePathname, useSearchParams } from 'next/navigation';
import { Download, Loader2 } from 'lucide-react';
import api from '../../services/api';
import { useNotification } from '../../contexts/NotificationContext';
import { useT } from '../../contexts/LocaleContext';

function apiDetail(err, fallback) {
  const detail = err?.response?.data?.detail;
  return typeof detail === 'string' && detail.trim() ? detail : fallback;
}

function money(v) {
  return `₹${Number(v || 0).toLocaleString('en-IN', { minimumFractionDigits: 2 })}`;
}

export function usePendingSalesApprovals() {
  const [data, setData] = useState(null);
  const [error, setError] = useState('');

  const reload = useCallback(async () => {
    try {
      const res = await api.get('/approvals/pending');
      setData(res.data);
      setError('');
    } catch (err) {
      setError(apiDetail(err, 'Could not load approvals.'));
    }
  }, []);

  useEffect(() => {
    reload();
  }, [reload]);

  return { data, error, reload };
}

/** Quotes or deals waiting for an MD or admin decision. `kind` is 'quotes' or 'deals'. */
export function SalesApprovalList({ kind, queue }) {
  const t = useT();
  const pathname = usePathname();
  const { showToast } = useNotification();
  const [busyId, setBusyId] = useState(null);
  const isQuotes = kind === 'quotes';
  const { data, error, reload } = queue;

  const decide = async (item, action) => {
    const label = isQuotes ? item.quote_number : item.title;
    if (action === 'reject' && !window.confirm(`${t('Reject')} ${label}?`)) return;
    setBusyId(item.id);
    try {
      await api.post(`/${kind}/${item.id}/${action}`);
      const done = isQuotes
        ? { approve: 'Quote approved', reject: 'Quote rejected' }
        : { approve: 'Deal approved', reject: 'Deal rejected' };
      showToast(t(done[action]), 'success');
      await reload();
    } catch (err) {
      showToast(apiDetail(err, t('Could not save the decision.')), 'error');
    } finally {
      setBusyId(null);
    }
  };

  const downloadPdf = async (quote) => {
    setBusyId(quote.id);
    try {
      const res = await api.get(`/quotes/${quote.id}/pdf`, { responseType: 'blob' });
      const url = URL.createObjectURL(res.data);
      const a = document.createElement('a');
      a.href = url;
      a.download = `${quote.quote_number || 'quote'}.pdf`;
      a.click();
      URL.revokeObjectURL(url);
    } catch (err) {
      showToast(apiDetail(err, t('Could not download PDF.')), 'error');
    } finally {
      setBusyId(null);
    }
  };

  if (error) {
    return (
      <div className="rounded-xl border border-border bg-surface p-8 text-center">
        <p className="text-sm text-error mb-3">{t(error)}</p>
        <button type="button" onClick={reload} className="btn btn-primary">{t('Retry')}</button>
      </div>
    );
  }
  if (!data) {
    return (
      <div className="flex justify-center py-16 text-muted">
        <Loader2 className="animate-spin" size={22} />
      </div>
    );
  }
  const items = data[kind];
  if (items.length === 0) {
    return (
      <div className="rounded-xl border border-border bg-surface p-10 text-center text-sm text-muted">
        {t(isQuotes ? 'No quotes waiting for approval.' : 'No deals waiting for approval.')}
      </div>
    );
  }

  return (
    <ul className="space-y-3">
      {items.map((item) => {
        const dealId = isQuotes ? item.deal_id : item.id;
        return (
          <li key={item.id} className="rounded-xl border border-border bg-surface p-4 flex flex-wrap items-center justify-between gap-3">
            <div>
              <div className="font-semibold text-primary">{isQuotes ? item.quote_number : item.title}</div>
              <div className="text-sm text-muted mt-1">
                {[item.client_name, item.project, money(isQuotes ? item.total : item.amount)].filter(Boolean).join(' · ')}
              </div>
            </div>
            <div className="flex flex-wrap items-center gap-2">
              {isQuotes && (
                <button type="button" onClick={() => downloadPdf(item)} disabled={busyId === item.id} className="btn btn-secondary">
                  <Download size={14} /> PDF
                </button>
              )}
              {dealId && pathname.startsWith('/md') && (
                <Link href={`/md/deals/${dealId}`} className="btn btn-secondary">{t('Open deal')}</Link>
              )}
              <button type="button" onClick={() => decide(item, 'approve')} disabled={busyId === item.id} className="btn btn-primary">
                {t('Approve')}
              </button>
              <button type="button" onClick={() => decide(item, 'reject')} disabled={busyId === item.id} className="btn btn-secondary">
                {t('Reject')}
              </button>
            </div>
          </li>
        );
      })}
    </ul>
  );
}

function SalesApprovalsInner() {
  const t = useT();
  const requested = useSearchParams().get('tab') === 'deals' ? 'deals' : 'quotes';
  const [kind, setKind] = useState(requested);
  const queue = usePendingSalesApprovals();

  useEffect(() => {
    setKind(requested);
  }, [requested]);

  return (
    <div className="min-h-full bg-page pb-10">
      <div className="bg-surface border-b border-border px-6 py-5">
        <div className="max-w-5xl mx-auto">
          <h1 className="text-xl font-bold text-primary">{t('Approvals')}</h1>
          <p className="text-sm text-muted mt-1">{t('Approve or reject the quotes and deals waiting for you.')}</p>
        </div>
      </div>
      <div className="max-w-5xl mx-auto px-6 py-6 space-y-4">
        <div className="flex gap-2">
          {[['quotes', 'Quotes'], ['deals', 'Deals']].map(([id, label]) => (
            <button
              key={id}
              type="button"
              onClick={() => setKind(id)}
              aria-pressed={kind === id}
              className={kind === id ? 'btn btn-primary' : 'btn btn-secondary'}
            >
              {t(label)}{queue.data ? ` (${queue.data[`${id}_total`]})` : ''}
            </button>
          ))}
        </div>
        <SalesApprovalList kind={kind} queue={queue} />
      </div>
    </div>
  );
}

export default function SalesApprovalsPage() {
  return (
    <Suspense
      fallback={
        <div className="flex justify-center py-20 text-muted">
          <Loader2 className="animate-spin" />
        </div>
      }
    >
      <SalesApprovalsInner />
    </Suspense>
  );
}
