"""Money columns are NUMERIC(12,2); a larger value is refused, not a server error."""
import pytest

from app.models.core.user import User
from tests.helpers.factories import create_client

TOO_BIG = "99999999999"
LARGEST = "9999999999.99"


@pytest.fixture
def customer(db, org):
    return create_client(db, company_id=org.company.id, name="Buyer", assigned_to_id=org.owner.id, team_id=org.alpha.id).id


@pytest.mark.parametrize("amount", [TOO_BIG, "9999999999.999"])
def test_a_deal_amount_too_large_is_refused(api, amount):
    response = api.call("owner", "POST", "/api/deals", json={"title": "Huge", "amount": amount})
    assert response.status_code == 400, response.text
    assert "too large" in response.json()["detail"]


def test_the_largest_amount_is_kept_and_a_larger_update_refused(api):
    created = api.call("owner", "POST", "/api/deals", json={"title": "Max", "amount": LARGEST})
    assert created.status_code == 201, created.text
    url = f"/api/deals/{created.json()['id']}"
    response = api.call("owner", "PATCH", url, json={"amount": 99999999999})
    assert response.status_code == 400, response.text


@pytest.mark.parametrize("body", [
    {"items": [{"description": "x", "quantity": 1, "unit_price": TOO_BIG}]},
    {"items": [{"description": "x", "quantity": 2, "unit_price": LARGEST}]},
    {"items": [{"description": "x", "quantity": 99999999999, "unit_price": "0"}]},
    {"fee": TOO_BIG, "plan_name": "Care"},
    {"fee": LARGEST, "plan_name": "Care", "fee_inclusive": False},
])
def test_a_quote_too_large_is_refused(api, customer, body):
    response = api.call("owner", "POST", "/api/quotes", json={"client_id": customer, **body})
    assert response.status_code == 400, response.text


def test_an_ordinary_quote_is_still_created(api, customer):
    response = api.call("owner", "POST", "/api/quotes", json={
        "client_id": customer, "items": [{"description": "x", "quantity": 2, "unit_price": "500"}],
    })
    assert response.status_code == 201, response.text


def test_the_public_api_refuses_a_deal_amount_too_large(client, db, org):
    from app.utils.security import crm_access_token

    admin = User(
        email="boss@acc.test", full_name="boss", hashed_password="unused", role="admin",
        company_id=org.company.id, status="active", is_active=True,
    )
    db.add(admin)
    db.commit()
    key = client.post("/api/api-keys", json={"name": "k", "access": "write"},
                                      headers={"Authorization": f"Bearer {crm_access_token(admin)}"})
    assert key.status_code in (200, 201), key.text
    headers = {"Authorization": f"Bearer {key.json()["token"]}"}
    created = client.post("/api/v1/deals", json={"title": "ok", "amount": "10"}, headers=headers)
    assert created.status_code == 201, created.text
    assert client.post("/api/v1/deals", json={"title": "x", "amount": TOO_BIG}, headers=headers).status_code == 400
    url = f"/api/v1/deals/{created.json()['id']}"
    assert client.patch(url, json={"amount": TOO_BIG}, headers=headers).status_code == 400


def test_a_deal_import_row_with_an_amount_too_large_is_skipped():
    from app.services.sales.deal_import import _parse_amount

    assert _parse_amount(TOO_BIG) is None
    assert str(_parse_amount("9,999,999,999.99")) == LARGEST
