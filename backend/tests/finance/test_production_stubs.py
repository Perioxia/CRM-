"""Without a payment gateway or e-invoice credentials, production records no payment and issues no IRN."""
import pytest

from app.config import settings
from app.models.core.company_settings import CompanySettings
from app.models.finance.invoice import Invoice
from app.models.finance.ledger import LedgerEntry
from app.utils.rate_limit import auth_limiter, portal_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_client, create_company


@pytest.fixture(autouse=True)
def _reset_rate_limits():
    auth_limiter._buckets.clear()
    portal_limiter._buckets.clear()
    yield


def _production(monkeypatch):
    monkeypatch.setattr(settings, "ENVIRONMENT", "production")


def _shared_invoice(client, db):
    company = create_company(db, name="Gate Co", company_code="GAT")
    admin = create_active_user(db, email="admin@gate.co", role="admin", company_id=company.id)
    db.add(CompanySettings(company_id=company.id, company_name="Gate Co", gst_number="27AABCU9603R1ZM"))
    customer = create_client(db, company_id=company.id, name="Buyer", gstin="29AAAAA0000A1Z5")
    login_user(client, admin.email)
    invoice_id = client.post("/api/invoices", json={
        "client_id": customer.id, "items": [{"description": "Job", "quantity": 1, "unit_price": 100}],
    }).json()["id"]
    db.query(Invoice).filter(Invoice.id == invoice_id).update({"status": "Pending"})
    db.commit()
    token = client.post(f"/api/invoices/{invoice_id}/share").json()["token"]
    return invoice_id, token


def _test_pay_token(client, token):
    response = client.post(f"/api/portal/invoices/{token}/pay")
    assert response.status_code == 200, response.text
    return response.json()["payment_url"].rsplit("/", 1)[-1]


def _assert_unpaid(db, invoice_id):
    db.expire_all()
    assert db.query(Invoice).filter(Invoice.id == invoice_id).one().status.value == "Pending"
    assert db.query(LedgerEntry).filter(LedgerEntry.ledger_slug == "payments_received").count() == 0


def test_outside_production_the_test_payment_is_labelled(client, db):
    invoice_id, token = _shared_invoice(client, db)
    page = client.get(f"/api/portal/invoices/{token}").json()
    assert page["payable"] is True and page["test_payment"] is True
    assert client.get(f"/api/invoices/{invoice_id}").json()["online_payment"] == "test"
    pay_token = _test_pay_token(client, token)
    assert client.get(f"/api/portal/pay-stub/{pay_token}").status_code == 200
    assert client.post(f"/api/portal/pay-stub/{pay_token}").status_code == 200


def test_production_without_a_gateway_takes_no_payment(client, db, monkeypatch):
    invoice_id, token = _shared_invoice(client, db)
    pay_token = _test_pay_token(client, token)  # a test link left in the database
    _production(monkeypatch)

    page = client.get(f"/api/portal/invoices/{token}").json()
    assert page["payable"] is False and page["payment_url"] is None and page["test_payment"] is False
    assert client.get(f"/api/invoices/{invoice_id}").json()["online_payment"] is None
    for response in (
        client.post(f"/api/portal/invoices/{token}/pay"),
        client.post(f"/api/invoices/{invoice_id}/payment-link"),
    ):
        assert response.status_code == 503, response.text
        assert "not set up" in response.json()["detail"]
    for response in (client.get(f"/api/portal/pay-stub/{pay_token}"), client.post(f"/api/portal/pay-stub/{pay_token}")):
        assert response.status_code == 403, response.text
    _assert_unpaid(db, invoice_id)


def test_production_without_credentials_issues_no_irn(client, db, monkeypatch):
    invoice_id, _ = _shared_invoice(client, db)
    _production(monkeypatch)
    response = client.post(f"/api/invoices/{invoice_id}/einvoice")
    assert response.status_code == 503, response.text
    assert "not set up" in response.json()["detail"]
    db.expire_all()
    assert db.query(Invoice).filter(Invoice.id == invoice_id).one().irn is None
    assert client.get(f"/api/invoices/{invoice_id}").json()["einvoice_mode"] is None


def test_a_test_irn_is_labelled_and_never_shown_in_production(client, db, monkeypatch):
    invoice_id, _ = _shared_invoice(client, db)
    assert client.get(f"/api/invoices/{invoice_id}").json()["einvoice_mode"] == "test"
    irn = client.post(f"/api/invoices/{invoice_id}/einvoice").json()["irn"]
    detail = client.get(f"/api/invoices/{invoice_id}").json()
    assert detail["irn"] == irn and detail["irn_test"] is True
    assert b"TEST IRN" in client.get(f"/api/invoices/{invoice_id}/pdf").content

    _production(monkeypatch)
    detail = client.get(f"/api/invoices/{invoice_id}").json()
    assert detail["irn"] is None and detail["ack_no"] is None and detail["irn_test"] is False
    pdf = client.get(f"/api/invoices/{invoice_id}/pdf").content
    assert irn.encode() not in pdf and b"IRN" not in pdf
    assert client.post(f"/api/invoices/{invoice_id}/einvoice").status_code == 503
