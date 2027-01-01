"""A purchase invoice keeps the product link and charges the product's own GST rate; details show the discount."""
import pytest

from app.models.finance.invoice import Invoice, InvoiceItem
from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_client, create_company


@pytest.fixture(autouse=True)
def _reset_auth_rate_limit():
    auth_limiter._buckets.clear()
    yield


def _shop(client, db):
    company = create_company(db, name="Rate Co", company_code="RTC")
    buyer = create_active_user(db, email="buyer@rtc.co", role="purchase", company_id=company.id)
    customer = create_client(db, company_id=company.id, name="Customer")
    login_user(client, buyer.email)
    stock = client.post("/api/inventory", json={"name": "Rice", "sku": "RICE", "unit_price": 40,
                                                "quantity": 10, "reorder_level": 1}).json()
    product = client.post("/api/products", json={"name": "Rice bag", "sku": "P-RICE", "kind": "goods",
                                                 "unit_price": 200, "tax_rate": 5, "hsn": "1006",
                                                 "stock_item_id": stock["id"]}).json()
    return customer, product


def _create(client, customer, items, **extra):
    return client.post("/api/purchase/invoices", json={"client_id": customer.id, "items": items, **extra})


def test_a_product_line_keeps_its_link_and_tax_rate(client, db):
    customer, product = _shop(client, db)

    created = _create(client, customer, [
        {"description": "", "product_id": product["id"], "quantity": 3},
        {"description": "Labour", "quantity": 1, "unit_price": 100},
    ])

    assert created.status_code == 200, created.text
    invoice = db.query(Invoice).filter(Invoice.id == created.json()["id"]).one()
    assert (float(invoice.subtotal), float(invoice.tax), float(invoice.total)) == (700, 30 + 18, 748)
    rice, labour = db.query(InvoiceItem).filter(InvoiceItem.invoice_id == invoice.id).order_by(InvoiceItem.id)
    assert (rice.description, rice.product_id, rice.hsn) == ("Rice bag", product["id"], "1006")
    assert (float(rice.unit_price), float(rice.tax_rate), float(rice.tax)) == (200, 5, 30)
    assert (labour.product_id, float(labour.tax_rate), float(labour.tax)) == (None, 18, 18)


def test_a_purchase_invoice_still_takes_nothing_from_stock_even_when_rejected(client, db):
    customer, product = _shop(client, db)
    created = _create(client, customer, [{"description": "Rice", "product_id": product["id"], "quantity": 3}])
    assert client.post(f"/api/purchase/sales/{created.json()['id']}/reject", params={"reason": "x"}).status_code == 200
    assert [i["quantity"] for i in client.get("/api/inventory").json()["items"]] == [10]


def test_another_companys_product_is_refused(client, db):
    _customer, product = _shop(client, db)
    other = create_company(db, name="Other", company_code="OTR")
    outsider = create_active_user(db, email="buyer@otr.co", role="purchase", company_id=other.id)
    theirs = create_client(db, company_id=other.id, name="Theirs")
    client.headers.pop("Authorization", None)
    login_user(client, outsider.email)

    refused = _create(client, theirs, [{"description": "x", "product_id": product["id"], "quantity": 1}])

    assert refused.status_code == 400, refused.text
    assert db.query(Invoice).filter(Invoice.company_id == other.id).count() == 0


@pytest.mark.parametrize("path", ["/api/invoices/{}", "/api/purchase/invoices/{}"])
def test_invoice_detail_includes_the_discount(client, db, path):
    customer, product = _shop(client, db)
    created = _create(client, customer, [{"description": "Rice", "product_id": product["id"], "quantity": 3}],
                      discount=50)

    detail = client.get(path.format(created.json()["id"])).json()

    assert float(detail["discount"]) == 50
    assert float(detail["subtotal"]) + float(detail["tax"]) - float(detail["discount"]) == float(detail["total"])


def test_the_invoice_pdf_shows_the_discount(client, db):
    customer, product = _shop(client, db)
    created = _create(client, customer, [{"description": "Rice", "product_id": product["id"], "quantity": 3}],
                      discount=50)
    pdf = client.get(f"/api/invoices/{created.json()['id']}/pdf").content
    assert b"Discount INR 50.00" in pdf
