"""An invoice is paid once, whoever records it and however close together."""
import threading
import time

import pytest
from sqlalchemy import text

from app.database import get_db
from app.main import app
from app.models.core.enums import InvoiceStatus
from app.models.finance.invoice import Invoice
from app.models.finance.ledger import LedgerEntry
from app.utils.rate_limit import auth_limiter, portal_limiter
from tests.conftest import PG_TEST_URL, TestingSessionLocal
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_client, create_company


@pytest.fixture(autouse=True)
def _reset_rate_limits():
    auth_limiter._buckets.clear()
    portal_limiter._buckets.clear()
    yield


def _invoice(client, db, status=InvoiceStatus.PENDING, **extra):
    company = create_company(db, name="Pay Co", company_code="PAY")
    buyer = create_active_user(db, email="buyer@pay.co", role="purchase", company_id=company.id)
    customer = create_client(db, company_id=company.id, name="Customer")
    invoice = Invoice(company_id=company.id, invoice_number="INV-001", client_id=customer.id,
                      subtotal=100, tax=18, total=118, status=status, **extra)
    db.add(invoice)
    db.commit()
    login_user(client, buyer.email)
    return invoice.id


def _pay(client, invoice_id):
    return client.post(f"/api/purchase/invoices/{invoice_id}/mark-paid", params={"payment_date": "2026-12-01"})


def _ledger_rows(db):
    db.expire_all()
    return db.query(LedgerEntry).filter(LedgerEntry.ledger_slug == "payments_received").count()


def _status(db, invoice_id):
    db.expire_all()
    return db.query(Invoice).filter(Invoice.id == invoice_id).one().status


@pytest.mark.parametrize("status", [InvoiceStatus.PENDING, InvoiceStatus.OVERDUE])
def test_an_unpaid_invoice_is_paid_once(client, db, status):
    invoice_id = _invoice(client, db, status)
    assert _pay(client, invoice_id).status_code == 200
    again = _pay(client, invoice_id)
    assert again.status_code == 400
    assert "already paid" in again.json()["detail"]
    assert _ledger_rows(db) == 1


@pytest.mark.parametrize("status, words", [
    (InvoiceStatus.CANCELLED, "cancelled"),
    (InvoiceStatus.DRAFT, "draft"),
])
def test_cancelled_and_draft_invoices_cannot_be_marked_paid(client, db, status, words):
    invoice_id = _invoice(client, db, status)
    response = _pay(client, invoice_id)
    assert response.status_code == 400
    assert words in response.json()["detail"]
    assert _status(db, invoice_id) == status
    assert _ledger_rows(db) == 0


def test_a_cancelled_invoice_cannot_be_paid_through_its_old_link(client, db):
    invoice_id = _invoice(client, db, InvoiceStatus.CANCELLED,
                          payment_url="/p/pay/oldtoken", payment_reference="oldtoken")
    assert client.post("/api/portal/pay-stub/oldtoken").status_code == 400
    assert _status(db, invoice_id) == InvoiceStatus.CANCELLED
    assert _ledger_rows(db) == 0


def _lock_waiters(db_engine):
    with db_engine.connect() as conn:
        return conn.execute(text(
            "SELECT count(*) FROM pg_stat_activity "
            "WHERE datname = current_database() AND wait_event_type = 'Lock'"
        )).scalar()


@pytest.mark.skipif(not PG_TEST_URL, reason="row locks need PostgreSQL")
@pytest.mark.parametrize("second", ["purchase", "payment link"])
def test_two_payments_at_the_same_moment_record_one(client, db, db_engine, second):
    invoice_id = _invoice(client, db, payment_url="/p/pay/racetoken", payment_reference="racetoken")
    db.close()

    def own_session():
        session = TestingSessionLocal()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = own_session
    results = []
    calls = [
        lambda: _pay(client, invoice_id),
        (lambda: _pay(client, invoice_id)) if second == "purchase"
        else (lambda: client.post("/api/portal/pay-stub/racetoken")),
    ]
    threads = [threading.Thread(target=lambda call=call: results.append(call().status_code)) for call in calls]

    # Holding the row makes both requests arrive before either can finish.
    holder = TestingSessionLocal()
    try:
        holder.query(Invoice).filter(Invoice.id == invoice_id).with_for_update().one()
        for thread in threads:
            thread.start()
        deadline = time.monotonic() + 20
        while _lock_waiters(db_engine) < 2 and time.monotonic() < deadline:
            time.sleep(0.05)
        assert _lock_waiters(db_engine) == 2
    finally:
        holder.rollback()
        holder.close()
    for thread in threads:
        thread.join(30)

    assert _ledger_rows(db) == 1
    assert _status(db, invoice_id) == InvoiceStatus.PAID
    if second == "purchase":
        assert sorted(results) == [200, 400]
