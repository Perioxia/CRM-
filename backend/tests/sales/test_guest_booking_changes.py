from datetime import datetime, timedelta, timezone
from unittest.mock import patch

import pytest

from app.models.sales.meeting import Meeting
from app.services.sales.booking import manage_key
from app.utils.rate_limit import auth_limiter, public_form_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


@pytest.fixture(autouse=True)
def _reset_limiters():
    auth_limiter._buckets.clear()
    public_form_limiter._buckets.clear()
    yield


def _when(days):
    return (datetime.now(timezone.utc) + timedelta(days=days)).replace(microsecond=0).isoformat()


def _booked(client, db, code="GBK"):
    company = create_company(db, name=f"Book {code}", company_code=code)
    admin = create_active_user(db, email=f"admin@{code.lower()}.com", role="admin", company_id=company.id)
    login_user(client, admin.email)
    slug = f"book-{code.lower()}"
    assert client.patch("/api/meetings/booking", json={"slug": slug, "host_user_id": admin.id}).status_code == 200
    with patch("app.services.sales.booking.send_email") as email:
        response = client.post(f"/api/public/book/{slug}/submit", json={
            "name": "<b>Guest</b>", "email": "guest@example.com", "starts_at": _when(3),
        })
    assert response.status_code == 201, response.text
    return response.json(), email, company, admin


def test_booking_gives_the_guest_a_link_without_their_own_words_in_the_email(client, db):
    body, email, _, _ = _booked(client, db)

    assert body["manage_path"] == f"/book/manage/{manage_key(body['meeting_id'])}"
    to, _, message = email.call_args.args
    assert to == "guest@example.com"
    assert body["manage_path"] in message
    assert "Guest" not in message


def test_a_guest_can_reschedule_then_cancel(client, db):
    body, _, _, _ = _booked(client, db)
    client.headers.pop("Authorization", None)
    client.cookies.clear()
    path = f"/api/public/book{body['manage_path'].removeprefix('/book')}"

    assert client.get(path).json()["can_change"] is True
    moved = client.post(f"{path}/reschedule", json={"starts_at": _when(5)})
    assert moved.status_code == 200, moved.text
    meeting = db.get(Meeting, body["meeting_id"])
    db.refresh(meeting)
    assert meeting.ends_at - meeting.starts_at == timedelta(hours=1)
    assert meeting.starts_at.date() == (datetime.now(timezone.utc) + timedelta(days=5)).date()

    assert client.post(f"{path}/reschedule", json={"starts_at": _when(-1)}).status_code == 400
    cancelled = client.post(f"{path}/cancel")
    assert cancelled.json()["status"] == "cancelled"
    assert client.post(f"{path}/reschedule", json={"starts_at": _when(6)}).status_code == 409


def test_a_guessed_or_borrowed_key_opens_nothing(client, db):
    body, _, _, _ = _booked(client, db)
    other = body["meeting_id"] + 1
    mac = manage_key(body["meeting_id"]).split(".")[1]

    for key in ("1.nope", f"{other}.{mac}", str(body["meeting_id"])):
        assert client.get(f"/api/public/book/manage/{key}").status_code == 404
        assert client.post(f"/api/public/book/manage/{key}/cancel").status_code == 404


def test_meetings_can_be_listed_for_a_month(client, db):
    body, _, _, admin = _booked(client, db)
    login_user(client, admin.email)

    inside = client.get("/api/meetings", params={"starts_from": _when(1), "starts_before": _when(10)}).json()
    outside = client.get("/api/meetings", params={"starts_from": _when(10), "starts_before": _when(40)}).json()

    assert [m["id"] for m in inside["items"]] == [body["meeting_id"]]
    assert outside["items"] == []
