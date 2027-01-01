from app.models.core.team import Team
from app.models.core.team_membership import TeamMembership
from app.models.core.user import User
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


def _setup(db, client):
    company = create_company(db, name="Edit Co", company_code="EDT", status="active")
    create_active_user(db, email="admin@ed.com", role="admin", company_id=company.id)
    rep = create_active_user(db, email="rep@ed.com", role="sales", company_id=company.id)
    team = Team(company_id=company.id, name="North")
    db.add(team)
    db.commit()
    login_user(client, "admin@ed.com")
    return company, rep, team


def _teams_of(db, user_id):
    db.expire_all()
    return [m.team_id for m in db.query(TeamMembership).filter(TeamMembership.user_id == user_id)]


def _put(client, user, **body):
    return client.put(f"/api/admin/users/{user.id}", json=body)


def test_a_user_without_a_team_can_be_edited_without_sending_one(db, client):
    _, rep, _ = _setup(db, client)

    resp = _put(client, rep, role="purchase")

    assert resp.status_code == 200, resp.text
    db.expire_all()
    assert (db.get(User, rep.id).role.value, db.get(User, rep.id).team_id) == ("purchase", None)


def test_choosing_a_primary_team_joins_it(db, client):
    _, rep, team = _setup(db, client)

    assert _put(client, rep, team_id=team.id).status_code == 200
    assert _put(client, rep, team_id=team.id).status_code == 200

    assert _teams_of(db, rep.id) == [team.id]
    assert db.get(User, rep.id).team_id == team.id


def test_clearing_the_primary_team_keeps_memberships(db, client):
    _, rep, team = _setup(db, client)
    _put(client, rep, team_id=team.id)

    assert _put(client, rep, team_id=0).status_code == 200

    assert _teams_of(db, rep.id) == [team.id]
    assert db.get(User, rep.id).team_id is None


def test_a_manager_cannot_be_moved_into_a_team_that_has_one(db, client):
    company, _, team = _setup(db, client)
    first = create_active_user(db, email="m1@ed.com", role="manager", company_id=company.id)
    second = create_active_user(db, email="m2@ed.com", role="manager", company_id=company.id)
    assert _put(client, first, team_id=team.id).status_code == 200

    resp = _put(client, second, team_id=team.id)

    assert resp.status_code == 400, resp.text
    assert "manager" in resp.json()["detail"]
    assert _teams_of(db, second.id) == []
    assert _put(client, first, team_id=team.id).status_code == 200


def test_status_keeps_is_active_in_step(db, client):
    _, rep, _ = _setup(db, client)

    for status, active in (("disabled", False), ("Active", True), ("disabled", False), ("pending", True)):
        resp = _put(client, rep, status=status)
        assert resp.status_code == 200, resp.text
        db.expire_all()
        user = db.get(User, rep.id)
        assert (user.status.value, user.is_active) == (status.lower(), active)


def test_an_unknown_status_is_refused(db, client):
    _, rep, _ = _setup(db, client)

    assert _put(client, rep, status="retired").status_code == 400
    db.expire_all()
    assert db.get(User, rep.id).status.value == "active"
