"""The follow-up lists say which lead each row belongs to, and never print "None" for a company."""
from datetime import datetime, timedelta, timezone

import pytest


@pytest.mark.parametrize("path,offset", [("/api/follow-ups/today", 0), ("/api/follow-ups/overdue", -2)])
def test_today_and_overdue_carry_the_lead_id(api, path, offset):
    lead = api.new_lead()
    day = (datetime.now(timezone.utc) + timedelta(days=offset)).date().isoformat()
    assert api.call("owner", "POST", "/api/follow-ups", json={"lead_id": lead, "scheduled_date": day}).status_code == 201
    rows = api.call("owner", "GET", path).json()["follow_ups"]
    assert [row["lead_id"] for row in rows] == [lead]


@pytest.mark.parametrize("company,label", [(None, "SECRETLEAD1"), ("Acme", "SECRETLEAD1 - Acme")])
def test_the_lead_name_includes_the_company_only_when_there_is_one(api, company, label):
    lead = api.new_lead(company=company)
    created = api.call("owner", "POST", "/api/follow-ups", json={"lead_id": lead, "scheduled_date": "2027-02-01"})
    assert api.call("owner", "GET", "/api/follow-ups").json()["items"][0]["lead_name"] == label
    assert api.call("owner", "GET", f"/api/follow-ups/{created.json()['id']}").json()["lead_name"] == label
