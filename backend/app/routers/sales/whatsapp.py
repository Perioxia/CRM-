import json
from datetime import datetime
from typing import Optional

import httpx
from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, Request, UploadFile, status
from fastapi.responses import FileResponse
from pydantic import BaseModel
from sqlalchemy import and_, case, func, or_
from sqlalchemy.orm import Session
from starlette.concurrency import run_in_threadpool

from app.config import settings as app_settings
from app.database import get_db
from app.models.core.company_settings import CompanySettings
from app.models.core.team_membership import TeamMembership
from app.models.core.user import User
from app.models.sales.client import Client
from app.models.sales.lead import Lead
from app.models.sales.whatsapp import WhatsAppMessage, WhatsAppTemplate
from app.services.billing.limits import assert_can_upload
from app.services.chat import filetypes
from app.services.sales import whatsapp_media
from app.services.sales.whatsapp import (
    company_for_webhook_key,
    destination_msisdn,
    ingest_gupshup_inbound,
    params_for_record,
    parse_template_keys,
    post_gupshup_session_media,
    post_gupshup_session_text,
    post_gupshup_template,
    provider_message_id,
    session_open_until,
    webhook_key,
)
from app.services.sales.lead_access import ensure_can_work_lead, scope_activity_list
from app.services.sales.lead_activity import mark_lead_contacted
from app.services.sales.recycle import hide_deleted_lead_rows
from app.services.sales.record_access import ensure_can_view_client
from app.utils.datetime_json import isoformat_utc
from app.utils.dependencies import (
    apply_company_scope,
    ensure_company_access,
    get_active_team_id,
    get_current_user,
    require_admin_or_md,
)
from app.utils.helpers import normalize_phone

router = APIRouter()


class TemplateWrite(BaseModel):
    name: str
    provider_template_id: str
    language: Optional[str] = "en"
    body: Optional[str] = None
    variable_keys: Optional[list[str]] = None


class ConnectionWrite(BaseModel):
    api_key: Optional[str] = None
    source: Optional[str] = None
    cadence_template_id: Optional[int] = None


class SendWrite(BaseModel):
    template_id: int
    lead_id: Optional[int] = None
    client_id: Optional[int] = None
    params: Optional[list[str]] = None


class SessionSendWrite(BaseModel):
    body: str
    lead_id: Optional[int] = None
    client_id: Optional[int] = None


class ThreadRead(BaseModel):
    lead_id: Optional[int] = None
    client_id: Optional[int] = None


def _company_user(user: User) -> int:
    if user.company_id is None:
        raise HTTPException(status_code=403, detail="User must belong to a company")
    return user.company_id


def _settings(db: Session, company_id: int) -> CompanySettings:
    row = db.query(CompanySettings).filter(CompanySettings.company_id == company_id).first()
    if row is None:
        row = CompanySettings(company_id=company_id, company_name="Company")
        db.add(row)
        db.flush()
    return row


def _parse_keys(raw) -> list[str]:
    return parse_template_keys(raw)


def _serialize_template(row: WhatsAppTemplate) -> dict:
    return {
        "id": row.id,
        "name": row.name,
        "language": row.language,
        "provider_template_id": row.provider_template_id,
        "body": row.body,
        "variable_keys": _parse_keys(row.variable_keys),
        "created_at": row.created_at.isoformat() if row.created_at else None,
    }


def _serialize_message(row: WhatsAppMessage) -> dict:
    return {
        "id": row.id,
        "template_id": row.template_id,
        "lead_id": row.lead_id,
        "client_id": row.client_id,
        "to_phone": row.to_phone,
        "from_phone": getattr(row, "from_phone", None),
        "direction": getattr(row, "direction", None) or "outbound",
        "body": getattr(row, "body", None),
        "status": row.status,
        "error": row.error,
        "session_expires_at": row.session_expires_at.isoformat() if getattr(row, "session_expires_at", None) else None,
        "media_url": whatsapp_media.public_url(row.media_url),
        "media_type": row.media_type,
        "media_name": row.media_name,
        "read_at": isoformat_utc(row.read_at),
        "created_at": row.created_at.isoformat() if row.created_at else None,
    }


