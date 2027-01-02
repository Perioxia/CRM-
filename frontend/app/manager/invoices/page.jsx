'use client';

import { useState, useEffect } from 'react';
import Link from 'next/link';
import api from '../../../services/api';
import { useT } from '../../../contexts/LocaleContext';
import { formatMoney } from '../../../lib/money.cjs';

const formatDate = (value) => (value ? new Date(value).toLocaleDateString('en-IN') : '—');

const STATUS_STYLES = {
    paid: 'text-success',
    overdue: 'text-error',
    pending: 'text-warning',
};

export default function InvoicesPage() {
    const t = useT();
    const [invoices, setInvoices] = useState([]);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState('');
    const [query, setQuery] = useState('');

    useEffect(() => {
        api.get('/manager/invoices', { params: { limit: 500 } })
            .then((res) => setInvoices(res.data.items))
            .catch(() => setError(t("Could not load invoices.")))
            .finally(() => setLoading(false));
    }, []);

    const needle = query.trim().toLowerCase();
    const shown = invoices.filter((invoice) =>
        `${invoice.invoice_number} ${invoice.client} ${invoice.sales_rep_name}`.toLowerCase().includes(needle));

    return (
        <div className="mx-auto max-w-[1440px] px-6 pb-12 space-y-4 bg-page min-h-screen">
            <div className="flex flex-wrap items-center justify-between gap-3 py-4 border-b border-border">
                <div>
                    <h1 className="page-title">{t('Invoices')}</h1>
                    <p className="page-subtitle">{t('Team billing')}</p>
                </div>
                <input
                    type="search"
                    value={query}
                    onChange={(e) => setQuery(e.target.value)}
                    placeholder={t('Search invoices...')}
                    aria-label={t('Search invoices...')}
                    className="px-3 py-2 w-64 bg-surface border border-border rounded-md text-[13px] text-primary"
                />
            </div>

            {error && <p className="text-[13px] text-error">{t(error)}</p>}

            <div className="bg-surface border border-border rounded-md overflow-x-auto">
                <table className="w-full text-left text-[13px] whitespace-nowrap">
                    <thead>
                        <tr className="border-b border-border text-muted">
                            {['Invoice', 'Client', 'Date', 'Due date', 'Amount', 'Status', 'Owner'].map((label) => (
                                <th key={label} className="px-4 py-3 font-medium">{t(label)}</th>
                            ))}
                        </tr>
                    </thead>
                    <tbody className="divide-y divide-border">
                        {shown.map((invoice) => (
                            <tr key={invoice.id} className="text-primary">
                                <td className="px-4 py-3 font-mono">
                                    <Link href={`/manager/invoices/${invoice.id}`} className="text-accent hover:underline">
                                        {invoice.invoice_number}
                                    </Link>
                                </td>
                                <td className="px-4 py-3">{invoice.client}</td>
                                <td className="px-4 py-3 text-muted">{formatDate(invoice.issued_date)}</td>
                                <td className="px-4 py-3 text-muted">{formatDate(invoice.due_date)}</td>
                                <td className="px-4 py-3 font-mono tabular-nums">{formatMoney(invoice.total, 'INR', 2)}</td>
                                <td className={`px-4 py-3 ${STATUS_STYLES[invoice.status.toLowerCase()] || 'text-muted'}`}>
                                    {t(invoice.status)}
                                </td>
                                <td className="px-4 py-3 text-muted">{invoice.sales_rep_name}</td>
                            </tr>
                        ))}
                        {shown.length === 0 && !error && (
                            <tr>
                                <td colSpan={7} className="px-4 py-10 text-center text-muted">
                                    {loading ? t('Loading...') : t('No invoices found')}
                                </td>
                            </tr>
                        )}
                    </tbody>
                </table>
            </div>
        </div>
    );
}
