"""A paid plan that stops being paid for suspends the company, after a grace period.

Only a company that has actually paid (it has a period end) can lapse, so trials, free accounts and
companies activated by the platform admin are never affected. The company's status is left alone:
a successful charge restores access without anyone changing it back.
"""
from __future__ import annotations

from datetime import datetime, timedelta, timezone

from sqlalchemy.orm import Session

from app.models.billing import Subscription
from app.models.core.company import Company
from app.models.core.enums import UserRole
from app.models.core.user import User
from app.tenancy import bind_tenant, current_bypass, current_company_id
from app.utils.email_service import send_email
from app.utils.notify import send_notification

GRACE_DAYS = 7
UNPAID_STATUSES = ("past_due", "cancelled")
BILLING_PATHS = ("/api/billing/", "/api/auth/")
ADMIN_DETAIL = "Subscription payment overdue. Renew your plan to continue."
MEMBER_DETAIL = "Your company's subscription payment is overdue. Ask your admin to renew the plan."


def _aware(value: datetime) -> datetime:
    return value if value.tzinfo else value.replace(tzinfo=timezone.utc)


def access_ends_at(sub: Subscription | None) -> datetime | None:
    """When an unpaid subscription stops giving access, or None while it is not at risk."""
    if sub is None or sub.status not in UNPAID_STATUSES or sub.current_period_end is None:
        return None
    return _aware(sub.current_period_end) + timedelta(days=GRACE_DAYS)


def payment_lapsed(db: Session, company_id: int) -> bool:
    # Sign-in, chat and scheduled jobs ask before the request is bound to a company, and row-level
    # security would then hide the subscription. Bind to the company asked about, then restore.
    previous = current_company_id(), current_bypass()
    bind_tenant(company_id=company_id, db=db)
    try:
        ends = access_ends_at(db.query(Subscription).filter(Subscription.company_id == company_id).first())
    finally:
        bind_tenant(company_id=previous[0], bypass=previous[1], db=db)
    return ends is not None and ends < datetime.now(timezone.utc)


def lapse_detail(db: Session, user: User, path: str | None = None) -> str | None:
    """Why `user` is shut out for non-payment, or None. An admin keeps the routes needed to pay."""
    if user.company_id is None or not payment_lapsed(db, user.company_id):
        return None
    if user.role != UserRole.ADMIN:
        return MEMBER_DETAIL
    if path is not None and path.startswith(BILLING_PATHS):
        return None
    return ADMIN_DETAIL


def notify_unpaid(db: Session, sub: Subscription) -> None:
    """Tell the company's admins once, when a payment fails or the plan is cancelled."""
    ends = access_ends_at(sub)
    company = db.query(Company).filter(Company.id == sub.company_id).first()
    if ends is None or company is None:
        return
    title = "Your subscription needs attention"
    message = (
        f"The plan for {company.name} is not being paid. "
        f"Access stops on {ends.strftime('%d %b %Y')} unless it is renewed."
    )
    admins = db.query(User).filter(
        User.company_id == sub.company_id, User.role == UserRole.ADMIN, User.is_active.is_(True)
    )
    for admin in admins.all():
        send_notification(db, admin.id, title, message, type="warning", link="/settings/billing")
        send_email(admin.email, title, f"<p>{message}</p>")
