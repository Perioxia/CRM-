"""The follow-up lists say which lead each row belongs to, and never print "None" for a company."""
from datetime import datetime, timedelta

import pytest

from app.routers.sales import follow_ups

# 02:00 IST on 2 January 2027 is still 1 January in UTC.
NOW = datetime(2027, 1, 1, 20, 30)


@pytest.fixture(autouse=True)
def _early_in_the_indian_day(monkeypatch):
    monkeypatch.setattr(follow_ups, "naive_utc_now", lambda: NOW)


@pytest.mark.parametrize("path,offset", [("/api/follow-ups/today", 0), ("/api/follow-ups/overdue", -2)])
def test_today_and_overdue_carry_the_lead_id(api, path, offset):
    lead = api.new_lead()
    day = (datetime(2027, 1, 2) + timedelta(days=offset)).date().isoformat()
    assert api.call("owner", "POST", "/api/follow-ups", json={"lead_id": lead, "scheduled_date": day}).status_code == 201
    rows = api.call("owner", "GET", path).json()["follow_ups"]
    assert [row["lead_id"] for row in rows] == [lead]


@pytest.mark.parametrize("company,label", [(None, "SECRETLEAD1"), ("Acme", "SECRETLEAD1 - Acme")])
def test_the_lead_name_includes_the_company_only_when_there_is_one(api, company, label):
    lead = api.new_lead(company=company)
    created = api.call("owner", "POST", "/api/follow-ups", json={"lead_id": lead, "scheduled_date": "2027-02-01"})
    assert api.call("owner", "GET", "/api/follow-ups").json()["items"][0]["lead_name"] == label
    assert api.call("owner", "GET", f"/api/follow-ups/{created.json()['id']}").json()["lead_name"] == label


def test_today_and_overdue_follow_the_indian_day(api):
    lead = api.new_lead()
    for day in ("2027-01-01", "2027-01-02"):
        assert api.call("owner", "POST", "/api/follow-ups", json={"lead_id": lead, "scheduled_date": day}).status_code == 201
    today = api.call("owner", "GET", "/api/follow-ups/today").json()
    assert (today["date"], today["total"]) == ("2027-01-02", 1)
    overdue = api.call("owner", "GET", "/api/follow-ups/overdue").json()["follow_ups"]
    assert [(row["scheduled_date"], row["days_overdue"]) for row in overdue] == [("2027-01-01", 1)]
