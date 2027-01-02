"""A payment link is made only by someone who may open the invoice, and only while money is due."""
import pytest

from app.models.core.enums import InvoiceStatus
from app.models.core.team import Team
from app.models.core.team_membership import TeamMembership
from app.models.finance.invoice import Invoice
from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_client, create_company


@pytest.fixture(autouse=True)
def _reset_auth_rate_limit():
    auth_limiter._buckets.clear()
    yield


@pytest.fixture
def shop(db):
    company = create_company(db, name="Link Co", company_code="LNK")
    teams = [Team(company_id=company.id, name=name) for name in ("North", "South")]
    db.add_all(teams)
    db.commit()
    users, ids = {}, {}
    for key, role, team in (("rep", "sales", 0), ("other_rep", "sales", 0), ("manager", "manager", 0),
                            ("other_manager", "manager", 1), ("purchase", "purchase", None),
                            ("md", "md", None), ("admin", "admin", None)):
        user = create_active_user(db, email=f"{key}@lnk.co", role=role, company_id=company.id)
        if team is not None:
            db.add(TeamMembership(company_id=company.id, team_id=teams[team].id, user_id=user.id))
        ids[key] = user.id
        users[key] = (user.email, teams[team].id if team is not None else None)
    customer = create_client(db, company_id=company.id, name="Customer")
    invoice = Invoice(company_id=company.id, invoice_number="INV-L1", client_id=customer.id,
                      total=118, status=InvoiceStatus.PENDING, created_by_id=ids["rep"])
    db.add(invoice)
    db.commit()
    return {"invoice_id": invoice.id, "users": users}


def _link(client, shop, who):
    address, team_id = shop["users"][who]
    client.headers.pop("Authorization", None)
    client.headers.pop("X-Team-Id", None)
    login_user(client, address)
    if team_id is not None:
        client.headers["X-Team-Id"] = str(team_id)
    return client.post(f"/api/invoices/{shop['invoice_id']}/payment-link")


@pytest.mark.parametrize("who", ["rep", "manager", "purchase", "md", "admin"])
def test_those_who_can_open_the_invoice_can_make_a_link(client, db, shop, who):
    response = _link(client, shop, who)
    assert response.status_code == 200, response.text
    assert response.json()["payment_url"]


@pytest.mark.parametrize("who", ["other_rep", "other_manager"])
def test_others_cannot_make_or_read_the_link(client, db, shop, who):
    assert _link(client, shop, "rep").status_code == 200
    response = _link(client, shop, who)
    assert response.status_code == 403, response.text
    assert "payment_url" not in response.json()


def test_another_company_gets_not_found(client, db, shop):
    other = create_company(db, name="Other", company_code="OTL")
    create_active_user(db, email="admin@otl.co", role="admin", company_id=other.id)
    shop["users"]["outsider"] = ("admin@otl.co", None)
    assert _link(client, shop, "outsider").status_code == 404


@pytest.mark.parametrize("status", [InvoiceStatus.PAID, InvoiceStatus.CANCELLED])
def test_no_link_when_nothing_is_due(client, db, shop, status):
    assert _link(client, shop, "rep").status_code == 200  # a link already on file is not handed out either
    db.query(Invoice).filter(Invoice.id == shop["invoice_id"]).update({"status": status})
    db.commit()
    response = _link(client, shop, "rep")
    assert response.status_code == 400, response.text


def test_a_draft_has_no_payment_link_and_cannot_be_paid(client, db, shop):
    link = _link(client, shop, "rep").json()["payment_url"]
    db.query(Invoice).filter(Invoice.id == shop["invoice_id"]).update({"status": InvoiceStatus.DRAFT})
    db.commit()
    assert _link(client, shop, "rep").status_code == 400
    share = client.post(f"/api/invoices/{shop['invoice_id']}/share").json()["token"]
    page = client.get(f"/api/portal/invoices/{share}").json()
    assert page["payable"] is False and page["payment_url"] is None
    assert client.post(f"/api/portal/invoices/{share}/pay").status_code == 400
    assert client.post(f"/api/portal/pay-stub/{link.rsplit('/', 1)[-1]}").status_code == 400
    db.expire_all()
    assert db.query(Invoice).one().status == InvoiceStatus.DRAFT
