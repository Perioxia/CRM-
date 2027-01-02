"""Public meeting booking page: unauthenticated, resolved from the slug only."""
from typing import Optional

from fastapi import APIRouter, BackgroundTasks, Depends, Request, status
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.database import get_db
from app.services.sales.booking import (
    DEFAULT_DURATION_MINUTES,
    book_meeting,
    can_change,
    cancel_meeting,
    email_manage_link,
    manage_key,
    managed_meeting,
    public_booking,
    reschedule_meeting,
)
from app.services.sales.calendar_sync import sync_meeting_outbound
from app.utils.datetime_json import isoformat_utc
from app.utils.rate_limit import public_form_limiter

router = APIRouter()


class PublicBookingIn(BaseModel):
    name: Optional[str] = None
    email: Optional[str] = None
    starts_at: Optional[str] = None
    ends_at: Optional[str] = None
    website: Optional[str] = None


@router.get("/{slug}")
def get_public_booking_page(slug: str, db: Session = Depends(get_db)):
    row, host, company = public_booking(db, slug)
    return {
        "company_name": company.name,
        "host_name": host.full_name,
        "headline": f"Book a meeting with {host.full_name}",
        "duration_minutes": DEFAULT_DURATION_MINUTES,
    }


@router.post("/{slug}/submit", status_code=status.HTTP_201_CREATED)
def submit_public_booking(
    slug: str,
    payload: PublicBookingIn,
    request: Request,
    background: BackgroundTasks,
    db: Session = Depends(get_db),
):
    row, host, company = public_booking(db, slug)
    public_form_limiter.check(request, f"booking:{slug}", max_attempts=10, window_seconds=600)
    if (payload.website or "").strip():
        return {"ok": True}
    meeting = book_meeting(
        db,
        row,
        host,
        name=payload.name,
        email=payload.email,
        starts_at=payload.starts_at,
        ends_at=payload.ends_at,
    )
    # 6.2 push, after the commit: a provider timeout must not lose the booking.
    sync_meeting_outbound(db, host, meeting)
    db.refresh(meeting)
    background.add_task(
        email_manage_link, meeting.id, payload.email.strip(), host.full_name, company.name
    )
    return {
        "ok": True,
        "manage_path": f"/book/manage/{manage_key(meeting.id)}",
        "meeting_id": meeting.id,
        "starts_at": isoformat_utc(meeting.starts_at),
        "ends_at": isoformat_utc(meeting.ends_at),
    }


class RescheduleIn(BaseModel):
    starts_at: Optional[str] = None


def _guest_view(meeting, host, company) -> dict:
    status_value = getattr(meeting.status, "value", meeting.status)
    return {
        "company_name": company.name,
        "host_name": host.full_name,
        "starts_at": isoformat_utc(meeting.starts_at),
        "ends_at": isoformat_utc(meeting.ends_at),
        "status": status_value,
        "can_change": can_change(meeting),
    }


@router.get("/manage/{key}")
def get_guest_booking(key: str, db: Session = Depends(get_db)):
    return _guest_view(*managed_meeting(db, key))


@router.post("/manage/{key}/reschedule")
def reschedule_guest_booking(key: str, payload: RescheduleIn, request: Request, db: Session = Depends(get_db)):
    meeting, host, company = managed_meeting(db, key)
    public_form_limiter.check(request, f"booking-manage:{meeting.id}", max_attempts=10, window_seconds=600)
    meeting = reschedule_meeting(db, meeting, payload.starts_at)
    sync_meeting_outbound(db, host, meeting)
    db.refresh(meeting)
    return _guest_view(meeting, host, company)


@router.post("/manage/{key}/cancel")
def cancel_guest_booking(key: str, request: Request, db: Session = Depends(get_db)):
    meeting, host, company = managed_meeting(db, key)
    public_form_limiter.check(request, f"booking-manage:{meeting.id}", max_attempts=10, window_seconds=600)
    meeting = cancel_meeting(db, meeting)
    sync_meeting_outbound(db, host, meeting)
    db.refresh(meeting)
    return _guest_view(meeting, host, company)
