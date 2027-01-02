'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { MessageCircle, Paperclip } from 'lucide-react';
import { formatDistanceToNow, parseISO } from 'date-fns';
import api from '../../services/api';
import { useT } from '../../contexts/LocaleContext';

const STATUS_LABELS = {
  sent: 'Sent',
  delivered: 'Delivered',
  read: 'Read',
  failed: 'Failed',
  received: 'Received',
};
const ACCEPT = '.jpg,.jpeg,.png,.mp4,.mp3,.ogg,.m4a,.pdf,.doc,.docx,.xls,.xlsx,.ppt,.pptx,.txt,.csv';
const INPUT = 'w-full px-2 py-1.5 border border-border rounded text-sm bg-surface text-primary';

function timeAgo(value) {
  if (!value) return '';
  try {
    return formatDistanceToNow(parseISO(value), { addSuffix: true });
  } catch {
    return value;
  }
}

function errorText(err, fallback) {
  const detail = err?.response?.data?.detail;
  return typeof detail === 'string' && detail.trim() ? detail : fallback;
}

function Media({ row, t }) {
  if (!row.media_url) return null;
  if (row.media_type === 'image') {
    return (
      <a href={row.media_url} target="_blank" rel="noreferrer">
        <img src={row.media_url} alt={row.media_name || t('Photo')} className="max-h-48 rounded border border-border" />
      </a>
    );
  }
  return (
    <a href={row.media_url} target="_blank" rel="noreferrer" className="inline-flex items-center gap-1 text-accent underline">
      <Paperclip size={12} />
      {row.media_name || t('Attachment')}
    </a>
  );
}

export default function LeadWhatsAppPanel({ leadId, clientId, leadPhone, hideHistory, onChanged }) {
  const t = useT();
  const target = leadId ? { lead_id: Number(leadId) } : { client_id: Number(clientId) };
  const targetKey = leadId ? `lead:${leadId}` : `client:${clientId}`;
  const [templates, setTemplates] = useState([]);
  const [items, setItems] = useState([]);
  const [templateId, setTemplateId] = useState('');
  const [sending, setSending] = useState(false);
  const [sessionOpen, setSessionOpen] = useState(false);
  const [sessionBody, setSessionBody] = useState('');
  const [file, setFile] = useState(null);
  const [error, setError] = useState(null);
  const fileInput = useRef(null);
  const onChangedRef = useRef(onChanged);
  onChangedRef.current = onChanged;

  const load = useCallback(async () => {
    const [templateRes, messageRes] = await Promise.all([
      api.get('/whatsapp/templates'),
      api.get('/whatsapp/messages', { params: target }),
    ]);
    setTemplates(templateRes.data.items || []);
    setSessionOpen(Boolean(messageRes.data.session_open));
    const messages = messageRes.data.items || [];
    setItems(hideHistory ? [] : messages);
    if (!hideHistory && messages.some((row) => row.direction === 'inbound' && !row.read_at)) {
      const res = await api.post('/whatsapp/threads/read', target);
      if (res.data.read > 0) onChangedRef.current?.();
    }
  }, [targetKey, hideHistory]);

  useEffect(() => {
    load().catch((err) => setError(errorText(err, t('Could not load conversations.'))));
  }, [load]);

  const run = async (request) => {
    setSending(true);
    setError(null);
    try {
      await request();
      await load();
      onChangedRef.current?.();
    } catch (err) {
      setError(errorText(err, t('Could not send WhatsApp')));
    } finally {
      setSending(false);
    }
  };

  const sendTemplate = (e) => {
    e.preventDefault();
    run(() => api.post('/whatsapp/send', { ...target, template_id: Number(templateId) }));
  };

  const sendReply = (e) => {
    e.preventDefault();
    run(async () => {
      if (file) {
        const form = new FormData();
        Object.entries(target).forEach(([key, value]) => form.append(key, value));
        form.append('caption', sessionBody);
        form.append('file', file);
        const res = await api.post('/whatsapp/media', form);
        if (res.data.status === 'failed') throw new Error('failed');
        setFile(null);
        if (fileInput.current) fileInput.current.value = '';
      } else {
        await api.post('/whatsapp/session-send', { ...target, body: sessionBody });
      }
      setSessionBody('');
    });
  };

  return (
    <div className="bg-surface rounded border border-border shadow-sm p-5">
      <h2 className="text-xs font-bold text-muted uppercase tracking-wide mb-4">WhatsApp</h2>
      {!hideHistory && (
        <div className="space-y-3 mb-4 max-h-96 overflow-y-auto flex flex-col-reverse">
          {items.map((row) => (
            <div key={row.id} className={`text-xs max-w-[85%] ${row.direction === 'inbound' ? 'self-start' : 'self-end text-right'}`}>
              <div className={`inline-block text-left rounded px-3 py-2 ${row.direction === 'inbound' ? 'bg-surface-elevated' : 'bg-accent-subtle'}`}>
                <Media row={row} t={t} />
                {row.body && <p className="text-[13px] text-primary whitespace-pre-wrap break-words">{row.body}</p>}
              </div>
              <p className="mt-1 text-muted">
                {t(STATUS_LABELS[row.status] || row.status)} · {timeAgo(row.created_at)}
                {row.error ? ` — ${row.error}` : ''}
              </p>
            </div>
          ))}
          {items.length === 0 && (
            <p className="text-xs text-muted text-center py-2">{t('No WhatsApp messages yet.')}</p>
          )}
        </div>
      )}
      {sessionOpen && (
        <form onSubmit={sendReply} className="space-y-2 mb-4">
          <label className="block">
            <span className="sr-only">{t('Reply')}</span>
            <textarea
              required={!file}
              value={sessionBody}
              onChange={(e) => setSessionBody(e.target.value)}
              rows={2}
              maxLength={1000}
              placeholder={t('Reply in the 24-hour session window')}
              className={INPUT}
            />
          </label>
          <label className="block text-xs text-muted">
            <span className="sr-only">{t('Attach a file')}</span>
            <input ref={fileInput} type="file" accept={ACCEPT} onChange={(e) => setFile(e.target.files?.[0] || null)} />
          </label>
          <button
            type="submit"
            disabled={sending || !leadPhone || (!file && !sessionBody.trim())}
            className="btn btn-primary disabled:opacity-50"
          >
            {sending ? t('Sending…') : t('Send')}
          </button>
        </form>
      )}
      <form onSubmit={sendTemplate} className="space-y-2">
        <p className="text-xs text-muted">
          {t('To')}: {leadPhone || t('no phone number')}
        </p>
        <label className="block">
          <span className="sr-only">{t('Template')}</span>
          <select required value={templateId} onChange={(e) => setTemplateId(e.target.value)} className={INPUT}>
            <option value="">{t('Select a template…')}</option>
            {templates.map((template) => (
              <option key={template.id} value={template.id}>{template.name}</option>
            ))}
          </select>
        </label>
        {error && <p className="text-xs text-error">{error}</p>}
        <button type="submit" disabled={sending || !leadPhone || !templateId} className="btn btn-primary disabled:opacity-50">
          <MessageCircle size={12} />
          {t('Send template')}
        </button>
      </form>
    </div>
  );
}