def _get_template(db: Session, user: User, template_id: int) -> WhatsAppTemplate:
    row = apply_company_scope(db.query(WhatsAppTemplate), WhatsAppTemplate, user).filter(
        WhatsAppTemplate.id == template_id
    ).first()
    if row is None:
        raise HTTPException(status_code=404, detail="Not found")
    ensure_company_access(row, user)
    return row


_THREAD_LIST_ROLES = frozenset({"sales", "manager", "md", "admin"})
_THREAD_COMPANY_ROLES = frozenset({"md", "admin"})


def _user_role_str(user: User) -> str:
    role = getattr(user, "role", None)
    if role is None:
        return ""
    return str(getattr(role, "value", role))


def _customer_phone():
    return case(
        (WhatsAppMessage.direction == "inbound", func.coalesce(WhatsAppMessage.from_phone, WhatsAppMessage.to_phone)),
        else_=WhatsAppMessage.to_phone,
    )


def _latest_thread_ids(db: Session, current_user: User):
    def grouped(filters, group_col):
        q = apply_company_scope(
            db.query(func.max(WhatsAppMessage.id)),
            WhatsAppMessage,
            current_user,
        )
        for predicate in filters:
            q = q.filter(predicate)
        return q.group_by(group_col)

    return grouped(
        [WhatsAppMessage.lead_id.isnot(None)],
        WhatsAppMessage.lead_id,
    ).union_all(
        grouped(
            [WhatsAppMessage.lead_id.is_(None), WhatsAppMessage.client_id.isnot(None)],
            WhatsAppMessage.client_id,
        ),
        grouped(
            [WhatsAppMessage.lead_id.is_(None), WhatsAppMessage.client_id.is_(None)],
            _customer_phone(),
        ),
    )


def _scoped_threads_query(db: Session, current_user: User, active_team_id: Optional[int]):
    role = _user_role_str(current_user)
    if role not in _THREAD_LIST_ROLES:
        raise HTTPException(status_code=403, detail="Not allowed")
    query = (
        apply_company_scope(db.query(WhatsAppMessage, Lead, Client), WhatsAppMessage, current_user)
        .outerjoin(Lead, WhatsAppMessage.lead_id == Lead.id)
        .outerjoin(Client, WhatsAppMessage.client_id == Client.id)
        .filter(WhatsAppMessage.id.in_(_latest_thread_ids(db, current_user)))
    )
    query = hide_deleted_lead_rows(query, WhatsAppMessage.lead_id)
    if role == "sales":
        return query.filter(
            or_(
                WhatsAppMessage.sent_by_id == current_user.id,
                Lead.assigned_to_id == current_user.id,
                and_(
                    WhatsAppMessage.lead_id.is_(None),
                    Client.assigned_to_id == current_user.id,
                ),
            )
        )
    if role == "manager":
        if active_team_id is None:
            return query.filter(False)
        member_ids = [
            uid
            for (uid,) in apply_company_scope(
                db.query(TeamMembership.user_id), TeamMembership, current_user
            )
            .filter(TeamMembership.team_id == active_team_id)
            .all()
        ]
        sent_in_team = WhatsAppMessage.sent_by_id.in_(member_ids) if member_ids else False
        return query.filter(
            or_(
                and_(
                    WhatsAppMessage.lead_id.isnot(None),
                    or_(Lead.team_id == active_team_id, sent_in_team),
                ),
                and_(
                    WhatsAppMessage.lead_id.is_(None),
                    WhatsAppMessage.client_id.isnot(None),
                    or_(Client.team_id == active_team_id, sent_in_team),
                ),
            )
        )
    if role in _THREAD_COMPANY_ROLES:
        return query
    raise HTTPException(status_code=403, detail="Not allowed")


def _thread_of(lead_id: Optional[int], client_id: Optional[int], phone: Optional[str]) -> tuple:
    if lead_id is not None:
        return ("lead", lead_id)
    if client_id is not None:
        return ("client", client_id)
    return ("phone", phone)


