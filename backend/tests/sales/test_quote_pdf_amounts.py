"""The quote PDF prints what each line costs, not the price of one unit."""
import pytest

from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_client, create_company


@pytest.mark.parametrize("fee_inclusive, expected", [
    (True, [b"Professional fee INR 4500.00 / month + GST INR 810.00 / month"]),
    (False, [b"INR 4500.00 / month + GST INR 810.00 / month = INR 5310.00 / month"]),
])
def test_quote_pdf_prints_the_line_amount(client, db, fee_inclusive, expected):
    auth_limiter._buckets.clear()
    company = create_company(db, name="PDF Co", company_code="PDF")
    admin = create_active_user(db, email="admin@pdf.co", role="admin", company_id=company.id)
    customer = create_client(db, company_id=company.id, name="Customer")
    login_user(client, admin.email)
    quote = client.post("/api/quotes", json={
        "client_id": customer.id,
        "fee_inclusive": fee_inclusive,
        "items": [{"description": "Licence", "quantity": 3, "unit_price": "1500.00"}],
    })
    assert quote.status_code == 201, quote.text

    pdf = client.get(f"/api/quotes/{quote.json()['id']}/pdf")

    assert pdf.status_code == 200, pdf.text
    for text in expected:
        assert text in pdf.content
