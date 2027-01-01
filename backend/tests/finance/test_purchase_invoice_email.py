"""Purchase "send" and "send reminder" really email the client, and say so honestly when they cannot."""
import email
import smtplib
from datetime import date

import pytest

from app.config import settings
from app.models.core.enums import InvoiceStatus
from app.models.finance.invoice import Invoice
from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_client, create_company


@pytest.fixture(autouse=True)
def _reset_auth_rate_limit():
    auth_limiter._buckets.clear()
    yield


class Outbox(list):
    fail = False


@pytest.fixture
def outbox(monkeypatch):
    """SMTP is configured and every message lands here instead of on the network."""
    sent = Outbox()

    class FakeSMTP:
        def __init__(self, *args, **kwargs):
            pass

        def ehlo(self):
            pass

        def starttls(self):
            pass

        def login(self, *args):
            pass

        def sendmail(self, from_email, to_email, text):
            if sent.fail:
                raise smtplib.SMTPException("relay refused")
            sent.append((to_email, email.message_from_string(text)))

        def quit(self):
            pass

    for name, value in (("SMTP_HOST", "smtp.test"), ("SMTP_PORT", 587), ("SMTP_USER", "crm@shop.test"),
                        ("SMTP_PASSWORD", "pw")):
        monkeypatch.setattr(settings, name, value)
    monkeypatch.setattr(smtplib, "SMTP", FakeSMTP)
    return sent


def _parts(message):
    body, files = "", {}
    for part in message.walk():
        if part.get_filename():
            files[part.get_filename()] = part.get_payload(decode=True)
        elif part.get_content_type() == "text/html":
            body = part.get_payload(decode=True).decode()
    return body, files


def _shop(client, db, *, client_email="client@buyer.test"):
    company = create_company(db, name="Mail Co", company_code="MLC")
    buyer = create_active_user(db, email="buyer@mlc.co", role="purchase", company_id=company.id)
    customer = create_client(db, company_id=company.id, name="<Acme> & Sons", email=client_email)
    login_user(client, buyer.email)
    return company, customer


def _draft(client, customer):
    created = client.post("/api/purchase/invoices", json={
        "client_id": customer.id,
        "items": [{"description": "Service", "quantity": 2, "unit_price": 100}],
    })
    assert created.status_code == 200, created.text
    return created.json()


def _row(db, invoice_id):
    db.expire_all()
    return db.query(Invoice).filter(Invoice.id == invoice_id).one()


def _set(db, invoice_id, **values):
    db.query(Invoice).filter(Invoice.id == invoice_id).update(values)
    db.commit()


def test_sending_a_draft_emails_the_client_and_gives_it_the_company_number(client, db, outbox):
    _company, customer = _shop(client, db)
    draft = _draft(client, customer)

    response = client.post(f"/api/purchase/invoices/{draft['id']}/send")

    assert response.status_code == 200, response.text
    row = _row(db, draft["id"])
    assert row.status == InvoiceStatus.PENDING
    assert row.invoice_number.startswith("INV-")
    [(to, message)] = outbox
    assert to == "client@buyer.test"
    assert row.invoice_number in message["Subject"]
    body, files = _parts(message)
    assert "&lt;Acme&gt; &amp; Sons" in body and "<Acme>" not in body
    assert "236.00" in body
    assert files[f"{row.invoice_number}.pdf"].startswith(b"%PDF")
    assert row.invoice_number.encode() in files[f"{row.invoice_number}.pdf"]


@pytest.mark.parametrize("problem, status_code, words", [
    ("no_client_email", 400, "no email address"),
    ("not_configured", 503, "not set up"),
    ("smtp_fails", 502, "could not be sent"),
])
@pytest.mark.parametrize("action", ["send", "send-reminder"])
def test_when_nothing_can_be_sent_it_says_so_and_changes_nothing(
    client, db, outbox, monkeypatch, action, problem, status_code, words
):
    _company, customer = _shop(client, db, client_email=None if problem == "no_client_email" else "c@buyer.test")
    draft = _draft(client, customer)
    if action == "send-reminder":
        _set(db, draft["id"], status=InvoiceStatus.PENDING)
    if problem == "not_configured":
        monkeypatch.setattr(settings, "SMTP_HOST", "")
    outbox.fail = problem == "smtp_fails"
    before = _row(db, draft["id"])
    before = (before.status, before.invoice_number, before.issued_date)

    response = client.post(f"/api/purchase/invoices/{draft['id']}/{action}")

    assert response.status_code == status_code, response.text
    assert words in response.json()["detail"]
    after = _row(db, draft["id"])
    assert (after.status, after.invoice_number, after.issued_date) == before
    assert outbox == []


@pytest.mark.parametrize("status", [InvoiceStatus.PENDING, InvoiceStatus.OVERDUE])
def test_a_reminder_for_an_unpaid_invoice_reaches_the_client(client, db, outbox, status):
    _company, customer = _shop(client, db)
    draft = _draft(client, customer)
    _set(db, draft["id"], status=status)

    response = client.post(f"/api/purchase/invoices/{draft['id']}/send-reminder")

    assert response.status_code == 200, response.text
    [(to, message)] = outbox
    assert to == "client@buyer.test"
    assert message["Subject"].startswith("Payment reminder")
    assert _row(db, draft["id"]).status == status


def test_sending_again_keeps_the_status_and_issue_date(client, db, outbox):
    _company, customer = _shop(client, db)
    draft = _draft(client, customer)
    _set(db, draft["id"], status=InvoiceStatus.OVERDUE, issued_date=date(2026, 1, 5))

    assert client.post(f"/api/purchase/invoices/{draft['id']}/send").status_code == 200

    row = _row(db, draft["id"])
    assert (row.status, row.issued_date) == (InvoiceStatus.OVERDUE, date(2026, 1, 5))
    assert len(outbox) == 1


@pytest.mark.parametrize("action, status, words", [
    ("send", InvoiceStatus.PAID, "already paid"),
    ("send", InvoiceStatus.CANCELLED, "cancelled"),
    ("send-reminder", InvoiceStatus.PAID, "already paid"),
    ("send-reminder", InvoiceStatus.CANCELLED, "cancelled"),
    ("send-reminder", InvoiceStatus.DRAFT, "not been sent"),
])
def test_closed_invoices_are_not_emailed(client, db, outbox, action, status, words):
    _company, customer = _shop(client, db)
    draft = _draft(client, customer)
    _set(db, draft["id"], status=status)

    response = client.post(f"/api/purchase/invoices/{draft['id']}/{action}")

    assert response.status_code == 400, response.text
    assert words in response.json()["detail"]
    assert _row(db, draft["id"]).status == status
    assert outbox == []


@pytest.mark.parametrize("action", ["send", "send-reminder"])
def test_another_company_cannot_email_the_invoice(client, db, outbox, action):
    _company, customer = _shop(client, db)
    draft = _draft(client, customer)
    _set(db, draft["id"], status=InvoiceStatus.PENDING)
    other = create_company(db, name="Other", company_code="OTH")
    outsider = create_active_user(db, email="buyer@oth.co", role="purchase", company_id=other.id)
    client.headers.pop("Authorization", None)
    login_user(client, outsider.email)

    assert client.post(f"/api/purchase/invoices/{draft['id']}/{action}").status_code == 404
    assert outbox == []
