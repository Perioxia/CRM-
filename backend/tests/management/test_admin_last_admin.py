"""A company is never left without an active admin."""

from app.models.core.invite import Invite, InviteStatus
from app.models.core.user import User
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


def _setup(db, client):
    company = create_company(db, name="Admin Co", company_code="ADM")
    admin = create_active_user(db, email="admin@last.com", role="admin", company_id=company.id)
    rep = create_active_user(db, email="rep@last.com", role="sales", company_id=company.id)
    login_user(client, "admin@last.com")
    return company, admin, rep


def _state(db, user_id):
    db.expire_all()
    user = db.get(User, user_id)
    return user.role.value, user.status.value, user.is_active


def test_the_only_admin_cannot_change_their_role_or_status(db, client):
    _, admin, _ = _setup(db, client)

    for body in ({"role": "md"}, {"status": "disabled"}, {"status": "pending"}):
        resp = client.put(f"/api/admin/users/{admin.id}", json=body)
        assert resp.status_code == 400, f"{body}: {resp.text}"
        assert "admin" in resp.json()["detail"].lower()
        assert _state(db, admin.id) == ("admin", "active", True)

    assert client.post(f"/api/admin/users/{admin.id}/disable").status_code == 400
    assert _state(db, admin.id) == ("admin", "active", True)


def test_saving_the_only_admin_unchanged_is_allowed(db, client):
    _, admin, _ = _setup(db, client)

    resp = client.put(f"/api/admin/users/{admin.id}", json={"role": "admin", "status": "active"})

    assert resp.status_code == 200, resp.text


def test_a_disabled_second_admin_does_not_count(db, client):
    company, admin, _ = _setup(db, client)
    other = create_active_user(db, email="old@last.com", role="admin", company_id=company.id)
    assert client.post(f"/api/admin/users/{other.id}/disable").status_code == 200

    assert client.put(f"/api/admin/users/{admin.id}", json={"role": "md"}).status_code == 400


def test_an_admin_can_step_down_once_there_is_another(db, client):
    company, admin, rep = _setup(db, client)
    assert client.put(f"/api/admin/users/{rep.id}", json={"role": "admin"}).status_code == 200

    resp = client.put(f"/api/admin/users/{admin.id}", json={"role": "md"})

    assert resp.status_code == 200, resp.text
    assert _state(db, admin.id)[0] == "md"


def test_another_companys_admin_does_not_count(db, client):
    _, admin, _ = _setup(db, client)
    other = create_company(db, name="Other Co", company_code="OTH")
    create_active_user(db, email="admin@other.com", role="admin", company_id=other.id)

    assert client.put(f"/api/admin/users/{admin.id}", json={"role": "md"}).status_code == 400


def test_the_admin_cannot_delete_themselves_while_other_accounts_remain(db, client):
    _, admin, rep = _setup(db, client)
    assert client.post(f"/api/admin/users/{rep.id}/disable").status_code == 200

    by_admin_screen = client.delete(f"/api/admin/users/{admin.id}?force=true")
    by_own_account = client.post("/api/auth/delete-account", json={"password": "pw"})

    assert by_admin_screen.status_code == 400, by_admin_screen.text
    assert by_own_account.status_code == 400, by_own_account.text
    assert _state(db, admin.id) == ("admin", "active", True)


def test_the_last_account_of_a_company_can_be_deleted_and_its_invites_die(db, client):
    company, admin, rep = _setup(db, client)
    assert client.delete(f"/api/admin/users/{rep.id}").status_code == 200
    invite = client.post(
        "/api/admin/invites",
        json={"email": "new@last.com", "full_name": "New", "phone": "9999999999", "role": "sales"},
    )
    assert invite.status_code == 200, invite.text

    resp = client.post("/api/auth/delete-account", json={"password": "pw"})

    assert resp.status_code == 200, resp.text
    db.expire_all()
    assert db.query(Invite).filter(Invite.company_id == company.id).one().status == InviteStatus.CANCELLED
