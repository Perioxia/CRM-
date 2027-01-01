"""What an invoice or quote comes to, on every path that makes one."""
import pytest

from app.models.core.company_settings import CompanySettings
from app.models.finance.invoice import Invoice
from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_client, create_company

PATHS = ["sales", "purchase", "v1"]


@pytest.fixture(autouse=True)
def _reset_rate_limits():
    auth_limiter._buckets.clear()
    yield


@pytest.fixture
def shop(client, db):
    company = create_company(db, name="Totals Co", company_code="TOT")
    admin = create_active_user(db, email="admin@totals.co", role="admin", company_id=company.id)
    settings = CompanySettings(company_id=company.id, company_name="Totals Co", tax_rate=18.0)
    db.add(settings)
    customer = create_client(db, company_id=company.id, name="Buyer", assigned_to_id=admin.id)
    login_user(client, admin.email)
    key = client.post("/api/api-keys", json={"name": "k", "access": "write"}).json()["token"]
    return {"settings": settings, "client_id": customer.id, "key": key}


def _create(client, shop, path, items, **extra):
    body = {"client_id": shop["client_id"], "items": items, **extra}
    if path == "v1":
        signed_in = client.headers.pop("Authorization", None)
        client.cookies.clear()
        response = client.post("/api/v1/invoices", json=body, headers={"Authorization": f"Bearer {shop['key']}"})
        if signed_in:
            client.headers["Authorization"] = signed_in
        return response
    return client.post("/api/invoices" if path == "sales" else "/api/purchase/invoices", json=body)


def _line(price, qty=1, **extra):
    return {"description": "Line", "quantity": qty, "unit_price": price, **extra}


@pytest.mark.parametrize("path", PATHS)
@pytest.mark.parametrize("price, discount", [(0.01, 50), (100, 100.01), (100, 5000)])
def test_a_discount_larger_than_the_subtotal_is_refused(client, db, shop, path, price, discount):
    response = _create(client, shop, path, [_line(price)], discount=discount)
    assert response.status_code == 400, response.text
    assert "discount" in response.json()["detail"].lower()
    assert db.query(Invoice).count() == 0


@pytest.mark.parametrize("action", ["send", "approve", "mark-paid"])
def test_a_negative_invoice_already_on_file_goes_no_further(client, db, shop, action):
    status = "Pending" if action == "mark-paid" else "Draft"
    invoice = Invoice(company_id=shop["settings"].company_id, invoice_number="INV-NEG",
                      client_id=shop["client_id"], subtotal=1, discount=50, total=-49, status=status)
    db.add(invoice)
    db.commit()
    url = (f"/api/purchase/sales/{invoice.id}/approve" if action == "approve"
           else f"/api/purchase/invoices/{invoice.id}/{action}")
    response = client.post(url, params={"payment_date": "2026-12-01"})
    assert response.status_code == 400, response.text
    assert "negative" in response.json()["detail"]
    db.expire_all()
    assert db.query(Invoice).one().status.value == status
