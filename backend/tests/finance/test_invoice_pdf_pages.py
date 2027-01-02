"""The invoice PDF is emailed to the client, so it names them, says when it is due and lists every line."""
import re
from datetime import date

from app.models.finance.invoice import Invoice, InvoiceItem
from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_client, create_company


def test_every_line_the_client_and_the_due_date_are_in_the_pdf(client, db):
    auth_limiter._buckets.clear()
    company = create_company(db, name="Long Co", company_code="LNG")
    admin = create_active_user(db, email="admin@lng.co", role="admin", company_id=company.id)
    customer = create_client(db, company_id=company.id, name="Acme (North) Traders")
    invoice = Invoice(company_id=company.id, invoice_number="INV-LONG", client_id=customer.id, total=60,
                      issued_date=date(2027, 1, 1), due_date=date(2027, 1, 31))
    db.add(invoice)
    db.flush()
    db.add_all(InvoiceItem(company_id=company.id, invoice_id=invoice.id, description=f"Item {n:03d}",
                           quantity=1, unit_price=1, total=1) for n in range(60))
    db.add(InvoiceItem(company_id=company.id, invoice_id=invoice.id,
                       description="Survey of " + "the north boundary wall " * 8 + "ENDMARK",
                       quantity=1, unit_price=1, total=1))
    db.commit()
    login_user(client, admin.email)

    pdf = client.get(f"/api/invoices/{invoice.id}/pdf").content

    assert rb"Bill to: Acme \(North\) Traders" in pdf
    assert b"Issue date: 01 January 2027" in pdf
    assert b"Due date: 31 January 2027" in pdf
    assert [n for n in range(60) if f"Item {n:03d}".encode() not in pdf] == []
    assert b"ENDMARK" in pdf
    assert b"/Count 2" in pdf
    assert max(len(line) for line in re.findall(rb"\((.*)\) Tj", pdf)) <= 100
    assert b"Total INR 60.00" in pdf
