import logging

from fastapi import APIRouter, Request, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session
from starlette.concurrency import run_in_threadpool
from app.database import get_db
from app.models.billing import Subscription, WebhookEvent, Plan
from app.models.core.user import User
from app.models.core.company import Company
from app.services.billing.lapse import access_ends_at, notify_unpaid
from app.services.billing.provider import get_billing_provider
from app.services.finance.invoice_pay import mark_invoice_paid_by_id
from app.utils.dependencies import require_admin

router = APIRouter(prefix="/api/billing", tags=["Billing"])
logger = logging.getLogger("app")

_KIND_TO_STATUS = {"activated": "active", "cancelled": "cancelled", "past_due": "past_due"}


@router.post("/webhook")
async def razorpay_webhook(request: Request, db: Session = Depends(get_db)):
    raw = await request.body()
    return await run_in_threadpool(_apply_webhook, db, dict(request.headers), raw)


def _apply_webhook(db: Session, headers: dict, raw: bytes) -> dict:
    provider = get_billing_provider()
    try:
        event = provider.verify_and_parse(headers, raw)
    except ValueError:
        raise HTTPException(status_code=400, detail="Invalid signature")

    if db.query(WebhookEvent).filter(WebhookEvent.event_id == event.event_id).first():
        return {"status": "duplicate"}  # idempotent no-op

    db.add(WebhookEvent(event_id=event.event_id, provider="razorpay"))
    if event.kind == "invoice_paid" and event.crm_invoice_id:
        mark_invoice_paid_by_id(db, event.crm_invoice_id)
    new_status = _KIND_TO_STATUS.get(event.kind)
    unpaid = None
    if new_status and event.provider_subscription_id:
        sub = db.query(Subscription).filter(
            Subscription.provider_subscription_id == event.provider_subscription_id
        ).first()
        if sub:
            if new_status != "active" and sub.status != new_status:
                unpaid = sub
            sub.status = new_status
            if new_status == "active":
                sub.current_period_end = event.period_end or sub.current_period_end
                company = db.query(Company).filter(Company.id == sub.company_id).first()
                if company:
                    company.status = "active"
                    company.trial_ends_at = None
    try:
        db.commit()
    except IntegrityError:
        # Lost the race: another delivery of the same event_id committed first
        # between our pre-check and our insert. Treat it as the same idempotent
        # no-op the pre-check duplicate path returns.
        db.rollback()
        return {"status": "duplicate"}
    if unpaid is not None:
        notify_unpaid(db, unpaid)
    return {"status": "ok"}


def _load_sub(db, company_id):
    sub = db.query(Subscription).filter(Subscription.company_id == company_id).first()
    if not sub:
        raise HTTPException(status_code=404, detail="No subscription for this company")
    return sub


@router.get("/plans")
def list_plans(current_user: User = Depends(require_admin), db: Session = Depends(get_db)):
    plans = db.query(Plan).filter(Plan.is_active == True).order_by(Plan.price_monthly).all()
    return {"plans": [
        {
            "id": plan.id, "name": plan.name, "price_monthly": float(plan.price_monthly), "currency": plan.currency,
            "max_users": plan.max_users, "max_teams": plan.max_teams, "max_storage_gb": plan.max_storage_gb,
            "can_checkout": bool(plan.razorpay_plan_id),
        }
        for plan in plans
    ]}


@router.get("/subscription")
def get_subscription(current_user: User = Depends(require_admin), db: Session = Depends(get_db)):
    from app.services.billing.limits import current_seat_usage

    sub = _load_sub(db, current_user.company_id)
    plan = db.query(Plan).filter(Plan.id == sub.plan_id).one()
    used = current_seat_usage(db, current_user.company_id)
    return {
        "status": sub.status,
        "plan": {"id": plan.id, "name": plan.name, "price_monthly": float(plan.price_monthly)},
        "limits": {
            "max_users": plan.max_users,
            "max_teams": plan.max_teams,
            "max_storage_gb": plan.max_storage_gb,
            "max_api_requests_per_day": plan.max_api_requests_per_day,
        },
        "usage": {"users": used},
        "trial_ends_at": sub.trial_ends_at.isoformat() if sub.trial_ends_at else None,
        "current_period_end": sub.current_period_end.isoformat() if sub.current_period_end else None,
        "access_ends_at": ends.isoformat() if (ends := access_ends_at(sub)) else None,
    }


class CheckoutRequest(BaseModel):
    plan_id: int


@router.post("/checkout")
def checkout(body: CheckoutRequest, current_user: User = Depends(require_admin), db: Session = Depends(get_db)):
    company = db.query(Company).filter(Company.id == current_user.company_id).one()
    if company.is_sandbox:
        raise HTTPException(status_code=400, detail="sandbox companies cannot checkout")
    plan = db.query(Plan).filter(Plan.id == body.plan_id, Plan.is_active == True).first()
    if not plan:
        raise HTTPException(status_code=404, detail="Plan not found")
    try:
        handle = get_billing_provider().create_checkout(company, plan)
    except Exception:
        logger.exception("Checkout failed company_id=%s plan_id=%s", company.id, plan.id)
        raise HTTPException(status_code=502, detail="The payment provider refused the request. Try again later.")
    sub = db.query(Subscription).filter(Subscription.company_id == current_user.company_id).first()
    if sub is None:
        sub = Subscription(company_id=current_user.company_id, plan_id=plan.id)
        db.add(sub)
    sub.plan_id = plan.id
    sub.provider_subscription_id = handle.get("subscription_id")
    db.commit()
    return handle


@router.post("/cancel")
def cancel(current_user: User = Depends(require_admin), db: Session = Depends(get_db)):
    sub = _load_sub(db, current_user.company_id)
    get_billing_provider().cancel(sub)
    sub.status = "cancelled"
    db.commit()
    return {"status": "cancelled"}
