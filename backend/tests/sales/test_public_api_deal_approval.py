"""Deals written through the public API follow the same approval rule as the web. An API key never approves."""
import pytest

from app.models.core.company_settings import CompanySettings
from app.models.core.user import User
from app.models.sales.deal import Deal
from app.models.sales.pipeline import PipelineStage
from app.utils.security import crm_access_token


@pytest.fixture
def public(client, db, org):
    row = db.query(CompanySettings).filter(CompanySettings.company_id == org.company.id).first()
    row.deal_approval_amount_threshold = 50000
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


def _create(public, amount):
    response = public("POST", "/api/v1/deals", json={"title": "Big", "amount": amount})
    assert response.status_code == 201, response.text
    return response.json()["id"]


def _status(db, deal_id):
    db.expire_all()
    return db.get(Deal, deal_id).approval_status


def _won_stage(db, deal_id):
    deal = db.get(Deal, deal_id)
    return db.query(PipelineStage.id).filter(
        PipelineStage.pipeline_id == deal.pipeline_id, PipelineStage.stage_type == "won").scalar()


def test_a_large_new_deal_waits_for_approval(public, db):
    assert _status(db, _create(public, "75000")) == "pending"
    assert _status(db, _create(public, "100")) is None


def test_raising_an_amount_asks_for_approval(public, db):
    deal_id = _create(public, "100")
    assert public("PATCH", f"/api/v1/deals/{deal_id}", json={"amount": "75000"}).status_code == 200
    assert _status(db, deal_id) == "pending"


def test_only_a_changed_amount_reopens_an_approval(api, public, db):
    deal_id = _create(public, "75000")
    assert api.call("md", "POST", f"/api/deals/{deal_id}/approve").status_code == 200
    assert public("PATCH", f"/api/v1/deals/{deal_id}", json={"amount": "75000"}).status_code == 200
    assert _status(db, deal_id) == "approved"
    assert public("PATCH", f"/api/v1/deals/{deal_id}", json={"amount": "80000"}).status_code == 200
    assert _status(db, deal_id) == "pending"


def test_a_deal_waiting_for_approval_cannot_be_closed(api, public, db):
    deal_id = _create(public, "100")
    won = _won_stage(db, deal_id)
    refused = public("PATCH", f"/api/v1/deals/{deal_id}", json={"amount": "75000", "stage_id": won})
    assert refused.status_code == 400, refused.text
    assert "approval" in refused.json()["detail"]
    db.expire_all()
    assert str(db.get(Deal, deal_id).amount) == "100.00"

    assert public("PATCH", f"/api/v1/deals/{deal_id}", json={"amount": "75000"}).status_code == 200
    assert api.call("md", "POST", f"/api/deals/{deal_id}/approve").status_code == 200
    assert public("PATCH", f"/api/v1/deals/{deal_id}", json={"stage_id": won}).status_code == 200
