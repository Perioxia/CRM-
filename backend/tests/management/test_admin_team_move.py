"""Moving someone to another team takes them out of the one they came from."""

from app.models.core.team import Team
from app.models.core.team_membership import TeamMembership
from app.models.core.user import User
from app.models.hr.transfer_request import TeamTransferRequest
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


def _setup(db, client):
    company = create_company(db, name="Move Co", company_code="MOV")
    create_active_user(db, email="admin@move.com", role="admin", company_id=company.id)
    rep = create_active_user(db, email="rep@move.com", role="sales", company_id=company.id)
    teams = [Team(company_id=company.id, name=name) for name in ("Alpha", "Beta", "Gamma")]
    db.add_all(teams)
    db.commit()
    login_user(client, "admin@move.com")
    return company, rep, teams


def _join(db, user, *teams, primary=None):
    for team in teams:
        db.add(TeamMembership(company_id=user.company_id, team_id=team.id, user_id=user.id))
    user.team_id = (primary or teams[0]).id
    db.commit()


def _teams(db, user_id):
    db.expire_all()
    rows = db.query(TeamMembership).filter(TeamMembership.user_id == user_id)
    return sorted(m.team_id for m in rows), db.get(User, user_id).team_id


def test_changing_the_team_moves_and_keeps_other_memberships(db, client):
    _, rep, (alpha, beta, gamma) = _setup(db, client)
    _join(db, rep, alpha, gamma)

    assert client.put(f"/api/admin/users/{rep.id}", json={"team_id": beta.id}).status_code == 200

    assert _teams(db, rep.id) == (sorted([beta.id, gamma.id]), beta.id)


def test_no_team_leaves_every_team(db, client):
    _, rep, (alpha, _, gamma) = _setup(db, client)
    _join(db, rep, alpha, gamma)

    assert client.put(f"/api/admin/users/{rep.id}", json={"team_id": 0}).status_code == 200

    assert _teams(db, rep.id) == ([], None)


def test_sending_the_same_team_changes_nothing(db, client):
    _, rep, (alpha, _, gamma) = _setup(db, client)
    _join(db, rep, alpha, gamma)

    resp = client.put(f"/api/admin/users/{rep.id}", json={"team_id": alpha.id, "status": "active"})

    assert resp.status_code == 200, resp.text
    assert _teams(db, rep.id) == (sorted([alpha.id, gamma.id]), alpha.id)


def test_a_move_can_name_the_team_being_left(db, client):
    _, rep, (alpha, beta, gamma) = _setup(db, client)
    _join(db, rep, alpha, gamma)

    resp = client.put(f"/api/admin/users/{rep.id}", json={"team_id": beta.id, "from_team_id": gamma.id})

    assert resp.status_code == 200, resp.text
    assert _teams(db, rep.id) == (sorted([alpha.id, beta.id]), beta.id)


def test_a_moved_person_reports_to_the_new_teams_manager(db, client):
    company, rep, (alpha, beta, _) = _setup(db, client)
    old = create_active_user(db, email="old@move.com", role="manager", company_id=company.id)
    new = create_active_user(db, email="new@move.com", role="manager", company_id=company.id)
    _join(db, old, alpha)
    _join(db, new, beta)
    _join(db, rep, alpha)
    rep.manager_id = old.id
    db.commit()

    assert client.put(f"/api/admin/users/{rep.id}", json={"team_id": beta.id}).status_code == 200

    db.expire_all()
    assert db.get(User, rep.id).manager_id == new.id


def test_a_manager_can_move_out_of_their_team(db, client):
    company, _, (alpha, beta, _) = _setup(db, client)
    boss = create_active_user(db, email="boss@move.com", role="manager", company_id=company.id)
    _join(db, boss, alpha)

    assert client.put(f"/api/admin/users/{boss.id}", json={"team_id": beta.id}).status_code == 200
    assert _teams(db, boss.id) == ([beta.id], beta.id)


def test_an_approved_transfer_leaves_the_old_team(db, client):
    company, rep, (alpha, beta, _) = _setup(db, client)
    _join(db, rep, beta)
    request = TeamTransferRequest(
        company_id=company.id, user_id=rep.id, requested_by_id=rep.id,
        current_team_id=beta.id, target_team_id=alpha.id,
    )
    db.add(request)
    db.commit()

    resp = client.post(
        f"/api/admin/transfer-requests/{request.id}/approve", json={"status": "approved"}
    )

    assert resp.status_code == 200, resp.text
    assert _teams(db, rep.id) == ([alpha.id], alpha.id)


def test_removing_the_primary_team_does_not_leave_it_as_primary(db, client):
    _, rep, (alpha, _, gamma) = _setup(db, client)
    _join(db, rep, alpha, gamma, primary=gamma)

    assert client.delete(f"/api/admin/teams/{gamma.id}/members/{rep.id}").status_code == 200
    assert _teams(db, rep.id) == ([alpha.id], alpha.id)
    assert client.delete(f"/api/admin/teams/{alpha.id}/members/{rep.id}").status_code == 200
    assert _teams(db, rep.id) == ([], None)
