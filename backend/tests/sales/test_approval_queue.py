"""What MD and admin see in the approval queue, and where its notifications take them."""
from app.models.core.company_settings import CompanySettings
from app.models.core.user import User


def test_the_pending_queue_says_who_each_item_is_for(api, db, org):
    from tests.helpers.factories import create_client

    row = db.query(CompanySettings).filter(CompanySettings.company_id == org.company.id).first()
    row.deal_approval_amount_threshold = 50000
    row.discount_approval_percent_threshold = 5
    db.commit()
    customer = create_client(db, company_id=org.company.id, name="Buyer Ltd",
                             assigned_to_id=org.owner.id, team_id=org.alpha.id)
    product = api.call("md", "POST", "/api/products", json={"name": "Tile", "unit_price": "1000", "tax_rate": 18}).json()
    api.call("owner", "POST", "/api/deals", json={"title": "Big", "amount": "75000", "client_id": customer.id})
    quote = api.call("owner", "POST", "/api/quotes", json={
        "client_id": customer.id, "project": "Roof",
        "items": [{"product_id": product["id"], "quantity": 1, "unit_price": "800", "description": "Tile"}],
    })
    assert quote.json()["approval_status"] == "pending", quote.text

    body = api.call("md", "GET", "/api/approvals/pending").json()
    assert body["quotes"][0]["deal_id"] is None
    assert body["quotes"][0]["client_name"] == "Buyer Ltd"
    assert body["quotes"][0]["project"] == "Roof"
    assert body["deals"][0]["client_name"] == "Buyer Ltd"
    assert api.call("owner", "GET", "/api/approvals/pending").status_code == 403


def test_approval_notifications_link_to_each_approvers_own_screen(api, db, org):
    from app.models.sales.notification import Notification

    admin = User(
        email="boss@acc.test", full_name="boss", hashed_password="unused", role="admin",
        company_id=org.company.id, status="active", is_active=True,
    )
    db.add(admin)
    row = db.query(CompanySettings).filter(CompanySettings.company_id == org.company.id).first()
    row.deal_approval_amount_threshold = 50000
    db.commit()
    api.call("owner", "POST", "/api/deals", json={"title": "Big", "amount": "75000"})
    links = {n.user_id: n.link for n in db.query(Notification).filter(Notification.title.like("Approval needed%"))}
    assert links == {org.md.id: "/md/approvals?tab=deals", admin.id: "/admin/approvals?tab=deals"}
