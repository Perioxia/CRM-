import json
from datetime import datetime

from app.models.core.invite import Invite
from app.models.core.team import Team
from app.models.hr.transfer_request import TeamTransferRequest
from app.models.sales.audit import AuditLog
from app.models.sales.deal import Deal
from app.models.sales.lead_form import LeadForm
from app.models.sales.territory import Territory
from app.services.sales.pipeline_seed import ensure_default_pipeline
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


def _setup(db, client):
    company = create_company(db, name="Team Co", company_code="TMC", status="active")
    admin = create_active_user(db, email="admin@tm.com", role="admin", company_id=company.id)
    rep = create_active_user(db, email="rep@tm.com", role="sales", company_id=company.id)
    doomed = Team(company_id=company.id, name="Doomed")
    other = Team(company_id=company.id, name="Other")
    db.add_all([doomed, other])
    db.commit()
    login_user(client, "admin@tm.com")
    return company, admin, rep, doomed, other


def _transfer(company, admin, rep, source, target, status):
    return TeamTransferRequest(
        company_id=company.id, user_id=rep.id, requested_by_id=admin.id,
        current_team_id=source.id, target_team_id=target.id, status=status,
    )


def test_a_pending_transfer_into_the_team_blocks_deletion(db, client):
    company, admin, rep, doomed, other = _setup(db, client)
    pending = _transfer(company, admin, rep, other, doomed, "pending")
    db.add(pending)
    db.commit()

    resp = client.delete(f"/api/admin/teams/{doomed.id}")

    assert resp.status_code == 409, resp.text
    assert "transfer request" in resp.json()["detail"]
    db.expire_all()
    assert db.get(Team, doomed.id) is not None
    assert db.get(TeamTransferRequest, pending.id) is not None


def test_a_team_named_by_other_transfer_requests_is_deleted(db, client):
    company, admin, rep, doomed, other = _setup(db, client)
    leaving = _transfer(company, admin, rep, doomed, other, "pending")
    finished = _transfer(company, admin, rep, other, doomed, "approved")
    db.add_all([leaving, finished])
    db.commit()
    doomed_id, leaving_id, finished_id = doomed.id, leaving.id, finished.id

    resp = client.delete(f"/api/admin/teams/{doomed_id}")

    assert resp.status_code == 200, resp.text
    db.expire_all()
    assert db.get(Team, doomed_id) is None
    assert db.get(TeamTransferRequest, leaving_id).current_team_id is None
    assert db.get(TeamTransferRequest, finished_id) is None
    log = db.query(AuditLog).filter(AuditLog.action == "team_deleted").one()
    [removed] = json.loads(log.before_value)["removed_transfer_requests"]
    assert (removed["id"], removed["user_id"], removed["status"]) == (finished_id, rep.id, "approved")
    [listed] = client.get("/api/admin/transfer-requests").json()["requests"]
    assert (listed["target_user"]["full_name"], listed["target_user"]["role"]) == ("Rep", "sales")


def test_a_team_named_by_deals_invites_and_lead_forms_is_deleted(db, client):
    company, _, _, doomed, _ = _setup(db, client)
    pipeline = ensure_default_pipeline(db, company.id)
    deal = Deal(
        company_id=company.id, title="Big", amount=10, team_id=doomed.id,
        pipeline_id=pipeline.id, stage_id=pipeline.stages[0].id,
    )
    invite = Invite(
        company_id=company.id, email="new@tm.com", full_name="New", role="sales",
        phone="1", token="tok", team_id=doomed.id,
        expires_at=datetime(2030, 1, 1),
    )
    form = LeadForm(company_id=company.id, name="Web", slug="tm-web", default_team_id=doomed.id)
    db.add_all([deal, invite, form])
    db.commit()

    resp = client.delete(f"/api/admin/teams/{doomed.id}")

    assert resp.status_code == 200, resp.text
    db.expire_all()
    assert db.get(Deal, deal.id).team_id is None
    assert db.get(Invite, invite.id).team_id is None
    assert db.get(LeadForm, form.id).default_team_id is None


def test_a_territory_blocks_deletion(db, client):
    company, _, _, doomed, other = _setup(db, client)
    territory = Territory(company_id=company.id, name="West", team_id=doomed.id)
    db.add(territory)
    db.commit()

    resp = client.delete(f"/api/admin/teams/{doomed.id}")

    assert resp.status_code == 409, resp.text
    assert "territor" in resp.json()["detail"]
    assert client.delete(f"/api/admin/teams/{other.id}").status_code == 200
