'use client';

import { useT } from '../../contexts/LocaleContext';

const WEEKDAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

export const dayKey = (date) => `${date.getFullYear()}-${date.getMonth()}-${date.getDate()}`;

/** The first instant of the month and of the next one, in the viewer's own time zone. */
export function monthWindow(month) {
  return [
    new Date(month.getFullYear(), month.getMonth(), 1),
    new Date(month.getFullYear(), month.getMonth() + 1, 1),
  ];
}

export default function MonthCalendar({ month, meetings, selected, onSelect, onMonth }) {
  const t = useT();
  const [first, next] = monthWindow(month);
  const days = Math.round((next - first) / 86400000);
  const blanks = (first.getDay() + 6) % 7;
  const byDay = new Map();
  for (const meeting of meetings) {
    const key = dayKey(new Date(meeting.starts_at));
    byDay.set(key, [...(byDay.get(key) || []), meeting]);
  }
  const shift = (by) => onMonth(new Date(month.getFullYear(), month.getMonth() + by, 1));

  return (
    <div className="bg-surface rounded border border-border p-3">
      <div className="flex items-center justify-between mb-2">
        <button type="button" className="btn btn-secondary" aria-label={t('Previous month')} onClick={() => shift(-1)}>‹</button>
        <p className="text-sm font-bold text-primary">
          {month.toLocaleDateString(undefined, { month: 'long', year: 'numeric' })}
        </p>
        <button type="button" className="btn btn-secondary" aria-label={t('Next month')} onClick={() => shift(1)}>›</button>
      </div>
      <div className="grid grid-cols-7 gap-1 text-center">
        {WEEKDAYS.map((name) => (
          <div key={name} className="text-[10px] font-black text-muted uppercase">{t(name)}</div>
        ))}
        {Array.from({ length: blanks }, (_, i) => <div key={`blank-${i}`} />)}
        {Array.from({ length: days }, (_, i) => {
          const date = new Date(month.getFullYear(), month.getMonth(), i + 1);
          const key = dayKey(date);
          const onDay = byDay.get(key) || [];
          return (
            <button
              key={key}
              type="button"
              aria-pressed={selected === key}
              aria-label={`${date.toLocaleDateString()}: ${onDay.length}`}
              onClick={() => onSelect(selected === key ? null : key)}
              className={`min-h-16 rounded border p-1 text-left align-top ${
                selected === key ? 'border-accent bg-accent/10' : 'border-border hover:bg-surface-elevated'
              }`}
            >
              <span className={`text-[11px] font-bold ${dayKey(new Date()) === key ? 'text-accent' : 'text-primary'}`}>{i + 1}</span>
              {onDay.slice(0, 2).map((meeting) => (
                <span
                  key={meeting.id}
                  className={`block truncate text-[10px] ${meeting.status === 'cancelled' ? 'line-through text-muted' : 'text-secondary'}`}
                >
                  {meeting.subject}
                </span>
              ))}
              {onDay.length > 2 && <span className="block text-[10px] text-muted">+{onDay.length - 2}</span>}
            </button>
          );
        })}
      </div>
    </div>
  );
}
