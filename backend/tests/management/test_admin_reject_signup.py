from app.models.core.user import User
from app.models.sales.audit import AuditLog
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


def test_rejecting_a_pending_user_who_has_signed_in(db, client):
    company = create_company(db, name="Rej Co", company_code="REJ", status="active")
    admin = create_active_user(db, email="admin@rej.com", role="admin", company_id=company.id)
    rep = create_active_user(db, email="rep@rej.com", role="sales", company_id=company.id)
    rep.status = "pending"
    db.commit()
    login_user(client, "rep@rej.com")
    login_user(client, "admin@rej.com")

    resp = client.post(f"/api/admin/approvals/{rep.id}/reject", json={"reason": "Not ours"})

    assert resp.status_code == 200, resp.text
    db.expire_all()
    assert db.get(User, rep.id).email == f"deleted-{rep.id}@deleted.invalid"
    assert client.get("/api/admin/approvals").json()["total"] == 0
    assert [u["user_id"] for u in client.get("/api/admin/users").json()["users"]] == [admin.id]
    log = db.query(AuditLog).filter(AuditLog.action == "user_rejected").one()
    assert "Not ours" in log.after_value
