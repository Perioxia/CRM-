"""Periodic work, one company at a time: scripts/run_scheduled_jobs.py and the "run now" endpoints.

Each company runs under its own tenant binding, so Postgres RLS applies to a role that cannot
bypass it. The service calls also filter by company, because a bypass role sees every row.
"""
import logging
from contextlib import contextmanager
from datetime import datetime, timezone
from typing import Callable, Iterable

from fastapi import HTTPException
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.services.billing.lapse import payment_lapsed
from app.models.core.company import Company
from app.models.core.enums import CompanyStatus
from app.services.predictions.convert import train_convert
from app.services.sales.outbound_webhooks import retry_due_deliveries
from app.services.sales.reminders import run_due_reminders
from app.services.sales.report_schedule import run_scheduled_reports
from app.services.scoring.recompute import active_rules, recompute_all
from app.tenancy import bind_tenant, reset_tenant

logger = logging.getLogger("app")


def _reminders(db: Session, company_id: int) -> dict:
    return run_due_reminders(db, company_id=company_id)


def _reports(db: Session, company_id: int) -> dict:
    return run_scheduled_reports(db, company_id=company_id)


def _webhooks(db: Session, company_id: int) -> dict:
    return {"retried": retry_due_deliveries(db, company_id=company_id)}


def _scoring(db: Session, company_id: int) -> dict:
    # Without active rules a recompute would only overwrite every score with zero.
    return {
        f"{kind}s": recompute_all(db, company_id, kind) if active_rules(db, company_id, kind) else 0
        for kind in ("lead", "deal")
    }


def _predictions(db: Session, company_id: int) -> dict:
    return {"samples": train_convert(db, company_id).sample_count}


JOBS: dict[str, Callable[[Session, int], dict]] = {
    "reminders": _reminders,
    "reports": _reports,
    "webhooks": _webhooks,
    "scoring": _scoring,
    "predictions": _predictions,
}
# First key of pg_try_advisory_xact_lock(job, company_id).
_LOCKS = {name: 7310 + i for i, name in enumerate(JOBS)}


@contextmanager
def job_lock(bind, job: str, company_id: int):
    """Yields False while another run holds this job for this company. PostgreSQL only.

    The lock lives in its own open transaction: the job commits many times, and a
    transaction-scoped lock also holds behind a transaction-mode pooler.
    """
    if bind.dialect.name != "postgresql":
        yield True
        return
    with bind.connect() as conn, conn.begin():
        conn.execute(text("SET LOCAL idle_in_transaction_session_timeout = 0"))
        yield bool(conn.execute(
            text("SELECT pg_try_advisory_xact_lock(:job, :company_id)"),
            {"job": _LOCKS[job], "company_id": company_id},
        ).scalar())


def run_job(db: Session, job: str, company_id: int) -> dict | None:
    """None when the same job is already running for this company."""
    with job_lock(db.get_bind(), job, company_id) as acquired:
        return JOBS[job](db, company_id) if acquired else None


def active_company_ids(db: Session) -> list[int]:
    """Companies whose users can sign in. Sandboxes hold copies of real customer data, so they are left out."""
    rows = (
        db.query(Company.id, Company.status, Company.trial_ends_at)
        .filter(
            Company.status.in_([CompanyStatus.ACTIVE, CompanyStatus.TRIAL]),
            Company.is_sandbox.isnot(True),
        )
        .order_by(Company.id)
        .all()
    )
    now = datetime.now(timezone.utc)
    ids = []
    for company_id, status, trial_ends_at in rows:
        if status == CompanyStatus.TRIAL and trial_ends_at is not None:
            if trial_ends_at.replace(tzinfo=trial_ends_at.tzinfo or timezone.utc) < now:
                continue
        if payment_lapsed(db, company_id):
            continue
        ids.append(company_id)
    return ids


def run_now(db: Session, job: str, company_id: int | None) -> dict:
    """A "run now" request: the caller's company, or every company for a platform admin."""
    if company_id is not None:
        result = run_job(db, job, company_id)
        if result is None:
            raise HTTPException(status_code=409, detail="This job is already running. Try again in a few minutes.")
        return result
    totals: dict = {}
    for each in active_company_ids(db):
        for key, value in (run_job(db, job, each) or {}).items():
            totals[key] = totals.get(key, 0) + value
    return totals


def run_for_all(session_factory: Callable[[], Session], jobs: Iterable[str]) -> int:
    """Run the jobs for every company. One failure never stops the rest. Returns the number of failures."""
    jobs = list(jobs)
    with session_factory() as db:
        company_ids = active_company_ids(db)
    failures = 0
    for company_id in company_ids:
        for job in jobs:
            bind_tenant(company_id=company_id)
            try:
                with session_factory() as db:
                    result = run_job(db, job, company_id)
            except Exception:
                logger.exception("job=%s company_id=%s failed", job, company_id)
                failures += 1
            else:
                if result is None:
                    logger.warning("job=%s company_id=%s skipped: already running", job, company_id)
                    continue
                logger.info("job=%s company_id=%s %s", job, company_id, result)
                failures += result.get("errors", 0)
            finally:
                reset_tenant()
    logger.info("jobs=%s companies=%d failures=%d", ",".join(jobs), len(company_ids), failures)
    return failures
