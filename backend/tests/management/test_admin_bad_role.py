"""Roles and statuses outside the allowed set are refused, and rows that already hold one do not break the lists."""

from sqlalchemy import text

from app.models.core.invite import Invite
from app.models.core.team import Team
from app.models.core.team_membership import TeamMembership
from app.models.core.user import User
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company

INVITE = {"email": "x@role.com", "full_name": "X", "phone": "9999999999"}


def _setup(db, client):
    company = create_company(db, name="Role Co", company_code="ROL")
    create_active_user(db, email="admin@role.com", role="admin", company_id=company.id)
    rep = create_active_user(db, email="rep@role.com", role="sales", company_id=company.id)
    team = Team(company_id=company.id, name="North")
    db.add(team)
    db.flush()
    db.add(TeamMembership(company_id=company.id, team_id=team.id, user_id=rep.id))
    db.commit()
    login_user(client, "admin@role.com")
    return company, rep


def _spoil(db, user, **columns):
    for column, value in columns.items():
        db.execute(text(f"UPDATE users SET {column} = :v WHERE id = :id"), {"v": value, "id": user.id})
    db.commit()
    db.expire_all()


def test_an_unknown_role_is_refused_on_update_and_invite(db, client):
    _, rep = _setup(db, client)

    for role in ("superuser", "", "platform"):
        assert client.put(f"/api/admin/users/{rep.id}", json={"role": role}).status_code == 422, role
        assert client.post("/api/admin/invites", json={**INVITE, "role": role}).status_code == 422, role

    db.expire_all()
    assert db.get(User, rep.id).role.value == "sales"
    assert db.query(Invite).count() == 0
    assert client.put(f"/api/admin/users/{rep.id}", json={"role": "Manager"}).status_code == 200
    db.expire_all()
    assert db.get(User, rep.id).role.value == "manager"
    assert client.post("/api/admin/invites", json={**INVITE, "role": "purchase"}).status_code == 200


def test_lists_survive_a_row_with_a_bad_role_and_it_can_be_repaired(db, client):
    _, rep = _setup(db, client)
    rep_id = rep.id
    _spoil(db, rep, role="superuser")

    for path in ("/api/admin/users", "/api/admin/hierarchy", "/api/admin/teams",
                 f"/api/admin/users/{rep_id}", "/api/md/teams", "/api/md/employee-lookup",
                 f"/api/md/employee-lookup/{rep_id}"):
        resp = client.get(path)
        assert resp.status_code == 200, f"{path}: {resp.text}"

    assert client.put(f"/api/admin/users/{rep_id}", json={"role": "sales"}).status_code == 200
    db.expire_all()
    assert db.get(User, rep_id).role.value == "sales"


def test_a_user_with_a_bad_role_or_status_cannot_sign_in(db, client):
    _, rep = _setup(db, client)
    session = client.post("/api/auth/login", data={"username": "rep@role.com", "password": "pw"})
    token = session.json()["access_token"]

    for column, value in (("role", "superuser"), ("status", "retired")):
        _spoil(db, rep, **{column: value})
        me = client.get("/api/auth/me", headers={"Authorization": f"Bearer {token}"})
        login = client.post("/api/auth/login", data={"username": "rep@role.com", "password": "pw"})
        assert (me.status_code, login.status_code) == (403, 403), f"{column}: {me.text} {login.text}"
        _spoil(db, rep, role="sales", status="active")


def test_a_user_with_a_bad_role_can_be_deleted(db, client):
    _, rep = _setup(db, client)
    _spoil(db, rep, role="superuser")

    resp = client.delete(f"/api/admin/users/{rep.id}")

    assert resp.status_code == 200, resp.text


def test_an_invite_that_already_holds_a_bad_role_cannot_be_accepted(db, client):
    _, _ = _setup(db, client)
    assert client.post("/api/admin/invites", json={**INVITE, "role": "sales"}).status_code == 200
    invite = db.query(Invite).one()
    invite.role = "superuser"
    db.commit()

    resp = client.post(f"/api/auth/accept-invite/{invite.token}", json={"password": "long-enough"})

    assert resp.status_code == 400, resp.text
    assert db.query(User).filter(User.email == INVITE["email"]).count() == 0
