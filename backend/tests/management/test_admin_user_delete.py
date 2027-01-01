from app.models.core.user import User
from app.models.hr.transfer_request import TeamTransferRequest
from app.models.core.team import Team
from app.models.sales.audit import AuditLog
from app.models.sales.lead import Lead
from app.models.sales.note import Note
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


def _setup(db):
    company = create_company(db, name="Del Co", company_code="DEL", status="active")
    admin = create_active_user(db, email="admin@del.com", role="admin", company_id=company.id)
    rep = create_active_user(db, email="rep@del.com", role="sales", company_id=company.id, phone="999")
    return company, admin, rep


def test_a_user_with_history_is_deleted_and_the_history_stays(db, client):
    company, admin, rep = _setup(db)
    report = create_active_user(
        db, email="junior@del.com", role="sales", company_id=company.id, manager_id=rep.id
    )
    team = Team(company_id=company.id, name="North")
    db.add(team)
    db.flush()
    lead = Lead(company_id=company.id, name="Kept lead", created_by_id=rep.id)
    db.add(lead)
    db.flush()
    note = Note(company_id=company.id, lead_id=lead.id, content="Called them", created_by_id=rep.id)
    transfer = TeamTransferRequest(
        company_id=company.id, user_id=rep.id, requested_by_id=admin.id, target_team_id=team.id
    )
    db.add_all([note, transfer])
    db.commit()
    login_user(client, "rep@del.com")
    login_user(client, "admin@del.com")

    resp = client.delete(f"/api/admin/users/{rep.id}")

    assert resp.status_code == 200, resp.text
    db.expire_all()
    gone = db.get(User, rep.id)
    assert (gone.full_name, gone.phone, gone.is_active) == ("Deleted user", None, False)
    assert gone.email == f"deleted-{rep.id}@deleted.invalid"
    assert db.get(Note, note.id).created_by_id == rep.id
    assert db.get(Lead, lead.id).created_by_id == rep.id
    assert db.get(User, report.id).manager_id is None
    assert db.get(TeamTransferRequest, transfer.id).status.value == "rejected"
    log = db.query(AuditLog).filter(AuditLog.action == "user_deleted").one()
    assert (log.admin_id, log.entity_id) == (admin.id, str(rep.id))
    assert "rep@del.com" not in (log.before_value or "")


def test_a_deleted_user_is_gone_from_the_admin_screens(db, client):
    _, admin, rep = _setup(db)
    login_user(client, "admin@del.com")
    assert client.delete(f"/api/admin/users/{rep.id}").status_code == 200

    listed = client.get("/api/admin/users").json()
    assert [u["user_id"] for u in listed["users"]] == [admin.id]
    assert listed["total"] == 1
    staff = client.get("/api/admin/dashboard/stats").json()["stats"][0]
    assert staff["value"] == "1"
    assert client.get(f"/api/admin/users/{rep.id}").status_code == 404
    assert client.post(f"/api/admin/users/{rep.id}/activate").status_code == 404
    assert client.put(f"/api/admin/users/{rep.id}", json={"status": "active"}).status_code == 404
    assert client.delete(f"/api/admin/users/{rep.id}").status_code == 404


def test_the_only_admin_cannot_delete_themselves(db, client):
    _, admin, _ = _setup(db)
    login_user(client, "admin@del.com")

    resp = client.delete(f"/api/admin/users/{admin.id}")

    assert resp.status_code == 400, resp.text
    assert "admin" in resp.json()["detail"]
    db.expire_all()
    assert db.get(User, admin.id).email == "admin@del.com"
