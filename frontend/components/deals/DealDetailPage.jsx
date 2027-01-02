'use client';

import { useState, useEffect } from 'react';
import { useRouter, useParams, usePathname } from 'next/navigation';
import { ArrowLeft, Loader2 } from 'lucide-react';
import api from '../../services/api';
import { useNotification } from '../../contexts/NotificationContext';
import { useAuth } from '../../contexts/AuthContext';
import MeetingCallPanel from '../activity/MeetingCallPanel';
import LeadEmailPanel from '../leads/LeadEmailPanel';
import ActivityFeed from '../activity/ActivityFeed';
import ShareLinkControls from '../portal/ShareLinkControls';
import ScoreBadge from '../ScoreBadge';
import PredictionBadge from '../PredictionBadge';
import QuotationWizard from '../quotes/QuotationWizard';
import Link from 'next/link';
import { useT } from '../../contexts/LocaleContext';

export default function DealDetailPage() {
  const t = useT();
  const router = useRouter();
  const pathname = usePathname();
  const { id } = useParams();
  const { showToast } = useNotification();
  const { user } = useAuth();
  const canApprove = ['admin', 'md'].includes(String(user?.role || '').toLowerCase());

  const [deal, setDeal] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [notFound, setNotFound] = useState(false);
  const [saving, setSaving] = useState(false);

  const [amount, setAmount] = useState('');
  const [probability, setProbability] = useState('');
  const [expectedClose, setExpectedClose] = useState('');
  const [quotes, setQuotes] = useState([]);
  const [quoteBusy, setQuoteBusy] = useState(false);
  const [quoteEditorOpen, setQuoteEditorOpen] = useState(false);
  const [activityTick, setActivityTick] = useState(0);
  const [nextTaskTitle, setNextTaskTitle] = useState('');
  const [nextTaskDue, setNextTaskDue] = useState('');
  const [nextTaskBusy, setNextTaskBusy] = useState(false);

  useEffect(() => {
    fetchDeal();
  }, [id]);

  const fetchDeal = async () => {
    setLoading(true);
    setError(null);
    setNotFound(false);
    try {
      const res = await api.get(`/deals/${id}`);
      const data = res.data;
      setDeal(data);
      setAmount(data.amount ?? '');
      setProbability(data.probability ?? '');
      setExpectedClose(data.expected_close ? String(data.expected_close).slice(0, 10) : '');
      const q = await api.get('/quotes', { params: { deal_id: id } });
      setQuotes(q.data.items || []);
      setActivityTick((n) => n + 1);
    } catch (err) {
      console.error('Failed to fetch deal', err);
      if (err.response?.status === 404) {
        setNotFound(true);
      } else {
        setError(t("Unable to load this deal. Please try again."));
      }
    } finally {
      setLoading(false);
    }
  };

  const handleSave = async () => {
    setSaving(true);
    try {
      const payload = {};
      if (amount !== '') payload.amount = Number(amount);
      if (probability !== '') payload.probability = Number(probability);
      payload.expected_close = expectedClose || null;
      await api.patch(`/deals/${id}`, payload);
      showToast(t("Deal updated"), 'success');
      await fetchDeal();
    } catch (err) {
      console.error('Failed to update deal', err);
      showToast(err.response?.data?.detail || t("Failed to update deal"), 'error');
    } finally {
      setSaving(false);
    }
  };

  const refreshQuotes = async () => {
    const q = await api.get('/quotes', { params: { deal_id: id } });
    setQuotes(q.data.items || []);
  };

  const openQuoteEditor = () => {
    setQuoteEditorOpen(true);
  };

  const downloadQuotePdf = async (quote) => {
    setQuoteBusy(true);
    try {
      const res = await api.get(`/quotes/${quote.id}/pdf`, { responseType: 'blob' });
      const url = URL.createObjectURL(res.data);
      const a = document.createElement('a');
      a.href = url;
      a.download = `${quote.quote_number || 'quote'}.pdf`;
      a.click();
      URL.revokeObjectURL(url);
    } catch (err) {
      showToast(err.response?.data?.detail || t("Could not download PDF"), 'error');
    } finally {
      setQuoteBusy(false);
    }
  };

  const convertQuoteToInvoice = async (quoteId, salesOrderId) => {
    setQuoteBusy(true);
    try {
      await api.post(`/sales-orders/${salesOrderId}/invoice`);
      showToast(t("Invoice created and sent to Purchase for approval"), 'success');
      await refreshQuotes();
    } catch (err) {
      showToast(err.response?.data?.detail || t("Could not create invoice"), 'error');
    } finally {
      setQuoteBusy(false);
    }
  };

  const quoteAction = async (quoteId, action) => {
    setQuoteBusy(true);
    try {
      const res = await api.post(`/quotes/${quoteId}/${action}`);
      if (action === 'accept' && res.data.sales_order_id) {
        showToast(t("Quote accepted — sales order created"), 'success');
        await refreshQuotes();
        return;
      }
      showToast(action === 'reject' ? t("Quote rejected") : t("Updated"), 'success');
      await refreshQuotes();
    } catch (err) {
      showToast(err.response?.data?.detail || t("Quote action failed"), 'error');
    } finally {
      setQuoteBusy(false);
    }
  };

  const scheduleNextTask = async () => {
    const title = nextTaskTitle.trim();
    if (!title) {
      showToast(t("Task title is required"), 'error');
      return;
    }
    if (!nextTaskDue) {
      showToast(t("Due date is required"), 'error');
      return;
    }
    setNextTaskBusy(true);
    try {
      await api.post('/tasks', {
        title,
        due_date: nextTaskDue,
        deal_id: Number(id),
        assigned_to_id: deal?.assigned_to_id || user?.id || null,
      });
      showToast(t("Next step scheduled"), 'success');
      setNextTaskTitle('');
      setNextTaskDue('');
      await fetchDeal();
    } catch (err) {
      showToast(err.response?.data?.detail || t("Could not schedule task"), 'error');
    } finally {
      setNextTaskBusy(false);
    }
  };

  const approveDeal = async () => {
    setQuoteBusy(true);
    try {
      await api.post(`/deals/${id}/approve`);
      showToast(t("Deal approved"), 'success');
      await fetchDeal();
    } catch (err) {
      showToast(err.response?.data?.detail || t("Could not approve deal"), 'error');
    } finally {
      setQuoteBusy(false);
    }
  };

  const approveQuote = async (quoteId) => {
    setQuoteBusy(true);
    try {
      await api.post(`/quotes/${quoteId}/approve`);
      showToast(t("Quote approved"), 'success');
      await refreshQuotes();
    } catch (err) {
      showToast(err.response?.data?.detail || t("Could not approve quote"), 'error');
    } finally {
      setQuoteBusy(false);
    }
  };

  const backHref = pathname.replace(/\/[^/]+$/, '');

  if (loading) {
    return (
      <div className="flex items-center justify-center h-[calc(100vh-56px)] bg-page">
        <Loader2 size={24} className="animate-spin text-muted" />
      </div>
    );
  }

  if (notFound) {
    return (
      <div className="flex items-center justify-center h-[calc(100vh-56px)] bg-page">
        <div className="flex flex-col items-center gap-3">
          <div className="text-[13px] text-muted font-bold uppercase tracking-widest">{t("Deal not found")}</div>
          <button onClick={() => router.push(backHref)} className="px-4 py-2 bg-accent hover:bg-accent-hover text-white rounded-md text-[11px] font-black uppercase tracking-tight">{t("Back to Deals")}</button>
        </div>
      </div>
    );
  }

  if (error) {
    return (
      <div className="flex items-center justify-center h-[calc(100vh-56px)] bg-page">
        <div className="flex flex-col items-center gap-3">
          <div className="text-[13px] text-error font-bold uppercase tracking-widest">{error}</div>
          <button onClick={fetchDeal} className="px-4 py-2 bg-accent hover:bg-accent-hover text-white rounded-md text-[11px] font-black uppercase tracking-tight">{t("Retry")}</button>
        </div>
      </div>
    );
  }

  return (
    <div className="bg-slate-50 dark:bg-slate-900 min-h-full font-sans text-slate-900 dark:text-slate-100 pb-12">
      <div className="bg-white dark:bg-slate-800 border-b border-slate-200 dark:border-slate-700 sticky top-0 z-20 px-6 py-4 shadow-sm">
        <div className="max-w-4xl mx-auto flex items-center gap-4">
          <button
            onClick={() => router.push(backHref)}
            className="p-2 -ml-2 text-slate-400 hover:text-slate-700 dark:hover:text-slate-200 rounded-full hover:bg-slate-100 dark:hover:bg-slate-700 transition-colors"
          >
            <ArrowLeft size={18} />
          </button>
          <div>
            <div className="flex items-center gap-3">
              <h1 className="text-xl font-bold text-slate-900 dark:text-white leading-tight">{deal.title}</h1>
              <span className="px-2 py-0.5 rounded text-[10px] font-bold bg-blue-50 text-blue-700 dark:bg-blue-900/30 dark:text-blue-300 uppercase tracking-wide border border-blue-100 dark:border-blue-800/50">
                {deal.stage_name || deal.stage?.name || `Stage ${deal.stage_id ?? ''}`}
              </span>
              <ScoreBadge entity="deals" id={id} />
              <PredictionBadge id={id} />
              {deal.approval_status === 'pending' && (
                <span className="px-2 py-0.5 rounded text-[10px] font-bold bg-amber-100 text-amber-800 uppercase tracking-wide border border-amber-200">{t("Pending approval")}</span>
              )}
              {deal.approval_status === 'rejected' && (
                <span className="px-2 py-0.5 rounded text-[10px] font-bold bg-red-100 text-red-800 uppercase tracking-wide border border-red-200">{t("Approval rejected")}</span>
              )}
            </div>
            <div className="flex items-center gap-3 mt-1 text-xs text-slate-500 dark:text-slate-400">
              <span>{t("Amount:")}{' '}{deal.amount}</span>
              <span>•</span>
              <span>{t("Effective probability:")}{' '}{deal.effective_probability != null ? `${deal.effective_probability}%` : '—'}</span>
            </div>
          </div>
        </div>
      </div>

      <div className="max-w-4xl mx-auto px-6 py-6 grid grid-cols-1 lg:grid-cols-2 gap-6">
        <div className="bg-white dark:bg-slate-800 rounded-xl border border-slate-200 dark:border-slate-700 shadow-sm p-5 space-y-4">
          <h2 className="text-xs font-bold text-slate-500 uppercase tracking-wide">{t("Deal Overview")}</h2>
          <div className="space-y-1 text-sm">
            <div className="flex justify-between">
              <span className="text-slate-500">{t("Created")}</span>
              <span className="text-slate-700 dark:text-slate-300">{deal.created_at ? new Date(deal.created_at).toLocaleDateString() : '—'}</span>
            </div>
            <div className="flex justify-between">
              <span className="text-slate-500">{t("Closed at")}</span>
              <span className="text-slate-700 dark:text-slate-300">{deal.closed_at ? new Date(deal.closed_at).toLocaleDateString() : '—'}</span>
            </div>
            <div className="flex justify-between">
              <span className="text-slate-500">{t("Weighted value")}</span>
              <span className="text-slate-700 dark:text-slate-300">{deal.weighted_value ?? '—'}</span>
            </div>
          </div>
        </div>

        <div className="bg-white dark:bg-slate-800 rounded-xl border border-slate-200 dark:border-slate-700 shadow-sm p-5 space-y-4">
          <h2 className="text-xs font-bold text-slate-500 uppercase tracking-wide">{t("Edit Deal")}</h2>

          <label className="block">
            <span className="block text-[10px] text-slate-400 uppercase mb-1">{t("Amount")}</span>
            <input
              type="number"
              value={amount}
              onChange={(e) => setAmount(e.target.value)}
              className="w-full px-3 py-2 text-sm rounded-lg border border-slate-200 dark:border-slate-600 bg-white dark:bg-slate-700 text-slate-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-blue-500"
            />
          </label>

          <label className="block">
            <span className="block text-[10px] text-slate-400 uppercase mb-1">{t("Probability (%)")}</span>
            <input
              type="number"
              min="0"
              max="100"
              value={probability}
              onChange={(e) => setProbability(e.target.value)}
              className="w-full px-3 py-2 text-sm rounded-lg border border-slate-200 dark:border-slate-600 bg-white dark:bg-slate-700 text-slate-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-blue-500"
            />
          </label>

          <label className="block">
            <span className="block text-[10px] text-slate-400 uppercase mb-1">{t("Expected close")}</span>
            <input
              type="date"
              value={expectedClose}
              onChange={(e) => setExpectedClose(e.target.value)}
              className="w-full px-3 py-2 text-sm rounded-lg border border-slate-200 dark:border-slate-600 bg-white dark:bg-slate-700 text-slate-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-blue-500"
            />
          </label>

          <button
            onClick={handleSave}
            disabled={saving}
            className="w-full px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white text-sm font-semibold rounded-lg shadow-sm transition-colors disabled:opacity-50 flex items-center justify-center gap-2"
          >
            {saving && <Loader2 size={14} className="animate-spin" />}{t("Save changes")}</button>
        </div>
      </div>

      {deal.approval_status === 'pending' && canApprove && (
        <div className="max-w-4xl mx-auto px-6 pb-4">
          <button
            type="button"
            onClick={approveDeal}
            disabled={quoteBusy}
            className="px-4 py-2 bg-emerald-600 hover:bg-emerald-700 text-white text-sm font-semibold rounded-lg disabled:opacity-50"
          >{t("Approve deal amount")}</button>
        </div>
      )}

      {deal.missing_next_activity && (
        <div className="max-w-4xl mx-auto px-6 pb-6">
          <div className="bg-amber-50 dark:bg-amber-950/30 border border-amber-200 dark:border-amber-800 rounded-xl p-5 space-y-3">
            <h2 className="text-xs font-bold text-amber-800 dark:text-amber-200 uppercase tracking-wide">{t("Schedule next step")}</h2>
            <p className="text-sm text-amber-900/80 dark:text-amber-100/80">{t("This open deal has no upcoming task or meeting. Add one before moving stages.")}</p>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <label className="block sm:col-span-2">
                <span className="block text-[10px] text-amber-800/70 dark:text-amber-200/70 uppercase mb-1">{t("Task title")}</span>
                <input
                  type="text"
                  value={nextTaskTitle}
                  onChange={(e) => setNextTaskTitle(e.target.value)}
                  className="w-full px-3 py-2 text-sm rounded-lg border border-amber-200 dark:border-amber-700 bg-white dark:bg-slate-800 text-slate-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-amber-500"
                />
              </label>
              <label className="block">
                <span className="block text-[10px] text-amber-800/70 dark:text-amber-200/70 uppercase mb-1">{t("Due date")}</span>
                <input
                  type="date"
                  value={nextTaskDue}
                  onChange={(e) => setNextTaskDue(e.target.value)}
                  className="w-full px-3 py-2 text-sm rounded-lg border border-amber-200 dark:border-amber-700 bg-white dark:bg-slate-800 text-slate-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-amber-500"
                />
              </label>
              <div className="flex items-end">
                <button
                  type="button"
                  onClick={scheduleNextTask}
                  disabled={nextTaskBusy}
                  className="w-full px-4 py-2 bg-amber-600 hover:bg-amber-700 text-white text-sm font-semibold rounded-lg disabled:opacity-50 flex items-center justify-center gap-2"
                >
                  {nextTaskBusy && <Loader2 size={14} className="animate-spin" />}{t("Add next task")}</button>
              </div>
            </div>
          </div>
        </div>
      )}

      <div className="max-w-4xl mx-auto px-6">
        <div className="bg-white dark:bg-slate-800 rounded-xl border border-slate-200 dark:border-slate-700 shadow-sm p-5 space-y-4">
          <div className="flex items-center justify-between">
            <h2 className="text-xs font-bold text-slate-500 uppercase tracking-wide">{t("Quotes")}</h2>
            <div className="flex items-center gap-2">
              <Link
                href={`/sales/quotes?deal_id=${id}`}
                className="px-3 py-1.5 border border-slate-300 text-[11px] font-bold uppercase rounded-lg text-slate-600"
              >{t("View all")}</Link>
              <button
                type="button"
                onClick={openQuoteEditor}
                disabled={quoteBusy || !deal.client_id}
                className="px-3 py-1.5 bg-blue-600 hover:bg-blue-700 text-white text-[11px] font-bold uppercase rounded-lg disabled:opacity-50"
              >{t("New quotation")}</button>
            </div>
          </div>

          {!deal.client_id && (
            <p className="text-sm text-amber-700">{t("Attach a client on this deal before creating a quotation.")}</p>
          )}

          {quoteEditorOpen && deal.client_id && (
            <div className="border border-slate-200 dark:border-slate-600 rounded-lg p-4 bg-slate-50 dark:bg-slate-900/40">
              <QuotationWizard
                initialClientId={deal.client_id}
                initialDealId={id}
                lockClient
                lockDeal
                onCancel={() => setQuoteEditorOpen(false)}
                onCreated={async (quote) => {
                  showToast(t("Quotation created"), 'success');
                  setQuoteEditorOpen(false);
                  await refreshQuotes();
                  try {
                    await downloadQuotePdf(quote);
                  } catch {
                    /* ignore */
                  }
                }}
              />
            </div>
          )}

          {quotes.length === 0 ? (
            <p className="text-sm text-slate-500">{t("No quotes yet. Create a plan-based quotation from this deal.")}</p>
          ) : (
            <ul className="space-y-3">
              {quotes.map((q) => (
                <li key={q.id} className="border border-slate-200 dark:border-slate-600 rounded-lg p-3 text-sm">
                  <div className="flex justify-between gap-2">
                    <span className="font-semibold">{q.quote_number}</span>
                    <span className="uppercase text-[10px] font-bold tracking-wide">{q.status}</span>
                  </div>
                  {(q.plan_name || q.title) && (
                    <div className="text-slate-600 mt-1">{q.plan_name || q.title}</div>
                  )}
                  {q.approval_status === 'pending' && (
                    <div className="text-[10px] font-bold uppercase text-amber-700 mt-1">{t("Discount pending approval")}</div>
                  )}
                  <div className="text-slate-500 mt-1">{t("Subtotal")}{' '}{q.subtotal ?? '—'}{' '}{t("· Tax")}{' '}{q.tax ?? 0}{' '}{t("· Total")}{' '}{q.total}
                  </div>
                  {q.sales_order_id && !q.invoice_id && (
                    <div className="text-slate-500 mt-1">{t("Sales order #")}{q.sales_order_id}</div>
                  )}
                  {q.invoice_id && <div className="text-slate-500">{t("Invoice #")}{q.invoice_id}</div>}
                  {q.payment_url && (
                    <div className="mt-1 break-all text-xs text-blue-600">{q.payment_url}</div>
                  )}
                  <div className="mt-2 flex flex-wrap gap-2">
                    <button
                      type="button"
                      disabled={quoteBusy}
                      onClick={() => downloadQuotePdf(q)}
                      className="px-2 py-1 border border-slate-300 text-[11px] font-bold uppercase rounded"
                    >
                      PDF
                    </button>
                    <ShareLinkControls
                      kind="quote"
                      id={q.id}
                      shareActive={q.share_active}
                      onChange={refreshQuotes}
                    />
                  </div>
                  {q.status === 'accepted' && q.sales_order_id && !q.invoice_id && (
                    <div className="flex gap-2 mt-2">
                      <button
                        type="button"
                        disabled={quoteBusy}
                        onClick={() => convertQuoteToInvoice(q.id, q.sales_order_id)}
                        className="px-2 py-1 bg-blue-600 text-white text-[11px] font-bold uppercase rounded"
                      >{t("Create invoice")}</button>
                    </div>
                  )}
                  {q.status === 'draft' && q.approval_status === 'pending' && canApprove && (
                    <div className="flex gap-2 mt-2">
                      <button
                        type="button"
                        disabled={quoteBusy}
                        onClick={() => approveQuote(q.id)}
                        className="px-2 py-1 bg-emerald-600 text-white text-[11px] font-bold uppercase rounded"
                      >{t("Approve quote")}</button>
                    </div>
                  )}
                  {q.status === 'draft' && q.approval_status !== 'pending' && (
                    <div className="flex gap-2 mt-2">
                      <button type="button" disabled={quoteBusy} onClick={() => quoteAction(q.id, 'accept')}
                        className="px-2 py-1 bg-emerald-600 text-white text-[11px] font-bold uppercase rounded">{t("Accept")}</button>
                      <button type="button" disabled={quoteBusy} onClick={() => quoteAction(q.id, 'reject')}
                        className="px-2 py-1 border border-slate-300 text-[11px] font-bold uppercase rounded">{t("Reject")}</button>
                    </div>
                  )}
                </li>
              ))}
            </ul>
          )}
        </div>
      </div>

      <div className="max-w-4xl mx-auto px-6 pb-6 space-y-6">
        <ActivityFeed entityType="deal" entityId={id} reloadKey={activityTick} />
        <LeadEmailPanel dealId={id} hideHistory onChanged={fetchDeal} />
        <MeetingCallPanel parentType="deal" parentId={id} hideHistory onChanged={fetchDeal} />
      </div>
    </div>
  );
}
