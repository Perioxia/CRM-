"""What an invoice or quote comes to, on every path that makes one."""
from decimal import Decimal

import pytest

from app.models.core.company_settings import CompanySettings
from app.models.finance.invoice import Invoice, InvoiceItem
from app.models.sales.product import Product
from app.services.finance.invoice_totals import apportion_discount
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


@pytest.mark.parametrize("path", PATHS)
def test_a_company_rate_of_zero_charges_no_tax(client, db, shop, path):
    shop["settings"].tax_rate = 0
    db.commit()
    response = _create(client, shop, path, [_line(1000)])
    assert response.status_code in (200, 201), response.text
    assert float(response.json()["total"]) == 1000


@pytest.mark.parametrize("extra", [{"items": [{"description": "Line", "quantity": 1, "unit_price": 1000}]},
                                   {"fee": 1000, "plan_name": "Plan", "fee_inclusive": False}])
def test_a_quote_at_a_company_rate_of_zero_has_no_tax(client, db, shop, extra):
    shop["settings"].tax_rate = 0
    db.commit()
    response = client.post("/api/quotes", json={"client_id": shop["client_id"], **extra})
    assert response.status_code == 201, response.text
    assert response.json()["tax"] == "0.00" and response.json()["total"] == "1000.00"
    pdf = client.get(f"/api/quotes/{response.json()['id']}/pdf").content
    assert b"0% applicable" in pdf or b"GST                     0.0% applicable" in pdf


def test_the_form_defaults_are_the_company_settings_for_every_role(client, db, shop):
    shop["settings"].tax_rate = 0
    shop["settings"].quote_validity_days = 15
    db.commit()
    for role in ("sales", "manager", "purchase", "md", "admin"):
        user = create_active_user(db, email=f"{role}@defaults.co", role=role, company_id=shop["settings"].company_id)
        login_user(client, user.email)
        response = client.get("/api/quotes/defaults")
        assert response.status_code == 200, response.text
        assert response.json() == {"tax_rate": 0, "quote_validity_days": 15}
    other = create_company(db, name="Other Totals", company_code="OTT")
    stranger = create_active_user(db, email="x@ott.co", role="sales", company_id=other.id)
    login_user(client, stranger.email)
    assert client.get("/api/quotes/defaults").json() == {"tax_rate": 18, "quote_validity_days": 5}


# CGST Act s.15(3)(a): a discount on the invoice reduces the taxable value.
def _mixed_rate_lines(db, shop):
    products = []
    for price, rate in ((900, 18), (100, 0), (750, 28)):
        product = Product(company_id=shop["settings"].company_id, name=f"At {rate}", unit_price=price,
                          tax_rate=rate, kind="service")
        db.add(product)
        db.commit()
        products.append(product)
    return [{"description": p.name, "quantity": 1, "unit_price": float(p.unit_price), "product_id": p.id}
            for p in products]


@pytest.mark.parametrize("path", ["sales", "purchase"])
def test_a_discount_comes_off_each_line_before_tax(client, db, shop, path):
    response = _create(client, shop, path, _mixed_rate_lines(db, shop), discount=100)
    assert response.status_code in (200, 201), response.text
    invoice = db.query(Invoice).one()
    assert (float(invoice.subtotal), float(invoice.tax), float(invoice.total)) == (1750, 350.74, 2000.74)
    assert sorted(float(item.tax) for item in invoice.items) == [0.0, 152.74, 198.0]
    pdf = client.get(f"/api/invoices/{invoice.id}/pdf").content
    assert b"Taxable value INR 1650.00" in pdf
    assert pdf.index(b"Discount INR 100.00") < pdf.index(b"Taxable value")


def test_the_public_api_takes_the_discount_off_before_tax(client, db, shop):
    response = _create(client, shop, "v1", [_line(600), _line(400)], discount=100)
    assert response.status_code == 201, response.text
    invoice = db.query(Invoice).one()
    assert (float(invoice.tax), float(invoice.total)) == (162.0, 1062.0)
    assert sorted(float(item.tax) for item in invoice.items) == [64.8, 97.2]


def test_an_invoice_taxed_before_its_discount_keeps_its_figures(client, db, shop):
    """Stored documents are not rewritten, and their PDF claims no taxable value they were not taxed on."""
    invoice = Invoice(company_id=shop["settings"].company_id, invoice_number="INV-OLD", client_id=shop["client_id"],
                      subtotal=1000, tax=180, discount=100, total=1080, status="Pending")
    invoice.items.append(InvoiceItem(company_id=invoice.company_id, description="Line", quantity=1,
                                     unit_price=1000, total=1000, tax_rate=18, tax=180))
    db.add(invoice)
    db.commit()
    pdf = client.get(f"/api/invoices/{invoice.id}/pdf").content
    assert b"Taxable value" not in pdf and b"Total INR 1080.00" in pdf
    assert pdf.index(b"Tax INR 180.00") < pdf.index(b"Discount INR 100.00")


@pytest.mark.parametrize("amounts, discount", [
    (["0.01", "0.01", "0.01"], "0.02"), (["900", "100", "750"], "100"), (["33.33", "33.33", "33.34"], "100"),
    (["10", "0", "5"], "0.05"), (["0"], "0"),
])
def test_the_shares_of_a_discount_add_up_and_never_exceed_their_line(amounts, discount):
    amounts = [Decimal(a) for a in amounts]
    shares = apportion_discount(amounts, Decimal(discount))
    assert sum(shares) == Decimal(discount)
    assert all(0 <= share <= amount for share, amount in zip(shares, amounts))