def _unread_counts(db: Session, current_user: User) -> dict:
    phone = case(
        (and_(WhatsAppMessage.lead_id.is_(None), WhatsAppMessage.client_id.is_(None)), _customer_phone()),
        else_=None,
    )
    rows = (
        apply_company_scope(
            db.query(WhatsAppMessage.lead_id, WhatsAppMessage.client_id, phone, func.count(WhatsAppMessage.id)),
            WhatsAppMessage,
            current_user,
        )
        .filter(WhatsAppMessage.direction == "inbound", WhatsAppMessage.read_at.is_(None))
        .group_by(WhatsAppMessage.lead_id, WhatsAppMessage.client_id, phone)
        .all()
    )
    counts: dict = {}
    for lead_id, client_id, number, count in rows:
        key = _thread_of(lead_id, client_id, number)
        counts[key] = counts.get(key, 0) + count
    return counts


def _serialize_thread(row: WhatsAppMessage, lead: Optional[Lead], client: Optional[Client], unread: dict) -> dict:
    direction = getattr(row, "direction", None) or "outbound"
    number = (row.from_phone or row.to_phone) if direction == "inbound" else row.to_phone
    if row.lead_id is not None:
        name = lead.name if lead is not None else None
        phone = lead.phone if lead is not None else number
    elif row.client_id is not None:
        name = client.name if client is not None else None
        phone = client.phone if client is not None else number
    else:
        name = number
        phone = number
    return {
        "lead_id": row.lead_id,
        "client_id": row.client_id,
        "name": name,
        "phone": phone,
        "last_direction": direction,
        "last_body": getattr(row, "body", None) or row.media_name,
        "last_media_type": row.media_type,
        "unread": unread.get(_thread_of(row.lead_id, row.client_id, number), 0),
        "last_at": isoformat_utc(row.created_at),
        "unanswered": direction == "inbound",
    }


@router.get("/threads")
def list_threads(
    unanswered: bool = Query(False),
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=500),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    active_team_id: Optional[int] = Depends(get_active_team_id),
):
    _company_user(current_user)
    query = _scoped_threads_query(db, current_user, active_team_id)
    if unanswered:
        query = query.filter(WhatsAppMessage.direction == "inbound")
    total = query.with_entities(WhatsAppMessage.id).order_by(None).count()
    rows = query.order_by(WhatsAppMessage.id.desc()).offset(skip).limit(limit).all()
    unread = _unread_counts(db, current_user)
    return {
        "items": [_serialize_thread(message, lead, client, unread) for message, lead, client in rows],
        "total": total,
    }


@router.post("/threads/read")
def mark_thread_read(
    body: ThreadRead,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    active_team_id: Optional[int] = Depends(get_active_team_id),
):
    """The owner opening a thread reads it; a manager or MD looking in does not, unless nobody owns it."""
    _company_user(current_user)
    if body.lead_id is None and body.client_id is None:
        raise HTTPException(status_code=400, detail="lead_id or client_id is required")
    record, lead_id, client_id = _target(db, current_user, body.lead_id, body.client_id, active_team_id)
    if record.assigned_to_id not in (None, current_user.id):
        return {"read": 0}
    query = apply_company_scope(db.query(WhatsAppMessage), WhatsAppMessage, current_user).filter(
        WhatsAppMessage.direction == "inbound", WhatsAppMessage.read_at.is_(None)
    )
    query = query.filter(
        WhatsAppMessage.lead_id == lead_id if lead_id is not None else WhatsAppMessage.client_id == client_id
    )
    count = query.update({WhatsAppMessage.read_at: datetime.utcnow()}, synchronize_session=False)
    db.commit()
    return {"read": count}


@router.get("/connection")
def get_connection(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_admin_or_md),
):
    company_id = _company_user(current_user)
    settings = db.query(CompanySettings).filter(CompanySettings.company_id == company_id).first()
    key = getattr(settings, "whatsapp_api_key", None) if settings else None
    source = getattr(settings, "whatsapp_source", None) if settings else None
    return {
        "webhook_path": f"/api/whatsapp/webhook?key={webhook_key(company_id)}",
        "configured": bool(key and source),
        "source": source,
        "cadence_template_id": getattr(settings, "whatsapp_cadence_template_id", None) if settings else None,
    }


