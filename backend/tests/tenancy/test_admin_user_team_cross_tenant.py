from app.models.core.team import Team
from app.models.core.team_membership import TeamMembership
from app.models.core.user import User
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


def test_a_user_cannot_be_put_in_another_companys_team(db, client):
    mine = create_company(db, name="Mine", company_code="MIN", status="active")
    theirs = create_company(db, name="Theirs", company_code="THR", status="active")
    create_active_user(db, email="admin@mine.com", role="admin", company_id=mine.id)
    rep = create_active_user(db, email="rep@mine.com", role="sales", company_id=mine.id)
    own_team = Team(company_id=mine.id, name="Own")
    foreign_team = Team(company_id=theirs.id, name="Foreign")
    db.add_all([own_team, foreign_team])
    db.commit()
    login_user(client, "admin@mine.com")

    denied = client.put(f"/api/admin/users/{rep.id}", json={"team_id": foreign_team.id})
    allowed = client.put(f"/api/admin/users/{rep.id}", json={"team_id": own_team.id})

    assert denied.status_code == 404, denied.text
    assert allowed.status_code == 200, allowed.text
    db.expire_all()
    assert db.get(User, rep.id).team_id == own_team.id
    assert [m.team_id for m in db.query(TeamMembership)] == [own_team.id]
