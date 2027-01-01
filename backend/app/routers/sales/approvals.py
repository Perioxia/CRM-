"""Pending deal/quote approvals (admin/md)."""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.database import get_db
from app.models.core.enums import ApprovalStatus
from app.models.core.user import User
from app.models.sales.client import Client
from app.models.sales.deal import Deal
from app.models.sales.quote import Quote
from app.utils.dependencies import apply_company_scope, require_admin_or_md

router = APIRouter()


def _serialize_deal_pending(deal: Deal, client_names: dict[int, str]) -> dict:
    return {
        "id": deal.id,
        "title": deal.title,
        "client_name": client_names.get(deal.client_id),
        "amount": str(deal.amount or 0),
        "approval_status": deal.approval_status,
        "created_at": deal.created_at.isoformat() if deal.created_at else None,
    }


def _serialize_quote_pending(quote: Quote, client_names: dict[int, str]) -> dict:
    return {
        "id": quote.id,
        "quote_number": quote.quote_number,
        "client_name": client_names.get(quote.client_id),
        "project": quote.project or quote.title,
        "total": str(quote.total or 0),
        "approval_status": quote.approval_status,
        "deal_id": quote.deal_id,
        "created_at": quote.created_at.isoformat() if quote.created_at else None,
    }


@router.get("/pending")
def list_pending(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_admin_or_md),
):
    deals = (
        apply_company_scope(db.query(Deal), Deal, current_user)
        .filter(Deal.approval_status == ApprovalStatus.PENDING.value)
        .order_by(Deal.updated_at.desc())
        .all()
    )
    quotes = (
        apply_company_scope(db.query(Quote), Quote, current_user)
        .filter(Quote.approval_status == ApprovalStatus.PENDING.value)
        .order_by(Quote.updated_at.desc())
        .all()
    )
    client_ids = {row.client_id for row in [*deals, *quotes] if row.client_id}
    client_names = dict(
        apply_company_scope(db.query(Client.id, Client.name), Client, current_user)
        .filter(Client.id.in_(client_ids))
        .all()
    )
    return {
        "deals": [_serialize_deal_pending(d, client_names) for d in deals],
        "deals_total": len(deals),
        "quotes": [_serialize_quote_pending(q, client_names) for q in quotes],
        "quotes_total": len(quotes),
    }
