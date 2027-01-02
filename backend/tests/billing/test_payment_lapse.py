import hashlib
import hmac
import json
from datetime import datetime, timedelta, timezone
from unittest.mock import patch

import pytest

from app.config import settings
from app.models.billing import Plan, Subscription
from app.services.billing.lapse import payment_lapsed
from app.services.billing.seed import seed_plans
from app.services.scheduled_jobs import active_company_ids
from app.tenancy import reset_tenant
from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company
from tests.ops.test_scheduled_jobs import needs_pg, restricted  # noqa: F401

SECRET = "whsec_test"


@pytest.fixture(autouse=True)
def _reset(monkeypatch):
    auth_limiter._buckets.clear()
    monkeypatch.setattr(settings, "RAZORPAY_WEBHOOK_SECRET", SECRET, raising=False)
    yield


def _company(db, code="LPS", *, status="past_due", paid_until_days=-30):
    seed_plans(db)
    company = create_company(db, name=f"Lapse {code}", company_code=code, status="active")
    plan = db.query(Plan).filter(Plan.name == "Starter").one()
    until = None if paid_until_days is None else datetime.now(timezone.utc) + timedelta(days=paid_until_days)
    sub = Subscription(company_id=company.id, plan_id=plan.id, status=status,
                       provider_subscription_id=f"sub_{code}", current_period_end=until)
    db.add(sub)
    db.commit()
    admin = create_active_user(db, email=f"admin@{code.lower()}.com", role="admin", company_id=company.id)
    rep = create_active_user(db, email=f"rep@{code.lower()}.com", role="sales", company_id=company.id)
    return company, sub, admin, rep


def _event(client, event_id, event, sub_id, current_end=None):
    entity = {"id": sub_id} | ({"current_end": current_end} if current_end else {})
    raw = json.dumps({"event": event, "payload": {"subscription": {"entity": entity}}}).encode()
    signature = hmac.new(SECRET.encode(), raw, hashlib.sha256).hexdigest()
    return client.post("/api/billing/webhook", content=raw, headers={
        "X-Razorpay-Signature": signature, "x-razorpay-event-id": event_id, "Content-Type": "application/json",
    })


def test_a_real_razorpay_event_records_the_paid_period(client, db):
    _, sub, _, _ = _company(db, status="trialing", paid_until_days=None)
    end = int((datetime.now(timezone.utc) + timedelta(days=30)).timestamp())

    assert _event(client, "evt_a", "subscription.charged", "sub_LPS", end).status_code == 200

    db.expire_all()
    saved = db.get(Subscription, sub.id)
    assert saved.status == "active"
    assert saved.current_period_end.replace(tzinfo=timezone.utc).timestamp() == end


def test_a_lapsed_member_is_shut_out_and_the_admin_can_only_pay(client, db):
    company, _, admin, rep = _company(db)

    refused = client.post("/api/auth/login", data={"username": rep.email, "password": "pw"})
    assert refused.status_code == 403, refused.text
    login_user(client, admin.email)
    assert client.get("/api/billing/subscription").status_code == 200
    assert client.get("/api/billing/plans").status_code == 200
    blocked = client.get("/api/leads")
    assert blocked.status_code == 403
    assert "overdue" in blocked.json()["detail"]
    assert company.id not in active_company_ids(db)


@pytest.mark.parametrize("status,days", [("past_due", -3), ("cancelled", 10), ("past_due", None), ("active", -30)])
def test_access_stays_while_grace_or_paid_time_remains(client, db, status, days):
    company, _, _, rep = _company(db, status=status, paid_until_days=days)

    login_user(client, rep.email)

    assert client.get("/api/leads").status_code == 200
    assert company.id in active_company_ids(db)


def test_a_new_charge_restores_access(client, db):
    _, _, _, rep = _company(db)
    end = int((datetime.now(timezone.utc) + timedelta(days=30)).timestamp())

    _event(client, "evt_b", "subscription.charged", "sub_LPS", end)

    login_user(client, rep.email)
    assert client.get("/api/leads").status_code == 200


def test_a_failed_payment_tells_the_admin_once(client, db):
    _, _, admin, _ = _company(db, status="active", paid_until_days=-1)

    with patch("app.services.billing.lapse.send_email") as email:
        _event(client, "evt_c", "subscription.halted", "sub_LPS")
        _event(client, "evt_d", "subscription.halted", "sub_LPS")

    assert [call.args[0] for call in email.call_args_list] == [admin.email]


@needs_pg
def test_the_lapse_is_seen_before_a_company_is_bound(db, restricted):
    """Sign-in and scheduled jobs check with no company bound, where row-level security hides rows."""
    company_id = _company(db, "RLS")[0].id
    db.commit()
    reset_tenant()

    with restricted() as session:
        assert session.query(Subscription).count() == 0, "row-level security is not in force for this role"
        assert payment_lapsed(session, company_id)
        assert session.query(Subscription).count() == 0, "the check must not leave the session bound"
