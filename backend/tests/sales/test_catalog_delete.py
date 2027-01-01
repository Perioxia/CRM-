"""Deleting a product or stock item that something still points at answers properly, not with a 500."""
import pytest

from app.models.sales.price_book import PriceBookEntry
from app.models.sales.product import Product
from app.models.ops.stock_item import StockItem
from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


@pytest.fixture(autouse=True)
def _reset_rate_limits():
    auth_limiter._buckets.clear()
    yield


@pytest.fixture
def shop(client, db):
    company = create_company(db, name="Delete Co", company_code="DEL")
    create_active_user(db, email="admin@del.co", role="admin", company_id=company.id)
    login_user(client, "admin@del.co")
    stock = client.post("/api/inventory", json={"name": "Pipe", "quantity": 0}).json()
    product = client.post("/api/products", json={
        "name": "Pipe", "unit_price": 10, "tax_rate": 18, "stock_item_id": stock["id"],
    }).json()
    return {"stock_id": stock["id"], "product_id": product["id"]}


@pytest.mark.parametrize("call", [
    lambda client, sid: client.delete(f"/api/inventory/{sid}"),
    lambda client, sid: client.post(f"/api/inventory/{sid}/delete"),
])
def test_a_stock_item_a_product_uses_is_not_deleted(client, db, shop, call):
    response = call(client, shop["stock_id"])
    assert response.status_code == 400, response.text
    assert "Pipe" in response.json()["detail"]
    assert db.query(StockItem).count() == 1
    assert client.delete(f"/api/products/{shop['product_id']}").status_code == 204
    assert call(client, shop["stock_id"]).status_code == 200


def test_deleting_a_product_takes_its_price_book_prices_with_it(client, db, shop):
    book = client.post("/api/price-books", json={"name": "Trade"}).json()
    saved = client.put(f"/api/price-books/{book['id']}/entries",
                       json={"entries": [{"product_id": shop["product_id"], "unit_price": 8}]})
    assert saved.status_code == 200, saved.text
    assert client.delete(f"/api/products/{shop['product_id']}").status_code == 204
    assert db.query(Product).count() == 0 and db.query(PriceBookEntry).count() == 0
