from app.models.core.team import Team
from app.models.hr.transfer_request import TeamTransferRequest
from app.routers.ai import company_assistant as ai_router
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


def _setup(db, client, monkeypatch, status):
    company = create_company(db, name="Ai Co", company_code="AIT", status="active")
    admin = create_active_user(db, email="admin@ait.com", role="admin", company_id=company.id)
    rep = create_active_user(db, email="rep@ait.com", role="sales", company_id=company.id)
    doomed = Team(company_id=company.id, name="Doomed")
    db.add(doomed)
    db.flush()
    db.add(TeamTransferRequest(
        company_id=company.id, user_id=rep.id, requested_by_id=admin.id,
        target_team_id=doomed.id, status=status,
    ))
    db.commit()
    team_id = doomed.id

    async def plan(_prompt, _params=None):
        return {"say": "delete", "actions": [{"action": "delete_team", "params": {"team_id": team_id}}]}

    monkeypatch.setattr(ai_router, "_ai_plan", plan)
    login_user(client, "admin@ait.com")
    return team_id


def _ask(client):
    resp = client.post("/api/ai/company-assistant", json={"message": "delete that team"})
    assert resp.status_code == 200, resp.text
    [action] = resp.json()["executed_actions"]
    return action["result"]


def test_the_assistant_deletes_a_team_named_by_a_decided_transfer(db, client, monkeypatch):
    team_id = _setup(db, client, monkeypatch, "rejected")

    result = _ask(client)

    assert result["name"] == "Doomed", result
    db.expire_all()
    assert db.get(Team, team_id) is None
    assert db.query(TeamTransferRequest).count() == 0


def test_the_assistant_explains_why_a_pending_transfer_blocks_it(db, client, monkeypatch):
    team_id = _setup(db, client, monkeypatch, "pending")

    result = _ask(client)

    assert "transfer request" in str(result), result
    db.expire_all()
    assert db.get(Team, team_id) is not None
