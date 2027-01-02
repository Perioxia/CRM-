"""A deal's score and prediction follow the same row rule as the deal itself."""
import pytest

from app.models.sales.deal import Deal
from app.models.sales.pipeline import PipelineStage
from app.services.sales.pipeline_seed import ensure_default_pipeline


@pytest.fixture
def deal_id(db, org):
    pipeline = ensure_default_pipeline(db, org.company.id)
    stage = db.query(PipelineStage).filter(PipelineStage.pipeline_id == pipeline.id).order_by(PipelineStage.position).first()
    deal = Deal(company_id=org.company.id, title="Owned", pipeline_id=pipeline.id, stage_id=stage.id,
                assigned_to_id=org.owner.id, team_id=org.alpha.id)
    db.add(deal)
    db.commit()
    return deal.id


@pytest.mark.parametrize("endpoint", ["score", "prediction"])
@pytest.mark.parametrize("who,status", [
    ("owner", 200), ("mgr_same_team", 200), ("md", 200),
    ("rep_same_team", 403), ("rep_other_team", 403), ("mgr_other_team", 403),
    ("other_company", 404),
])
def test_score_and_prediction_need_access_to_the_deal(api, deal_id, endpoint, who, status):
    response = api.call(who, "GET", f"/api/deals/{deal_id}/{endpoint}")
    assert response.status_code == status, response.text