@router.put("/connection")
def put_connection(
    body: ConnectionWrite,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_admin_or_md),
):
    company_id = _company_user(current_user)
    settings = _settings(db, company_id)
    if body.api_key is not None:
        cleaned = (body.api_key or "").strip()
        settings.whatsapp_api_key = cleaned or None
    if body.source is not None:
        settings.whatsapp_source = normalize_phone(body.source)
    if "cadence_template_id" in body.model_fields_set:
        settings.whatsapp_cadence_template_id = body.cadence_template_id or None
    db.commit()
    return {
        "webhook_path": f"/api/whatsapp/webhook?key={webhook_key(company_id)}",
        "configured": bool(settings.whatsapp_api_key and settings.whatsapp_source),
        "source": settings.whatsapp_source,
        "cadence_template_id": settings.whatsapp_cadence_template_id,
    }


@router.get("/templates")
def list_templates(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    _company_user(current_user)
    rows = (
        apply_company_scope(db.query(WhatsAppTemplate), WhatsAppTemplate, current_user)
        .order_by(WhatsAppTemplate.id.desc())
        .all()
    )
    return {"items": [_serialize_template(r) for r in rows], "total": len(rows)}


@router.post("/templates", status_code=status.HTTP_201_CREATED)
def create_template(
    body: TemplateWrite,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_admin_or_md),
):
    company_id = _company_user(current_user)
    name = (body.name or "").strip()
    provider_id = (body.provider_template_id or "").strip()
    if not name or len(name) > 100:
        raise HTTPException(status_code=400, detail="name is required (max 100 characters)")
    if not provider_id or len(provider_id) > 120:
        raise HTTPException(status_code=400, detail="provider_template_id is required")
    row = WhatsAppTemplate(
        company_id=company_id,
        name=name,
        language=(body.language or "en").strip() or "en",
        provider_template_id=provider_id,
        body=(body.body or "").strip() or None,
        variable_keys=json.dumps(body.variable_keys or []),
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return _serialize_template(row)


@router.get("/templates/{template_id}")
def get_template(
    template_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    return _serialize_template(_get_template(db, current_user, template_id))


@router.delete("/templates/{template_id}")
def delete_template(
    template_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_admin_or_md),
):
    row = _get_template(db, current_user, template_id)
    db.delete(row)
    db.commit()
    return {"ok": True}


@router.get("/messages")
def list_messages(
    lead_id: Optional[int] = Query(None),
    client_id: Optional[int] = Query(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    active_team_id: Optional[int] = Depends(get_active_team_id),
):
    _company_user(current_user)
    query = apply_company_scope(db.query(WhatsAppMessage), WhatsAppMessage, current_user)
    query = scope_activity_list(
        query, WhatsAppMessage, WhatsAppMessage.sent_by_id, lead_id, db, current_user, active_team_id
    )
    if client_id is not None:
        query = query.filter(WhatsAppMessage.client_id == client_id)
    rows = query.order_by(WhatsAppMessage.id.desc()).limit(100).all()
    expires = session_open_until(
        db,
        company_id=current_user.company_id,
        lead_id=lead_id,
        client_id=client_id,
    )
    return {
        "items": [_serialize_message(r) for r in rows],
        "total": len(rows),
        "session_open": expires is not None,
        "session_expires_at": expires.isoformat() if expires else None,
    }


def _target(db: Session, user: User, lead_id, client_id, active_team_id):
    """The lead or client the caller may message."""
    record = None
    if lead_id is not None:
        record = apply_company_scope(db.query(Lead), Lead, user).filter(Lead.id == lead_id).first()
        if record is None:
            raise HTTPException(status_code=404, detail="Not found")
        ensure_company_access(record, user)
        ensure_can_work_lead(record, user, active_team_id)
    if client_id is not None:
        record = apply_company_scope(db.query(Client), Client, user).filter(Client.id == client_id).first()
        if record is None:
            raise HTTPException(status_code=404, detail="Not found")
        ensure_company_access(record, user)
        ensure_can_view_client(record, user, active_team_id)
    return record, lead_id, client_id


def _connection(db: Session, company_id: int) -> tuple[str, str]:
    settings = db.query(CompanySettings).filter(CompanySettings.company_id == company_id).first()
    api_key = getattr(settings, "whatsapp_api_key", None) if settings else None
    source = getattr(settings, "whatsapp_source", None) if settings else None
    if not api_key or not source:
        raise HTTPException(status_code=400, detail="WhatsApp is not configured for this company")
    return api_key, source


@router.post("/send", status_code=status.HTTP_201_CREATED)
def send_template(
    body: SendWrite,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    active_team_id: Optional[int] = Depends(get_active_team_id),
):
    company_id = _company_user(current_user)
    template = _get_template(db, current_user, body.template_id)
    if body.lead_id is None and body.client_id is None:
        raise HTTPException(status_code=400, detail="lead_id or client_id is required")

    record, lead_id, client_id = _target(db, current_user, body.lead_id, body.client_id, active_team_id)
    phone = record.phone
    api_key, source = _connection(db, company_id)

    try:
        destination = destination_msisdn(phone)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc))

    keys = _parse_keys(template.variable_keys)
    params = body.params if body.params is not None else params_for_record(keys, record)
    ok, snippet = post_gupshup_template(
        api_key=api_key,
        source=source,
        destination=destination,
        template_id=template.provider_template_id,
        params=params,
    )
    row = WhatsAppMessage(
        company_id=company_id,
        template_id=template.id,
        lead_id=lead_id,
        client_id=client_id,
        to_phone=destination,
        direction="outbound",
        provider_message_id=provider_message_id(snippet) if ok else None,
        status="sent" if ok else "failed",
        error=None if ok else snippet,
        sent_by_id=current_user.id,
    )
    db.add(row)
    if ok:
        mark_lead_contacted(db, lead_id)
    db.commit()
    db.refresh(row)
    return _serialize_message(row)


