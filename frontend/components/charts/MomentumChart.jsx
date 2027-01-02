'use client';
import { LineChart, Line, XAxis, YAxis, CartesianGrid, Tooltip, ResponsiveContainer } from 'recharts';
import { useT } from '../../contexts/LocaleContext';

const compact = (v) => new Intl.NumberFormat('en-IN', { notation: 'compact' }).format(v);

export default function MomentumChart({ data }) {
  const t = useT();
    if (!data || !Array.isArray(data) || data.length === 0) {
        return (
            <div
                style={{ width: '100%', height: '220px' }}
                className="flex items-center justify-center text-[10px] text-muted uppercase font-bold bg-surface-elevated/5 rounded"
            >{t("No Data Available")}</div>
        );
    }

    return (
        <ResponsiveContainer width="100%" height={220} initialDimension={{ width: 480, height: 220 }}>
            <LineChart data={data} margin={{ top: 5, right: 12, left: 0, bottom: 0 }}>
                <CartesianGrid strokeDasharray="2 2" vertical={false} stroke="var(--color-border)" opacity={0.3} />
                <XAxis dataKey="date" stroke="var(--color-text-muted)" fontSize={10} tickLine={false} axisLine={false} dy={10} />
                <YAxis stroke="var(--color-text-muted)" fontSize={10} tickLine={false} axisLine={false} width={48} tickFormatter={compact} />
                <Tooltip
                    contentStyle={{ backgroundColor: 'var(--color-surface-elevated)', border: '1px solid var(--color-border)', borderRadius: '4px', fontSize: '11px' }}
                    cursor={{ stroke: 'var(--color-accent)', strokeWidth: 1 }}
                />
                <Line type="monotone" dataKey="revenue" stroke="var(--color-accent)" strokeWidth={2.5} dot={false} activeDot={{ r: 4 }} />
                <Line
                    type="monotone"
                    dataKey={data.some((d) => d?.sales !== undefined) ? 'sales' : 'count'}
                    stroke="var(--color-success)"
                    strokeWidth={2.5}
                    dot={false}
                />
            </LineChart>
        </ResponsiveContainer>
    );
}
