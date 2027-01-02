"""A score refresh must not look like an edit: rotting deals are found by updated_at."""
from datetime import datetime

from app.models.sales.lead import Lead
from app.models.sales.scoring import ScoringRule
from app.services.scoring.recompute import recompute_all
from tests.helpers.factories import create_company


def test_score_refresh_keeps_the_last_edited_time(db):
    company = create_company(db, name="Co SCR", company_code="SCR")
    edited = datetime(2026, 1, 5, 12, 0, 0)
    lead = Lead(company_id=company.id, name="Old", phone="9876543210", updated_at=edited)
    db.add(lead)
    db.add(ScoringRule(company_id=company.id, entity_type="lead", field="phone", operator="is_set", points=7))
    db.commit()
    recompute_all(db, company.id, "lead")
    db.refresh(lead)
    assert lead.score == 7
    assert lead.updated_at == edited
