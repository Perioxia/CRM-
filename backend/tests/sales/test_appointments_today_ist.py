"""Appointments "today" is the Indian calendar day, which starts at 18:30 UTC the day before."""
from datetime import datetime

import pytest

from app.routers.sales import meetings

# 02:00 IST on 2 January 2027 is still 1 January in UTC.
NOW = datetime(2027, 1, 1, 20, 30)


@pytest.fixture
def diary(api, monkeypatch):
    monkeypatch.setattr(meetings, "naive_utc_now", lambda: NOW)
    lead = api.new_lead()
    for subject, starts_at in (
        ("yesterday 23:00 IST", "2027-01-01T17:30:00Z"),
        ("today 00:30 IST", "2027-01-01T19:00:00Z"),
        ("today 23:00 IST", "2027-01-02T17:30:00Z"),
        ("tomorrow 00:30 IST", "2027-01-02T19:00:00Z"),
    ):
        response = api.call("owner", "POST", "/api/meetings",
                            json={"subject": subject, "starts_at": starts_at, "lead_id": lead})
        assert response.status_code == 201, response.text


def test_today_bucket_and_count_follow_the_indian_day(api, diary):
    listed = api.call("owner", "GET", "/api/meetings", params={"bucket": "today"}).json()["items"]
    assert sorted(m["subject"] for m in listed) == ["today 00:30 IST", "today 23:00 IST"]
    assert api.call("owner", "GET", "/api/meetings/summary").json()["today"] == 2
