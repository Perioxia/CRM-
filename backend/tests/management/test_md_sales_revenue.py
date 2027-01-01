from datetime import date

from app.models import Client, Invoice, Lead, Team
from app.models.core.enums import InvoiceStatus
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


def test_md_sales_team_revenue_is_the_paid_invoice_total(client, db):
    company = create_company(db, name='Revenue Co', company_code='RVC')
    md = create_active_user(db, email='md@rvc.com', role='md', company_id=company.id)
    team = Team(company_id=company.id, name='North')
    db.add(team)
    db.flush()
    customer = Client(company_id=company.id, name='Acme', team_id=team.id)
    db.add(customer)
    db.flush()
    db.add(Lead(company_id=company.id, team_id=team.id, name='Won lead', status='Converted'))
    for number, total, status in (
        ('INV-1', 1200, InvoiceStatus.PAID),
        ('INV-2', 300, InvoiceStatus.PAID),
        ('INV-3', 999, InvoiceStatus.PENDING),
    ):
        db.add(Invoice(company_id=company.id, client_id=customer.id, invoice_number=number,
                       total=total, status=status, paid_date=date.today()))
    db.commit()

    login_user(client, md.email)
    response = client.get('/api/md/sales')

    assert response.status_code == 200, response.text
    assert response.json()['team_performance'][0]['revenue'] == 1500.0
