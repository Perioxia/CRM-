from statistics import median

_SINGLE_INVOICE_HORIZON = 180.0  # days -> risk 1.0 for a lone old invoice


def band_for(risk: float) -> str:
    if risk < 0.4:
        return "low"
    if risk < 0.7:
        return "med"
    return "high"


def _as_day(value):
    # paid_date is a Date and created_at a DateTime; compare on calendar days
    return value.date() if hasattr(value, "date") else value


def _days_between(later, earlier) -> int:
    return (_as_day(later) - _as_day(earlier)).days


def churn_score(event_dates: list, now) -> dict:
    dates = sorted(_as_day(d) for d in event_dates)
    count = len(dates)
    if count == 0:
        return {"risk": None, "band": None, "days_since_last_invoice": None,
                "typical_interval_days": None, "invoice_count": 0,
                "reasons": ["No invoices — not a customer yet."]}

    last = dates[-1]
    recency = max(0, _days_between(now, last))

    if count >= 2:
        gaps = [_days_between(dates[i + 1], dates[i]) for i in range(count - 1)]
        typical = max(1, int(median(gaps)))
        cadence_gap = recency / typical
        risk = min(1.0, max(0.0, (cadence_gap - 1.0) / 2.0))
        reasons = [
            f"Last invoice {recency}d ago; usual gap ~{typical}d.",
            f"That is {cadence_gap:.1f}× the usual cadence.",
        ]
    else:
        typical = None
        risk = min(1.0, recency / _SINGLE_INVOICE_HORIZON)
        reasons = [f"Single invoice, {recency}d ago."]

    return {
        "risk": round(risk, 4),
        "band": band_for(risk),
        "days_since_last_invoice": recency,
        "typical_interval_days": typical,
        "invoice_count": count,
        "reasons": reasons,
    }
