'use client';

import { useEffect, useState } from 'react';
import { useParams } from 'next/navigation';

const formatWhen = (value) => new Date(value).toLocaleString();

export default function ManageBookingPage() {
  const { key } = useParams();
  const [booking, setBooking] = useState(null);
  const [missing, setMissing] = useState(false);
  const [startsAt, setStartsAt] = useState('');
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');

  useEffect(() => {
    let cancelled = false;
    fetch(`/api/public/book/manage/${key}`)
      .then(async (res) => {
        if (cancelled) return;
        if (res.ok) setBooking(await res.json());
        else setMissing(true);
      })
      .catch(() => !cancelled && setMissing(true));
    return () => { cancelled = true; };
  }, [key]);

  const send = async (action, body, done) => {
    setBusy(true);
    setError('');
    setMessage('');
    try {
      const res = await fetch(`/api/public/book/manage/${key}/${action}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
      });
      if (!res.ok) {
        setError(res.status === 400 ? 'Please pick a future time.' : 'Could not change the booking. Please try again.');
        return;
      }
      setBooking(await res.json());
      setMessage(done);
    } catch {
      setError('Could not change the booking. Please try again.');
    } finally {
      setBusy(false);
    }
  };

  const reschedule = (e) => {
    e.preventDefault();
    send('reschedule', { starts_at: new Date(startsAt).toISOString() }, 'Your meeting has been moved.');
  };

  const cancel = () => {
    if (window.confirm('Cancel this meeting?')) send('cancel', {}, 'Your meeting is cancelled.');
  };

  return (
    <div className="min-h-screen bg-page flex items-center justify-center px-4 py-12">
      <div className="w-full max-w-md bg-surface border border-border rounded-lg p-8 shadow-sm space-y-3">
        {missing && <p className="text-sm text-error text-center">This booking link is not valid.</p>}
        {!missing && !booking && <p className="text-sm text-muted text-center">Loading booking…</p>}
        {booking && (
          <>
            <h1 className="text-lg font-semibold text-primary">Your meeting with {booking.host_name}</h1>
            <p className="text-xs text-muted">{booking.company_name}</p>
            <p className="text-sm text-primary">
              {booking.status === 'cancelled' ? 'Cancelled' : formatWhen(booking.starts_at)}
            </p>
            {message && <p className="text-sm text-success">{message}</p>}
            {error && <p className="text-sm text-error">{error}</p>}
            {booking.can_change ? (
              <>
                <form onSubmit={reschedule} className="space-y-2">
                  <label className="block text-xs text-muted">
                    New date and time
                    <input
                      type="datetime-local"
                      required
                      value={startsAt}
                      onChange={(e) => setStartsAt(e.target.value)}
                      className="mt-1 w-full text-sm rounded-md border border-border bg-surface text-primary px-2 py-1.5"
                    />
                  </label>
                  <button type="submit" disabled={busy} className="btn btn-primary w-full justify-center">Reschedule</button>
                </form>
                <button type="button" disabled={busy} onClick={cancel} className="btn btn-secondary w-full justify-center">
                  Cancel meeting
                </button>
              </>
            ) : (
              <p className="text-sm text-muted">This meeting can no longer be changed.</p>
            )}
          </>
        )}
      </div>
    </div>
  );
}
