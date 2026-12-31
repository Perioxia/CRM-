from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


def test_pending_users_are_listed_for_their_own_company_only(db, client):
    company = create_company(db, name="Own Co", company_code="OWN", status="active")
    other = create_company(db, name="Other Co", company_code="OTH", status="active")
    create_active_user(db, email="admin@own.com", role="admin", company_id=company.id)
    for email, company_id in (("new@own.com", company.id), ("new@other.com", other.id)):
        pending = create_active_user(db, email=email, role="sales", company_id=company_id)
        pending.status = "pending"
    db.commit()
    login_user(client, "admin@own.com")

    resp = client.get("/api/admin/approvals")

    assert resp.status_code == 200, resp.text
    [item] = resp.json()["approvals"]
    assert item["email"] == "new@own.com"
    assert item["role"] == "sales"
    assert item["requested_at"]
