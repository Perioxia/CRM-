from unittest.mock import patch

from app.config import settings
from app.models.sales.whatsapp import WhatsAppMessage
from app.services.sales import whatsapp_media
from app.services.sales.whatsapp import webhook_key
from tests.helpers.auth import create_active_user, login_user
from tests.sales.test_whatsapp_inbound import _admin, _connect, _hook, _inbound_payload

PNG = b"\x89PNG\r\n\x1a\n" + b"0" * 64


def _lead(client, phone="9876543210", name="Ravi"):
    return client.post("/api/leads", json={"name": name, "phone": phone}).json()["id"]


def _rows(db, company_id):
    db.expire_all()
    return db.query(WhatsAppMessage).filter(WhatsAppMessage.company_id == company_id).order_by(WhatsAppMessage.id).all()


def test_webhook_refuses_a_missing_or_forged_key(client, db):
    company, _ = _admin(client, db, "WMK")
    other, _ = _admin(client, db, "WMO")
    _connect(db, company.id)

    for params in ({}, {"key": f"{company.id}.nope"}, {"key": f"{company.id}.{webhook_key(other.id).split('.')[1]}"}):
        assert client.post("/api/whatsapp/webhook", params=params, json=_inbound_payload()).status_code == 403
    assert _rows(db, company.id) == []


def test_one_companys_key_cannot_write_into_another(client, db):
    company, _ = _admin(client, db, "WMA")
    _connect(db, company.id)
    other, _ = _admin(client, db, "WMB")
    _connect(db, other.id, source="918888888888")

    assert _hook(client, other.id, _inbound_payload()).status_code == 204
    assert _rows(db, company.id) == []
    assert _rows(db, other.id) == []


def test_inbound_photo_is_kept(client, db):
    company, _ = _admin(client, db, "WMI")
    _connect(db, company.id)
    payload = _inbound_payload()
    payload["payload"]["type"] = "image"
    payload["payload"]["payload"] = {"url": "https://filemanager.gupshup.io/x.jpg", "caption": "Site photo"}

    assert _hook(client, company.id, payload).status_code == 204
    (row,) = _rows(db, company.id)
    assert (row.media_type, row.media_url, row.body) == (
        "image", "https://filemanager.gupshup.io/x.jpg", "Site photo",
    )


def test_delivery_receipts_only_move_forward(client, db):
    company, _ = _admin(client, db, "WMR")
    _connect(db, company.id)
    lead_id = _lead(client)
    _hook(client, company.id, _inbound_payload())
    with patch("app.routers.sales.whatsapp.post_gupshup_session_text", return_value=(True, '{"messageId":"gs-1"}')):
        assert client.post("/api/whatsapp/session-send", json={"lead_id": lead_id, "body": "Hi"}).status_code == 201

    for status in ("read", "delivered", "failed"):
        receipt = {"type": "message-event", "payload": {"id": "wa-9", "gsId": "gs-1", "type": status}}
        assert _hook(client, company.id, receipt).status_code == 204

    assert _rows(db, company.id)[-1].status == "read"


def test_only_the_owner_opening_a_thread_reads_it(client, db):
    company, admin = _admin(client, db, "WMU")
    _connect(db, company.id)
    rep = create_active_user(db, email="rep@wmu.com", role="sales", company_id=company.id)
    lead_id = client.post("/api/leads", json={"name": "Ravi", "phone": "9876543210"}).json()["id"]
    assert client.put(f"/api/leads/{lead_id}", json={"assigned_to_id": rep.id}).status_code == 200
    _hook(client, company.id, _inbound_payload(msg_id="1"))
    _hook(client, company.id, _inbound_payload(msg_id="2"))

    assert client.get("/api/whatsapp/threads").json()["items"][0]["unread"] == 2
    assert client.post("/api/whatsapp/threads/read", json={"lead_id": lead_id}).json() == {"read": 0}

    login_user(client, rep.email)
    assert client.post("/api/whatsapp/threads/read", json={"lead_id": lead_id}).json() == {"read": 2}
    assert client.get("/api/whatsapp/threads").json()["items"][0]["unread"] == 0


def test_another_company_cannot_mark_a_thread_read(client, db):
    company, _ = _admin(client, db, "WMX")
    _connect(db, company.id)
    lead_id = _lead(client)
    _hook(client, company.id, _inbound_payload())
    _admin(client, db, "WMY")

    assert client.post("/api/whatsapp/threads/read", json={"lead_id": lead_id}).status_code == 404
    assert _rows(db, company.id)[0].read_at is None


def test_unknown_numbers_get_separate_threads(client, db):
    company, _ = _admin(client, db, "WMT")
    _connect(db, company.id)
    _hook(client, company.id, _inbound_payload(msg_id="1", source="919000000001"))
    _hook(client, company.id, _inbound_payload(msg_id="2", source="919000000002"))

    items = client.get("/api/whatsapp/threads").json()["items"]
    assert sorted((i["phone"], i["unread"]) for i in items) == [("919000000001", 1), ("919000000002", 1)]


def test_sending_a_file_gives_gupshup_a_signed_link(client, db, tmp_path, monkeypatch):
    monkeypatch.setattr(whatsapp_media, "UPLOAD_DIR", str(tmp_path))
    company, _ = _admin(client, db, "WMF")
    _connect(db, company.id)
    lead_id = _lead(client)
    upload = {"file": ("plan.png", PNG, "image/png")}

    closed = client.post("/api/whatsapp/media", data={"lead_id": lead_id}, files=upload)
    assert closed.status_code == 400

    _hook(client, company.id, _inbound_payload())
    with patch("app.routers.sales.whatsapp.post_gupshup_session_media", return_value=(True, "{}")) as post:
        sent = client.post("/api/whatsapp/media", data={"lead_id": lead_id, "caption": "Floor"}, files=upload)
    assert sent.status_code == 201, sent.text
    link = post.call_args.kwargs["url"]
    assert link.startswith(settings.FRONTEND_URL.rstrip("/") + "/api/whatsapp/media/")

    client.cookies.clear()
    path = link[len(settings.FRONTEND_URL.rstrip("/")):]
    assert client.get(path).content == PNG
    assert client.get(path[:-1] + ("0" if path[-1] != "0" else "1")).status_code == 404


def test_a_disguised_file_is_refused(client, db):
    company, _ = _admin(client, db, "WMG")
    _connect(db, company.id)
    lead_id = _lead(client)
    _hook(client, company.id, _inbound_payload())

    for upload in (("x.png", b"<html></html>", "image/png"), ("x.html", b"<html></html>", "text/html")):
        response = client.post("/api/whatsapp/media", data={"lead_id": lead_id}, files={"file": upload})
        assert response.status_code == 415, response.text
