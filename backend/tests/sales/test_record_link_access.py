"""Linking a call, meeting, task, email, message, deal or document to a client or deal needs access to it,
not only membership of the same company."""
from types import SimpleNamespace
from unittest.mock import patch

import pytest

from app.models.sales.deal import Deal
from app.models.sales.pipeline import PipelineStage
from app.models.sales.whatsapp import WhatsAppMessage, WhatsAppTemplate
from app.services.sales.pipeline_seed import ensure_default_pipeline
from tests.helpers.factories import create_client

ALLOWED = ("owner", "mgr_same_team", "md")
DENIED = ("rep_same_team", "rep_other_team", "mgr_other_team")


@pytest.fixture
def owned(db, org):
    """The owner's client and deal, plus a client and deal of each other rep."""
    pipeline = ensure_default_pipeline(db, org.company.id)
    stage = db.query(PipelineStage).filter(PipelineStage.pipeline_id == pipeline.id).order_by(PipelineStage.position).first()
    out = SimpleNamespace()
    for label, rep, team in (("owner", org.owner, org.alpha), ("same", org.rep_same_team, org.alpha),
                             ("other", org.rep_other_team, org.beta)):
        client = create_client(db, company_id=org.company.id, name=f"{label} client", email=f"{label}@cust.co",
                               phone="9876543210", assigned_to_id=rep.id, team_id=team.id)
        deal = Deal(company_id=org.company.id, title=f"{label} deal", pipeline_id=pipeline.id, stage_id=stage.id,
                    client_id=client.id, assigned_to_id=rep.id, team_id=team.id)
        db.add(deal)
        db.commit()
        setattr(out, label, SimpleNamespace(client=client.id, deal=deal.id))
    return out


def _body(kind, link):
    if kind == "calls":
        return {"direction": "outbound", **link}
    if kind == "meetings":
        return {"subject": "Visit", "starts_at": "2027-02-01T10:00:00Z", **link}
    if kind == "emails":
        return {"subject": "Hi", "body": "Hello", "to_email": "x@cust.co", **link}
    return {"title": "Ring back", **link}


KINDS = ["calls", "meetings", "tasks", "emails"]


@pytest.mark.parametrize("field", ["client", "deal"])
@pytest.mark.parametrize("kind", KINDS)
@pytest.mark.parametrize("who", ALLOWED)
def test_allowed_people_can_link(api, owned, who, kind, field):
    link = {f"{field}_id": getattr(owned.owner, field)}
    response = api.call(who, "POST", f"/api/{kind}", json=_body(kind, link))
    assert response.status_code == 201, response.text


@pytest.mark.parametrize("field", ["client", "deal"])
@pytest.mark.parametrize("kind", KINDS)
@pytest.mark.parametrize("who", DENIED)
def test_others_cannot_link(api, owned, who, kind, field):
    link = {f"{field}_id": getattr(owned.owner, field)}
    response = api.call(who, "POST", f"/api/{kind}", json=_body(kind, link))
    assert response.status_code == 403, response.text


@pytest.mark.parametrize("field", ["client", "deal"])
@pytest.mark.parametrize("kind", ["calls", "meetings"])
def test_an_update_cannot_move_a_record_onto_someone_elses_client_or_deal(api, owned, kind, field):
    key = f"{field}_id"
    created = api.call("rep_same_team", "POST", f"/api/{kind}", json=_body(kind, {key: getattr(owned.same, field)}))
    assert created.status_code == 201, created.text
    url = f"/api/{kind}/{created.json()['id']}"

    denied = api.call("rep_same_team", "PATCH", url, json={key: getattr(owned.owner, field)})
    assert denied.status_code == 403, denied.text
    unchanged = api.call("rep_same_team", "PATCH", url, json={key: getattr(owned.same, field), "notes": "ok"})
    assert unchanged.status_code == 200, unchanged.text
    allowed = api.call("md", "PATCH", url, json={key: getattr(owned.owner, field)})
    assert allowed.status_code == 200, allowed.text
    assert allowed.json()[key] == getattr(owned.owner, field)


@pytest.mark.parametrize("field", ["client", "deal"])
@pytest.mark.parametrize("who,status", [("owner", 201), ("rep_same_team", 403), ("mgr_other_team", 403)])
def test_click_to_call_needs_access(api, owned, who, status, field):
    link = {f"{field}_id": getattr(owned.owner, field), "from_phone": "9123456780", "to_phone": "9123456781"}
    with patch("app.routers.sales.telephony.place_exotel_call", return_value="sid-1"):
        response = api.call(who, "POST", "/api/telephony/click-to-call", json=link)
    assert response.status_code == status, response.text


