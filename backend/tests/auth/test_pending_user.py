"""A user set to Pending is waiting for approval and cannot use the CRM."""

from app.models.core.user import User
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


def _setup(db):
    company = create_company(db, name="Wait Co", company_code="WAI")
    admin = create_active_user(db, email="admin@wait.com", role="admin", company_id=company.id)
    buyer = create_active_user(db, email="buyer@wait.com", role="purchase", company_id=company.id)
    return company, admin, buyer


def _login(client, email):
    return client.post("/api/auth/login", data={"username": email, "password": "pw"})


def test_pending_ends_the_session_and_blocks_sign_in(db, client):
    _, _, buyer = _setup(db)
    session = _login(client, "buyer@wait.com").json()
    auth = {"Authorization": f"Bearer {session['access_token']}"}
    assert client.get("/api/purchase/invoices", headers=auth).status_code == 200

    login_user(client, "admin@wait.com")
    assert client.put(f"/api/admin/users/{buyer.id}", json={"status": "pending"}).status_code == 200
    client.cookies.clear()

    invoices = client.get("/api/purchase/invoices", headers=auth)
    refreshed = client.post("/api/auth/refresh", json={"refresh_token": session["refresh_token"]})
    login = _login(client, "buyer@wait.com")
    assert invoices.status_code == 403, invoices.text
    assert "approval" in invoices.json()["detail"]
    assert refreshed.status_code == 401, refreshed.text
    assert login.status_code == 403, login.text


def test_approval_lets_them_back_in(db, client):
    _, _, buyer = _setup(db)
    login_user(client, "admin@wait.com")
    client.put(f"/api/admin/users/{buyer.id}", json={"status": "pending"})
    assert client.post(f"/api/admin/approvals/{buyer.id}/approve").status_code == 200

    assert _login(client, "buyer@wait.com").status_code == 200


def test_a_founder_left_pending_in_an_approved_company_is_not_locked_out(db, client):
    _, admin, _ = _setup(db)
    admin.status = "pending"
    db.commit()

    assert _login(client, "admin@wait.com").status_code == 200


def test_activating_a_company_through_its_status_activates_the_founder(db, client):
    create_active_user(db, email="root@platform.com", role="admin", company_id=None)
    company = create_company(db, name="New Co", company_code="NEW", status="pending")
    founder = create_active_user(db, email="founder@new.com", role="admin", company_id=company.id)
    founder.status = "pending"
    db.commit()
    token = client.post(
        "/api/platform/auth/login", data={"username": "root@platform.com", "password": "pw"}
    ).json()["access_token"]

    resp = client.patch(
        f"/api/platform/companies/{company.id}/status?new_status=active",
        headers={"Authorization": f"Bearer {token}"},
    )

    assert resp.status_code == 200, resp.text
    db.expire_all()
    assert db.get(User, founder.id).status.value == "active"
