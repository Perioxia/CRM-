"""An invoice that reaches a customer has an issue date and a due date."""
from datetime import datetime, timedelta

import pytest

from app.models.core.company_settings import CompanySettings
from app.models.finance.invoice import Invoice
from app.utils.india_time import india_date
from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_client, create_company


@pytest.fixture(autouse=True)
def _reset_rate_limits():
    auth_limiter._buckets.clear()
    yield


def _shop(client, db, terms):
    company = create_company(db, name="Dated Co", company_code="DAT")
    admin = create_active_user(db, email="admin@dated.co", role="admin", company_id=company.id)
    db.add(CompanySettings(company_id=company.id, company_name="Dated Co", payment_terms=terms))
    customer = create_client(db, company_id=company.id, name="Buyer", assigned_to_id=admin.id)
    login_user(client, admin.email)
    return company.id, customer.id


@pytest.mark.parametrize("terms, days", [("Net 15 days", 15), ("Due on receipt", 0), ("", 30), ("As agreed", 30)])
def test_an_invoice_made_from_a_quote_is_dated(client, db, terms, days):
    _, customer_id = _shop(client, db, terms)
    quote = client.post("/api/quotes", json={
        "client_id": customer_id, "items": [{"description": "Job", "quantity": 1, "unit_price": 100}],
    }).json()
    order_id = client.post(f"/api/quotes/{quote['id']}/accept").json()["sales_order_id"]
    response = client.post(f"/api/sales-orders/{order_id}/invoice")
    assert response.status_code == 200, response.text
    invoice = db.query(Invoice).one()
    today = india_date(datetime.utcnow())
    assert (invoice.issued_date, invoice.due_date) == (today, today + timedelta(days=days))


def test_approving_an_undated_draft_dates_it(client, db):
    company_id, customer_id = _shop(client, db, "Net 30 days")
    invoice = Invoice(company_id=company_id, invoice_number="DRAFT-OLD", client_id=customer_id, total=118,
                      status="Draft")
    db.add(invoice)
    db.commit()
    assert client.post(f"/api/purchase/sales/{invoice.id}/approve").status_code == 200
    db.expire_all()
    invoice = db.query(Invoice).one()
    assert invoice.due_date == invoice.issued_date + timedelta(days=30)


def test_the_day_it_was_paid_is_sent_apart_from_the_due_date(client, db):
    company_id, customer_id = _shop(client, db, "Net 30 days")
    invoice = Invoice(company_id=company_id, invoice_number="INV-P", client_id=customer_id, total=118,
                      status="Pending", due_date=datetime(2030, 1, 31).date())
    db.add(invoice)
    db.commit()
    for url in (f"/api/invoices/{invoice.id}", f"/api/purchase/invoices/{invoice.id}"):
        assert client.get(url).json()["paid_at"] is None
    paid = client.post(f"/api/purchase/invoices/{invoice.id}/mark-paid", params={"payment_date": "2026-03-02"})
    assert paid.status_code == 200, paid.text
    for url in (f"/api/invoices/{invoice.id}", f"/api/purchase/invoices/{invoice.id}"):
        assert client.get(url).json()["paid_at"] == "2026-03-02"
