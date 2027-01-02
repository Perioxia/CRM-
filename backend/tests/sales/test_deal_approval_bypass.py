"""No path may leave a deal Won with a value that needed approval and never got it."""
import pytest

from app.models.core.company_settings import CompanySettings
from app.models.core.user import User
from app.models.sales.deal import Deal
from app.models.sales.pipeline import PipelineStage
from app.utils.security import crm_access_token


def _threshold(db, org, value=50000):
    row = db.query(CompanySettings).filter(CompanySettings.company_id == org.company.id).first()
    row.deal_approval_amount_threshold = value
    db.commit()


def _new_deal(api, amount, who="owner", **extra):
    response = api.call(who, "POST", "/api/deals", json={"title": "Big", "amount": amount} | extra)
    assert response.status_code == 201, response.text
    return response.json()


def _stage(api, stage_type):
    stages = api.call("owner", "GET", "/api/deals/board").json()["stages"]
    return next(s["stage_id"] for s in stages if s["stage_type"] == stage_type)


def _next_task(api, deal_id):
    response = api.call("owner", "POST", "/api/tasks", json={
        "title": "Next", "due_date": "2099-01-01", "deal_id": deal_id,
        "assigned_to_id": api.org.owner.id,
    })
    assert response.status_code in (200, 201), response.text


def _move(api, deal_id, stage_id, who="owner"):
    return api.call(who, "PATCH", f"/api/deals/{deal_id}/stage", json={"stage_id": stage_id})


def _row(db, deal_id):
    db.expire_all()
    return db.get(Deal, deal_id)


@pytest.mark.parametrize("raised", ["800000", "50000"])
def test_a_rep_cannot_raise_the_value_of_a_won_deal(api, db, org, raised):
    _threshold(db, org)
    deal_id = _new_deal(api, "800000")["id"]
    _next_task(api, deal_id)
    won = _stage(api, "won")
    assert _move(api, deal_id, won).status_code == 400
    assert api.call("owner", "PATCH", f"/api/deals/{deal_id}", json={"amount": 100}).status_code == 200
    assert _move(api, deal_id, won).status_code == 200

    refused = api.call("owner", "PATCH", f"/api/deals/{deal_id}", json={"amount": raised})
    assert refused.status_code == 400, refused.text
    assert str(_row(db, deal_id).amount) == "100.00"


def test_an_approved_won_deal_keeps_its_value(api, db, org):
    _threshold(db, org)
    deal_id = _new_deal(api, "800000")["id"]
    _next_task(api, deal_id)
    assert api.call("md", "POST", f"/api/deals/{deal_id}/approve").status_code == 200
    assert _move(api, deal_id, _stage(api, "won")).status_code == 200

    assert api.call("owner", "PATCH", f"/api/deals/{deal_id}", json={"amount": 900000}).status_code == 400
    assert str(_row(db, deal_id).amount) == "800000.00"
    saved = api.call("owner", "PATCH", f"/api/deals/{deal_id}", json={"amount": 800000, "probability": 100})
    assert saved.status_code == 200, saved.text
    changed = api.call("md", "PATCH", f"/api/deals/{deal_id}", json={"amount": 900000})
    assert changed.status_code == 200, changed.text


def test_a_deal_cannot_be_created_already_won_above_the_threshold(api, db, org):
    _threshold(db, org)
    won = _stage(api, "won")
    refused = api.call("owner", "POST", "/api/deals",
                       json={"title": "Sneaky", "amount": "800000", "stage_id": won,
                             "pipeline_id": db.get(PipelineStage, won).pipeline_id})
    assert refused.status_code == 400, refused.text
    assert db.query(Deal).filter(Deal.title == "Sneaky").count() == 0
    assert _new_deal(api, "100", stage_id=won)["stage_type"] == "won"
    assert _new_deal(api, "800000", who="md", stage_id=won)["stage_type"] == "won"


def test_a_deal_older_than_the_threshold_asks_before_it_is_won(api, db, org):
    deal_id = _new_deal(api, "800000")["id"]
    _next_task(api, deal_id)
    _threshold(db, org)
    won = _stage(api, "won")

    assert _move(api, deal_id, won).status_code == 400
    assert _row(db, deal_id).approval_status == "pending"
    assert api.call("md", "POST", f"/api/deals/{deal_id}/approve").status_code == 200
    assert _move(api, deal_id, won).status_code == 200


def test_an_approver_can_win_a_deal_that_never_asked(api, db, org):
    deal_id = _new_deal(api, "800000")["id"]
    _next_task(api, deal_id)
    _threshold(db, org)
    assert _move(api, deal_id, _stage(api, "won"), who="md").status_code == 200


@pytest.fixture
def public(client, db, org):
    admin = User(email="boss@acc.test", full_name="boss", hashed_password="unused", role="admin",
                 company_id=org.company.id, status="active", is_active=True)
    db.add(admin)
    db.commit()
    key = client.post("/api/api-keys", json={"name": "k", "access": "write"},
                      headers={"Authorization": f"Bearer {crm_access_token(admin)}"}).json()["token"]

    def call(method, path, **kwargs):
        client.cookies.clear()
        return client.request(method, path, headers={"Authorization": f"Bearer {key}"}, **kwargs)

    return call


def test_the_public_api_cannot_create_a_large_won_deal(api, public, db, org):
    _threshold(db, org)
    won = _stage(api, "won")
    body = {"title": "Keyed", "amount": "800000", "stage_id": won,
            "pipeline_id": db.get(PipelineStage, won).pipeline_id}
    assert public("POST", "/api/v1/deals", json=body).status_code == 400
    assert db.query(Deal).filter(Deal.title == "Keyed").count() == 0
    assert public("POST", "/api/v1/deals", json=body | {"amount": "100"}).status_code == 201


def test_the_public_api_cannot_raise_a_won_deal(api, public, db, org):
    _threshold(db, org)
    deal_id = public("POST", "/api/v1/deals", json={"title": "Small", "amount": "100"}).json()["id"]
    assert public("PATCH", f"/api/v1/deals/{deal_id}", json={"stage_id": _stage(api, "won")}).status_code == 200
    refused = public("PATCH", f"/api/v1/deals/{deal_id}", json={"amount": "800000"})
    assert refused.status_code == 400, refused.text
    assert str(_row(db, deal_id).amount) == "100.00"


def test_the_public_api_asks_before_winning_an_older_deal(api, public, db, org):
    deal_id = public("POST", "/api/v1/deals", json={"title": "Early", "amount": "800000"}).json()["id"]
    won = _stage(api, "won")
    _threshold(db, org)
    assert public("PATCH", f"/api/v1/deals/{deal_id}", json={"stage_id": won}).status_code == 400
    assert _row(db, deal_id).approval_status == "pending"


def _import(api, amount):
    assert api.call("owner", "POST", "/api/clients", json={"name": "Acme"}).status_code in (200, 201)
    csv = f"title,amount,client_name\nImported,{amount},Acme\n".encode()
    return api.call("owner", "POST", "/api/import/deals/commit", files={"file": ("d.csv", csv, "text/csv")})


def test_imported_deals_ask_for_approval_and_never_start_won(api, db, org):
    _threshold(db, org)
    won = _stage(api, "won")
    db.get(PipelineStage, won).position = -1
    db.commit()
    response = _import(api, "800000")
    assert response.status_code == 200, response.text
    deal = db.query(Deal).filter(Deal.title == "Imported").one()
    assert deal.stage_id != won
    assert deal.approval_status == "pending"
