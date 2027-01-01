"""A quote may only name a deal the caller can open, and one that belongs to the quote's client."""
import pytest

from app.models.sales.deal import Deal
from app.models.sales.pipeline import PipelineStage
from app.services.sales.pipeline_seed import ensure_default_pipeline
from tests.helpers.factories import create_client


@pytest.fixture
def world(db, org):
    pipeline = ensure_default_pipeline(db, org.company.id)
    stage = db.query(PipelineStage).filter(PipelineStage.pipeline_id == pipeline.id).order_by(PipelineStage.position).first()
    ids = {}
    for label, rep, team in (("owner", org.owner, org.alpha), ("same", org.rep_same_team, org.alpha)):
        client = create_client(db, company_id=org.company.id, name=f"{label} client",
                               assigned_to_id=rep.id, team_id=team.id)
        deal = Deal(company_id=org.company.id, title=f"{label} deal", pipeline_id=pipeline.id, stage_id=stage.id,
                    client_id=client.id, assigned_to_id=rep.id, team_id=team.id)
        db.add(deal)
        db.commit()
        ids[label] = (client.id, deal.id)
    unlinked = Deal(company_id=org.company.id, title="No client yet", pipeline_id=pipeline.id, stage_id=stage.id,
                    assigned_to_id=org.owner.id, team_id=org.alpha.id)
    db.add(unlinked)
    db.commit()
    ids["unlinked"] = unlinked.id
    return ids


def _quote(api, who, client_id, deal_id):
    return api.call(who, "POST", "/api/quotes", json={
        "client_id": client_id, "deal_id": deal_id,
        "items": [{"description": "Work", "quantity": 1, "unit_price": "100"}],
    })


def test_own_client_and_its_deal_is_accepted(api, world):
    response = _quote(api, "owner", *world["owner"])
    assert response.status_code == 201, response.text
    assert response.json()["deal_id"] == world["owner"][1]


def test_a_deal_with_no_client_is_accepted(api, world):
    response = _quote(api, "owner", world["owner"][0], world["unlinked"])
    assert response.status_code == 201, response.text


def test_a_deal_the_caller_cannot_open_is_refused(api, world):
    response = _quote(api, "owner", world["owner"][0], world["same"][1])
    assert response.status_code == 403, response.text


@pytest.mark.parametrize("who", ["md", "mgr_same_team"])
def test_another_clients_deal_is_refused(api, world, who):
    response = _quote(api, who, world["owner"][0], world["same"][1])
    assert response.status_code == 400, response.text
    assert "client" in response.json()["detail"]