@router.post("/webhook", status_code=status.HTTP_204_NO_CONTENT)
async def gupshup_webhook(request: Request, db: Session = Depends(get_db)):
    company = await run_in_threadpool(company_for_webhook_key, db, request.query_params.get("key"))
    if company is None:
        raise HTTPException(status_code=403, detail="Invalid webhook key")
    query_source = request.query_params.get("source") or request.query_params.get("destination")
    body: dict = {}
    content_type = (request.headers.get("content-type") or "").lower()
    if "application/json" in content_type:
        payload = await request.json()
        if isinstance(payload, dict):
            body = payload
    else:
        form = await request.form()
        raw = form.get("payload") or form.get("message")
        if isinstance(raw, str) and raw.strip().startswith("{"):
            try:
                parsed = json.loads(raw)
                if isinstance(parsed, dict):
                    body = parsed
            except json.JSONDecodeError:
                body = {"type": form.get("type"), "text": raw, "source": form.get("source")}
        else:
            body = {k: form.get(k) for k in form.keys()}
            if query_source is None:
                query_source = form.get("destination") or form.get("app")
    await run_in_threadpool(ingest_gupshup_inbound, db, body, company, query_source=query_source)
    return None


@router.post("/session-send", status_code=status.HTTP_201_CREATED)
def session_send(
    body: SessionSendWrite,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    active_team_id: Optional[int] = Depends(get_active_team_id),
):
    company_id = _company_user(current_user)
    text = (body.body or "").strip()
    if not text:
        raise HTTPException(status_code=400, detail="body is required")
    if body.lead_id is None and body.client_id is None:
        raise HTTPException(status_code=400, detail="lead_id or client_id is required")

    record, lead_id, client_id = _target(db, current_user, body.lead_id, body.client_id, active_team_id)
    phone = record.phone

    expires = session_open_until(db, company_id=company_id, lead_id=lead_id, client_id=client_id)
    if expires is None:
        raise HTTPException(status_code=400, detail="WhatsApp session window is closed")

    api_key, source = _connection(db, company_id)
    try:
        destination = destination_msisdn(phone)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc))

    ok, snippet = post_gupshup_session_text(
        api_key=api_key,
        source=source,
        destination=destination,
        text=text,
    )
    row = WhatsAppMessage(
        company_id=company_id,
        lead_id=lead_id,
        client_id=client_id,
        to_phone=destination,
        direction="outbound",
        body=text,
        provider_message_id=provider_message_id(snippet) if ok else None,
        status="sent" if ok else "failed",
        error=None if ok else snippet,
        sent_by_id=current_user.id,
    )
    db.add(row)
    if ok:
        mark_lead_contacted(db, lead_id)
    db.commit()
    db.refresh(row)
    return _serialize_message(row)


