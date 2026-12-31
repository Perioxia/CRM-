import pytest

from app.models.core.refresh_token import RefreshToken
from app.models.core.user import User
from app.models.sales.lead import Lead
from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


@pytest.fixture
def company(db):
    auth_limiter._buckets.clear()
    return create_company(db, name="Del Co", company_code="DEL", status="active")


def _delete(client, password="pw"):
    return client.post("/api/auth/delete-account", json={"password": password})


def test_account_is_stripped_and_its_sessions_end(db, client, company):
    user = create_active_user(db, email="rep@del.com", role="sales", company_id=company.id, phone="999")
    other = create_active_user(db, email="other@del.com", role="sales", company_id=company.id)
    lead = Lead(company_id=company.id, name="Kept lead", assigned_to_id=user.id)
    db.add(lead)
    db.commit()
    login_user(client, "other@del.com")
    login_user(client, "rep@del.com")

    resp = _delete(client)

    assert resp.status_code == 200, resp.text
    db.expire_all()
    gone = db.get(User, user.id)
    assert (gone.full_name, gone.phone, gone.status.value) == ("Deleted user", None, "disabled")
    assert gone.email == f"deleted-{user.id}@deleted.invalid"
    assert db.get(Lead, lead.id).assigned_to_id is None
    assert db.query(RefreshToken).filter(RefreshToken.user_id == user.id).count() == 0
    assert db.query(RefreshToken).filter(RefreshToken.user_id == other.id).count() == 1
    assert client.get("/api/auth/me").status_code in (401, 403)


def test_a_wrong_password_deletes_nothing(db, client, company):
    user = create_active_user(db, email="rep@del.com", role="sales", company_id=company.id)
    login_user(client, "rep@del.com")

    assert _delete(client, "nope").status_code == 400
    db.expire_all()
    assert db.get(User, user.id).email == "rep@del.com"


def test_the_last_admin_must_hand_over_first(db, client, company):
    admin = create_active_user(db, email="admin@del.com", role="admin", company_id=company.id)
    create_active_user(db, email="rep@del.com", role="sales", company_id=company.id)
    login_user(client, "admin@del.com")

    resp = _delete(client)

    assert resp.status_code == 400
    assert "admin" in resp.json()["detail"]
    create_active_user(db, email="admin2@del.com", role="admin", company_id=company.id)
    assert _delete(client).status_code == 200
    db.expire_all()
    assert db.get(User, admin.id).status.value == "disabled"
