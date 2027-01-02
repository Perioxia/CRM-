"""An admin can swap or clear a team's manager in one step."""

from app.models.core.team import Team
from app.models.core.team_membership import TeamMembership
from app.models.core.user import User
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


def _setup(db, client):
    company = create_company(db, name="Boss Co", company_code="BOS")
    create_active_user(db, email="admin@boss.com", role="admin", company_id=company.id)
    old = create_active_user(db, email="old@boss.com", role="manager", company_id=company.id)
    new = create_active_user(db, email="new@boss.com", role="manager", company_id=company.id)
    rep = create_active_user(db, email="rep@boss.com", role="sales", company_id=company.id)
    team = Team(company_id=company.id, name="North")
    db.add(team)
    db.flush()
    for user in (old, rep):
        db.add(TeamMembership(company_id=company.id, team_id=team.id, user_id=user.id))
        user.team_id = team.id
    rep.manager_id = old.id
    db.commit()
    login_user(client, "admin@boss.com")
    return company, team, old, new, rep


def _members(db, team_id):
    db.expire_all()
    return sorted(m.user_id for m in db.query(TeamMembership).filter(TeamMembership.team_id == team_id))


def test_the_manager_is_replaced(db, client):
    _, team, old, new, rep = _setup(db, client)

    resp = client.put(f"/api/admin/teams/{team.id}", json={"manager_id": new.id})

    assert resp.status_code == 200, resp.text
    assert _members(db, team.id) == sorted([new.id, rep.id])
    assert db.get(User, old.id).team_id is None
    assert db.get(User, new.id).team_id == team.id
    assert db.get(User, rep.id).manager_id == new.id
    assert client.get(f"/api/admin/teams/{team.id}").json()["manager"]["id"] == new.id


def test_the_manager_is_cleared(db, client):
    _, team, _, _, rep = _setup(db, client)

    resp = client.put(f"/api/admin/teams/{team.id}", json={"manager_id": None})

    assert resp.status_code == 200, resp.text
    assert _members(db, team.id) == [rep.id]
    assert db.get(User, rep.id).manager_id is None


def test_renaming_leaves_the_manager_alone(db, client):
    _, team, old, _, rep = _setup(db, client)

    assert client.put(f"/api/admin/teams/{team.id}", json={"name": "South"}).status_code == 200

    assert _members(db, team.id) == sorted([old.id, rep.id])


def test_only_a_manager_of_the_same_company_can_be_chosen(db, client):
    company, team, old, _, rep = _setup(db, client)
    other = create_company(db, name="Other", company_code="OTR")
    stranger = create_active_user(db, email="m@other.com", role="manager", company_id=other.id)

    assert client.put(f"/api/admin/teams/{team.id}", json={"manager_id": rep.id}).status_code == 400
    assert client.put(f"/api/admin/teams/{team.id}", json={"manager_id": stranger.id}).status_code == 404
    assert _members(db, team.id) == sorted([old.id, rep.id])


def test_another_companys_admin_cannot_change_the_manager(db, client):
    _, team, old, new, rep = _setup(db, client)
    other = create_company(db, name="Other", company_code="OTR")
    create_active_user(db, email="admin@other.com", role="admin", company_id=other.id)
    login_user(client, "admin@other.com")

    assert client.put(f"/api/admin/teams/{team.id}", json={"manager_id": None}).status_code == 404
    assert _members(db, team.id) == sorted([old.id, rep.id])