@pytest.mark.parametrize("field", ["client", "deal"])
@pytest.mark.parametrize("who,status", [("owner", 201), ("rep_same_team", 403)])
def test_twilio_call_needs_access(api, owned, who, status, field):
    link = {f"{field}_id": getattr(owned.owner, field), "to_phone": "9123456781"}
    with patch("app.routers.sales.telephony.twilio_voice.twilio_configured", return_value=True), \
            patch("app.routers.sales.telephony.twilio_voice.resolve_caller_id", return_value="+919000000000"):
        response = api.call(who, "POST", "/api/telephony/twilio/calls", json=link)
    assert response.status_code == status, response.text


def _template(db, org):
    row = WhatsAppTemplate(company_id=org.company.id, name="Hello", provider_template_id="t1", variable_keys="[]")
    db.add(row)
    db.commit()
    return row.id


@pytest.mark.parametrize("who,status", [("owner", 201), ("mgr_same_team", 201), ("md", 201),
                                        ("rep_same_team", 403), ("rep_other_team", 403), ("mgr_other_team", 403)])
def test_whatsapp_send_needs_access_to_the_client(api, db, org, owned, who, status):
    template_id = _template(db, org)
    with patch("app.routers.sales.whatsapp.post_gupshup_template", return_value=(True, "ok")) as post:
        response = api.call(who, "POST", "/api/whatsapp/send",
                            json={"template_id": template_id, "client_id": owned.owner.client})
    assert response.status_code == status, response.text
    assert post.called == (status == 201)


@pytest.mark.parametrize("who,status", [("owner", 201), ("rep_same_team", 403), ("mgr_other_team", 403)])
def test_whatsapp_session_send_needs_access_to_the_client(api, db, org, owned, who, status):
    from datetime import datetime, timedelta, timezone

    db.add(WhatsAppMessage(company_id=org.company.id, client_id=owned.owner.client, to_phone="919876543210",
                           direction="inbound", status="received",
                           session_expires_at=datetime.now(timezone.utc).replace(tzinfo=None) + timedelta(hours=2)))
    db.commit()
    with patch("app.routers.sales.whatsapp.post_gupshup_session_text", return_value=(True, "ok")) as post:
        response = api.call(who, "POST", "/api/whatsapp/session-send",
                            json={"body": "Hi", "client_id": owned.owner.client})
    assert response.status_code == status, response.text
    assert post.called == (status == 201)


@pytest.mark.parametrize("who,status", [("owner", 201), ("md", 201), ("rep_same_team", 403), ("mgr_other_team", 403)])
def test_a_new_deal_needs_access_to_its_client(api, owned, who, status):
    response = api.call(who, "POST", "/api/deals", json={"title": "New", "client_id": owned.owner.client})
    assert response.status_code == status, response.text


def test_a_deal_cannot_be_moved_onto_someone_elses_client(api, owned):
    url = f"/api/deals/{owned.same.deal}"
    denied = api.call("rep_same_team", "PATCH", url, json={"client_id": owned.owner.client})
    assert denied.status_code == 403, denied.text
    unchanged = api.call("rep_same_team", "PATCH", url, json={"client_id": owned.same.client, "title": "Renamed"})
    assert unchanged.status_code == 200, unchanged.text
    assert api.call("md", "PATCH", url, json={"client_id": owned.owner.client}).status_code == 200


def test_document_upload_checks_the_client_even_with_a_lead(api, owned):
    lead = api.new_lead()
    files = {"file": ("a.txt", b"hello", "text/plain")}
    own = api.call("owner", "POST", "/api/documents/upload", files=files,
                   data={"lead_id": lead, "client_id": owned.owner.client})
    assert own.status_code == 200, own.text
    theirs = api.call("owner", "POST", "/api/documents/upload", files=files,
                      data={"lead_id": lead, "client_id": owned.same.client})
    assert theirs.status_code == 403, theirs.text
    foreign = api.call("owner", "POST", "/api/documents/upload", files=files,
                       data={"lead_id": lead, "client_id": 999999})
    assert foreign.status_code == 404, foreign.text
