"""The reminders job turns a past-due Pending invoice Overdue, by the Indian calendar day."""
from datetime import date, datetime

import pytest

from app.models.core.enums import InvoiceStatus
from app.models.finance.invoice import Invoice
from app.services.sales.reminders import run_due_reminders
from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_client, create_company

# 19:00 UTC on 9 March is already 10 March in India.
NOW = datetime(2026, 3, 9, 19, 0)


@pytest.fixture(autouse=True)
def _reset_rate_limits():
    auth_limiter._buckets.clear()
    yield


def _company(db, code):
    company = create_company(db, name=code, company_code=code)
    customer = create_client(db, company_id=company.id, name="Buyer")

    def invoice(number, status, due):
        row = Invoice(company_id=company.id, invoice_number=number, client_id=customer.id, total=118,
                      status=status, due_date=due)
        db.add(row)
        db.commit()
        return row

    return company, invoice


def _statuses(db, company_id):
    db.expire_all()
    rows = db.query(Invoice).filter(Invoice.company_id == company_id)
    return {row.invoice_number: row.status.value for row in rows}


def test_only_past_due_pending_invoices_of_that_company_become_overdue(db):
    ours, invoice = _company(db, "OVA")
    theirs, their_invoice = _company(db, "OVB")
    invoice("PAST", InvoiceStatus.PENDING, date(2026, 3, 9))
    invoice("TODAY", InvoiceStatus.PENDING, date(2026, 3, 10))
    invoice("NODATE", InvoiceStatus.PENDING, None)
    invoice("PAID", InvoiceStatus.PAID, date(2026, 3, 1))
    invoice("DRAFT", InvoiceStatus.DRAFT, date(2026, 3, 1))
    their_invoice("THEIRS", InvoiceStatus.PENDING, date(2026, 3, 1))

    assert run_due_reminders(db, now=NOW, company_id=ours.id)["overdue"] == 1
    assert _statuses(db, ours.id) == {
        "PAST": "Overdue", "TODAY": "Pending", "NODATE": "Pending", "PAID": "Paid", "DRAFT": "Draft",
    }
    assert _statuses(db, theirs.id) == {"THEIRS": "Pending"}


def test_running_reminders_now_updates_the_overdue_figures(client, db):
    company, invoice = _company(db, "OVC")
    invoice("PAST", InvoiceStatus.PENDING, date(2026, 1, 15))
    admin = create_active_user(db, email="admin@ovc.co", role="admin", company_id=company.id)
    login_user(client, admin.email)
    assert client.post("/api/reminders/run").json()["overdue"] == 1
    assert client.get("/api/purchase/monitoring").json()["metrics"]["overdue_invoices"] == 1
    assert client.get("/api/md/revenue").json()["outstanding"] == 118
    listed = client.get("/api/purchase/sales").json()["sales"]
    assert [row["status"] for row in listed] == ["Overdue"]
