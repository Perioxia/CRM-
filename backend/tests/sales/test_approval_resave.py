"""Saving a decided deal with the same amount keeps the decision; a new amount asks again."""
import pytest

from app.models.core.company_settings import CompanySettings


@pytest.fixture
def deal_url(api, db, org):
    row = db.query(CompanySettings).filter(CompanySettings.company_id == org.company.id).first()
    row.deal_approval_amount_threshold = 50000
    db.commit()
    created = api.call("owner", "POST", "/api/deals", json={"title": "Big", "amount": "75000"})
    assert created.json()["approval_status"] == "pending", created.text
    return f"/api/deals/{created.json()['id']}"


@pytest.mark.parametrize("decision,status", [("approve", "approved"), ("reject", "rejected")])
def test_an_unchanged_amount_keeps_the_decision(api, deal_url, decision, status):
    assert api.call("md", "POST", f"{deal_url}/{decision}").status_code == 200
    saved = api.call("owner", "PATCH", deal_url, json={"amount": 75000, "probability": 40})
    assert saved.status_code == 200, saved.text
    assert saved.json()["approval_status"] == status


def test_a_changed_amount_asks_again(api, deal_url):
    assert api.call("md", "POST", f"{deal_url}/approve").status_code == 200
    saved = api.call("owner", "PATCH", deal_url, json={"amount": 80000})
    assert saved.json()["approval_status"] == "pending"


def test_an_unchanged_amount_still_asks_when_the_threshold_was_added_later(api, db, org):
    created = api.call("owner", "POST", "/api/deals", json={"title": "Early", "amount": "75000"}).json()
    assert created["approval_status"] is None
    row = db.query(CompanySettings).filter(CompanySettings.company_id == org.company.id).first()
    row.deal_approval_amount_threshold = 50000
    db.commit()
    saved = api.call("owner", "PATCH", f"/api/deals/{created['id']}", json={"amount": 75000})
    assert saved.json()["approval_status"] == "pending"