@router.post("/media", status_code=status.HTTP_201_CREATED)
def send_media(
    file: UploadFile = File(...),
    caption: str = Form("", max_length=1000),
    lead_id: Optional[int] = Form(None),
    client_id: Optional[int] = Form(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    active_team_id: Optional[int] = Depends(get_active_team_id),
):
    company_id = _company_user(current_user)
    if lead_id is None and client_id is None:
        raise HTTPException(status_code=400, detail="lead_id or client_id is required")
    record, lead_id, client_id = _target(db, current_user, lead_id, client_id, active_team_id)
    if session_open_until(db, company_id=company_id, lead_id=lead_id, client_id=client_id) is None:
        raise HTTPException(status_code=400, detail="WhatsApp session window is closed")
    api_key, source = _connection(db, company_id)
    try:
        destination = destination_msisdn(record.phone)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc))

    filename = (file.filename or "").replace("\\", "/").rsplit("/", 1)[-1][-255:]
    kind = whatsapp_media.kind_for(filename, file.content_type or "")
    if kind is None:
        raise HTTPException(status_code=415, detail="This file type can't be sent on WhatsApp")
    limit = whatsapp_media.max_bytes(kind)
    data = file.file.read(limit + 1)
    if len(data) > limit:
        raise HTTPException(status_code=413, detail=f"File is larger than {limit // (1024 * 1024)} MB")
    if not filetypes.signature_ok(kind, data[: filetypes.HEAD_BYTES]):
        raise HTTPException(status_code=415, detail="File content doesn't match its type")
    assert_can_upload(db, company_id, len(data))

    stored = whatsapp_media.save(data, filename)
    media_type = whatsapp_media.media_type(kind)
    link = app_settings.FRONTEND_URL.rstrip("/") + whatsapp_media.signed_path(
        stored, whatsapp_media.PROVIDER_LINK_SECONDS
    )
    try:
        ok, snippet = post_gupshup_session_media(
            api_key=api_key,
            source=source,
            destination=destination,
            media_type=media_type,
            url=link,
            filename=filename,
            caption=caption.strip(),
        )
    except httpx.HTTPError:
        raise HTTPException(status_code=502, detail="Could not reach WhatsApp. Try again.")
    row = WhatsAppMessage(
        company_id=company_id,
        lead_id=lead_id,
        client_id=client_id,
        to_phone=destination,
        direction="outbound",
        body=caption.strip() or None,
        media_url=whatsapp_media.LOCAL_PREFIX + stored,
        media_type=media_type,
        media_name=filename,
        provider_message_id=provider_message_id(snippet) if ok else None,
        status="sent" if ok else "failed",
        error=None if ok else snippet,
        sent_by_id=current_user.id,
    )
    db.add(row)
    if ok:
        mark_lead_contacted(db, lead_id)
    db.commit()
    db.refresh(row)
    return _serialize_message(row)


@router.get("/media/{stored_name}")
def download_media(stored_name: str, e: int = Query(...), s: str = Query(..., max_length=128)):
    path = whatsapp_media.path_if_allowed(stored_name, e, s)
    if path is None:
        raise HTTPException(status_code=404, detail="Not found")
    kind = filetypes.kind_for(stored_name, "")
    return FileResponse(
        path,
        media_type=kind.content_type if kind else "application/octet-stream",
        filename=stored_name,
        content_disposition_type="inline" if kind and kind.category in filetypes.INLINE_CATEGORIES else "attachment",
        headers={"X-Content-Type-Options": "nosniff", "Content-Security-Policy": "default-src 'none'; sandbox"},
    )
