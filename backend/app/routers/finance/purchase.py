from fastapi import APIRouter, Depends, HTTPException, Query, Body
from sqlalchemy.orm import Session
from sqlalchemy import func
from typing import Optional, List
from datetime import datetime, timedelta, timezone
from pydantic import BaseModel
from decimal import Decimal

from app.database import get_db
from app.utils.dependencies import get_current_user, apply_company_scope, ensure_company_access, is_platform_admin
from app.models.core.user import User
from app.models.sales.client import Client
from app.models.finance.invoice import Invoice, InvoiceItem
from app.models.core.company import Company
from app.models.core.company_settings import CompanySettings
from app.models.sales.lead import Lead
from app.schemas.admin import MessageResponse
from app.models.core.enums import InvoiceStatus
from app.models.finance.ledger import LedgerEntry
from app.utils.notify import send_notification, notify_role_users
from app.services.finance.gst import compute_gst
from app.services.finance.invoice_pay import online_payment_mode
from app.services.finance.invoice_totals import (
    check_discount,
    company_tax_rate,
    date_invoice,
    discounted_line_taxes,
    ensure_not_negative,
)
from app.services.finance.invoice_email import email_invoice
from app.services.sales.price_books import validate_price_book_id
from app.services.sales.product_lines import rename_stock_out, resolve_sale_lines, return_stock

router = APIRouter()

PURCHASE_ROLES = {"purchase", "md", "admin"}


# ===============================
# Pydantic Schemas
# ===============================

class InvoiceItemCreate(BaseModel):
    description: str
    quantity: int = 1
    unit_price: Optional[float] = None  # left out, a product line takes the product's price
    hsn: Optional[str] = None
    product_id: Optional[int] = None

class InvoiceCreate(BaseModel):
    client_id: int
    items: List[InvoiceItemCreate]
    price_book_id: Optional[int] = None
    tax: Optional[float] = None
    discount: float = 0
    notes: Optional[str] = None
    due_days: int = 30  # days until due


def require_purchase(current_user: User = Depends(get_current_user)) -> User:
    if is_platform_admin(current_user):
        return current_user
    if current_user.role not in PURCHASE_ROLES:
        raise HTTPException(status_code=403, detail="Purchase department access required")
    return current_user


def _locked_invoice(db: Session, current_user: User, invoice_id: int, not_found: str = "Invoice not found") -> Invoice:
    """The row stays locked until the request commits, so a status is checked and changed by one request at a time."""
    invoice = (
        apply_company_scope(db.query(Invoice), Invoice, current_user)
        .filter(Invoice.id == invoice_id)
        .populate_existing()
        .with_for_update()
        .first()
    )
    if not invoice:
        raise HTTPException(status_code=404, detail=not_found)
    ensure_company_access(invoice, current_user)
    return invoice


def _status(invoice: Invoice) -> str:
    return invoice.status.value if hasattr(invoice.status, "value") else str(invoice.status)


def _ensure_open(invoice: Invoice) -> None:
    status = _status(invoice)
    if status == InvoiceStatus.PAID.value:
        raise HTTPException(status_code=400, detail="This invoice is already paid")
    if status == InvoiceStatus.CANCELLED.value:
        raise HTTPException(status_code=400, detail="This invoice is cancelled")


def _assign_final_number(db: Session, invoice: Invoice) -> None:
    """Replace a DRAFT- number with the company's next one."""
    if not (invoice.invoice_number or "").startswith("DRAFT-"):
        return
    # One company numbers one invoice at a time. NO KEY UPDATE leaves inserts that reference it free.
    db.query(Company.id).filter(Company.id == invoice.company_id).with_for_update(key_share=True).one()
    settings = db.query(CompanySettings).filter(CompanySettings.company_id == invoice.company_id).first()
    prefix = ((settings.invoice_prefix if settings else None) or "").strip() or "INV"

    invoices = db.query(Invoice).filter(Invoice.company_id == invoice.company_id)
    count = invoices.filter(Invoice.invoice_number.not_ilike("DRAFT-%")).count()
    new_number = f"{prefix}-{invoice.company_id:03d}-{count + 1:04d}"
    while invoices.filter(Invoice.invoice_number == new_number).first():
        count += 1
        new_number = f"{prefix}-{invoice.company_id:03d}-{count + 1:04d}"

    invoice.invoice_number = new_number
    rename_stock_out(db, invoice.company_id, invoice.id, new_number)


def _ensure_waiting_for_approval(invoice: Invoice) -> None:
    """Only a draft order waits for purchase. Approving or rejecting it twice, or a paid one, is refused."""
    status = _status(invoice)
    if status != InvoiceStatus.DRAFT.value:
        raise HTTPException(status_code=400, detail=f"This order is already {status.lower()}")


# ===============================
# Purchase Dashboard
# ===============================

@router.get("/dashboard")
def get_purchase_dashboard(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_purchase)
):
    """Get purchase department dashboard"""
    inv_q = apply_company_scope(db.query(Invoice), Invoice, current_user)
    # Invoice stats
    paid = inv_q.filter(Invoice.status == "Paid").count()
    pending = inv_q.filter(Invoice.status == "Pending").count()
    overdue = inv_q.filter(Invoice.status == "Overdue").count()
    draft = inv_q.filter(Invoice.status == "Draft").count()
    
    # Orders still waiting for Purchase to approve or reject
    waiting = inv_q.filter(Invoice.status == "Draft").order_by(Invoice.created_at.desc()).limit(5).all()
    
    client_ids = {inv.client_id for inv in waiting if inv.client_id}
    creator_ids = {inv.created_by_id for inv in waiting if inv.created_by_id}
    
    clients = {c.id: c for c in apply_company_scope(db.query(Client), Client, current_user).filter(Client.id.in_(client_ids)).all()} if client_ids else {}
    creators = {u.id: u for u in apply_company_scope(db.query(User), User, current_user).filter(User.id.in_(creator_ids)).all()} if creator_ids else {}

    approval_queue = []
    for inv in waiting:
        client = clients.get(inv.client_id)
        creator = creators.get(inv.created_by_id)
        approval_queue.append({
            "id": inv.id,
            "client": client.name if client else "Unknown",
            "amount": float(inv.total or 0),
            "date": inv.issued_date.strftime("%Y-%m-%d") if inv.issued_date else None,
            "salesperson": creator.full_name if creator else "Unknown"
        })
    
    return {
        "kpis": [
            {"id": 1, "label": "Pending Invoices", "value": pending, "route": "/purchase/invoices"},
            {"id": 2, "label": "Paid Invoices", "value": paid, "route": "/purchase/invoices"},
            {"id": 3, "label": "Overdue Invoices", "value": overdue, "route": "/purchase/invoices"},
            {"id": 4, "label": "Draft Invoices", "value": draft, "route": "/purchase/invoices"}
        ],
        "approval_queue": approval_queue,
        "invoice_health": {
            "paid": paid,
            "pending": pending,
            "overdue": overdue,
            "draft": draft
        }
    }


# ===============================
# Sales Approvals (Invoices pending approval)
# ===============================

@router.get("/sales")
def list_sales_for_approval(
    status: Optional[str] = Query(None),
    priority: Optional[str] = Query(None),
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_purchase)
):
    """List all sales/invoices pending approval (paginated)."""
    query = apply_company_scope(db.query(Invoice), Invoice, current_user)
    
    if status:
        query = query.filter(Invoice.status == status.title())
    else:
        query = query.filter(Invoice.status.in_(
            [InvoiceStatus.DRAFT, InvoiceStatus.PENDING, InvoiceStatus.OVERDUE, InvoiceStatus.CANCELLED]
        ))
    
    total = query.count()
    invoices = query.order_by(Invoice.created_at.desc()).offset(skip).limit(limit).all()
    
    client_ids = {inv.client_id for inv in invoices if inv.client_id}
    creator_ids = {inv.created_by_id for inv in invoices if inv.created_by_id}
    
    clients = {c.id: c for c in apply_company_scope(db.query(Client), Client, current_user).filter(Client.id.in_(client_ids)).all()} if client_ids else {}
    creators = {u.id: u for u in apply_company_scope(db.query(User), User, current_user).filter(User.id.in_(creator_ids)).all()} if creator_ids else {}

    result = []
    for inv in invoices:
        client = clients.get(inv.client_id)
        creator = creators.get(inv.created_by_id)
        result.append({
            "id": inv.id,
            "client": client.name if client else "Unknown",
            "amount": float(inv.total or 0),
            "status": inv.status,
            "date": inv.issued_date.strftime("%Y-%m-%d") if inv.issued_date else None,
            "salesperson": creator.full_name if creator else "Unknown"
        })
    
    return {"sales": result, "total": total, "skip": skip, "limit": limit}


@router.get("/sales/{sale_id}")
def get_sale_detail(
    sale_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_purchase)
):
    """Get detailed sale/invoice information for approval"""
    invoice = apply_company_scope(db.query(Invoice), Invoice, current_user).filter(Invoice.id == sale_id).first()
    if not invoice:
        raise HTTPException(status_code=404, detail="Sale not found")
    ensure_company_access(invoice, current_user)
    
    client = apply_company_scope(db.query(Client), Client, current_user).filter(Client.id == invoice.client_id).first()
    creator = apply_company_scope(db.query(User), User, current_user).filter(User.id == invoice.created_by_id).first() if invoice.created_by_id else None
    items = db.query(InvoiceItem).filter(InvoiceItem.invoice_id == sale_id).all()
    
    return {
        "id": invoice.id,
        "number": invoice.invoice_number,
        "client": {
            "name": client.name if client else "Unknown",
            "email": client.email if client else None
        },
        "deal": {
            "amount": invoice.total,
            "subtotal": invoice.subtotal,
            "tax": invoice.tax,
            "discount": invoice.discount,
            "items": [{"description": i.description, "quantity": i.quantity, "total": i.total} for i in items]
        },
        "salesperson": {
            "name": creator.full_name if creator else "Unknown"
        },
        "status": invoice.status
    }


@router.post("/sales/{sale_id}/approve")
def approve_sale(
    sale_id: int,
    notes: Optional[str] = Query(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_purchase)
):
    """Approve a sale/invoice"""
    invoice = _locked_invoice(db, current_user, sale_id, "Sale not found")
    _ensure_waiting_for_approval(invoice)
    ensure_not_negative(invoice)

    _assign_final_number(db, invoice)
    date_invoice(db, invoice)

    invoice.status = InvoiceStatus.PENDING  # Move from Draft to Pending (sent to client)

    # Notify invoice creator (usually sales/manager) that purchase approved it for sending.
    if invoice.created_by_id:
        send_notification(
            db,
            invoice.created_by_id,
            title=f"Invoice approved: {invoice.invoice_number or f'#{invoice.id}'}",
            message=f"Purchase department approved your invoice. It is now Pending.",
            type="success",
            link=f"/sales/invoices/{invoice.id}",
            category="approvals",
            dedupe_window_seconds=60,
            dedupe_match_message=False,
            skip_if_unread_duplicate=True,
        )
    db.commit()

    return {
        "message": f"Sale {sale_id} approved successfully",
        "status": "Pending",
        "approved_at": datetime.now(timezone.utc).isoformat()
    }


@router.post("/sales/{sale_id}/reject")
def reject_sale(
    sale_id: int,
    reason: str = Query(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_purchase)
):
    """Reject a sale/invoice"""
    invoice = _locked_invoice(db, current_user, sale_id, "Sale not found")
    _ensure_waiting_for_approval(invoice)
    
    invoice.status = InvoiceStatus.CANCELLED  # Rejected invoices are marked as cancelled
    return_stock(db, invoice, current_user.id)
    if not hasattr(invoice, 'notes') or not invoice.notes:
        invoice.notes = f"Rejected by purchase dept: {reason}"
    else:
        invoice.notes = f"{invoice.notes}\n[Rejected: {reason}]"

    if invoice.created_by_id:
        send_notification(
            db,
            invoice.created_by_id,
            title=f"Invoice rejected: {invoice.invoice_number or f'#{invoice.id}'}",
            message=f"Purchase rejected your invoice. Reason: {reason}",
            type="error",
            link=f"/sales/invoices/{invoice.id}",
            category="approvals",
            dedupe_window_seconds=60,
            dedupe_match_message=False,
            skip_if_unread_duplicate=True,
        )
    db.commit()

    return {
        "message": f"Sale {sale_id} rejected",
        "reason": reason,
        "rejected_at": datetime.now(timezone.utc).isoformat()
    }


# ===============================
# Invoices Management
# ===============================

@router.get("/invoices")
def list_invoices(
    status: Optional[str] = Query(None),
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_purchase)
):
    """List all invoices (paginated list with summary)."""
    base_query = apply_company_scope(db.query(Invoice), Invoice, current_user)
    
    filtered_query = base_query
    if status:
        filtered_query = filtered_query.filter(Invoice.status == status.title())
    
    total = filtered_query.count()
    invoices = filtered_query.order_by(Invoice.created_at.desc()).offset(skip).limit(limit).all()
    
    client_ids = {inv.client_id for inv in invoices if inv.client_id}
    creator_ids = {inv.created_by_id for inv in invoices if inv.created_by_id}
    
    clients = {c.id: c for c in apply_company_scope(db.query(Client), Client, current_user).filter(Client.id.in_(client_ids)).all()} if client_ids else {}
    creators = {u.id: u for u in apply_company_scope(db.query(User), User, current_user).filter(User.id.in_(creator_ids)).all()} if creator_ids else {}

    result = []
    for inv in invoices:
        client = clients.get(inv.client_id)
        creator = creators.get(inv.created_by_id)
        result.append({
            "id": inv.id,
            "number": inv.invoice_number,
            "client": client.name if client else "Unknown",
            "amount": inv.total,
            "status": inv.status.lower(),
            "issued": inv.issued_date.strftime("%Y-%m-%d") if inv.issued_date else None,
            "due": inv.due_date.strftime("%Y-%m-%d") if inv.due_date else None,
            "paid_at": inv.paid_date.strftime("%Y-%m-%d") if inv.paid_date else None,
            "sales_rep_name": creator.full_name if creator else "System"
        })
    
    summary = {
        "paid": base_query.filter(Invoice.status == "Paid").count(),
        "pending": base_query.filter(Invoice.status == "Pending").count(),
        "overdue": base_query.filter(Invoice.status == "Overdue").count(),
        "draft": base_query.filter(Invoice.status == "Draft").count(),
        "total_outstanding": base_query.filter(Invoice.status.in_(["Pending", "Overdue"])).with_entities(func.sum(Invoice.total)).scalar() or 0
    }
    
    return {"invoices": result, "summary": summary, "total": total, "skip": skip, "limit": limit}


@router.post("/invoices")
def create_invoice(
    body: InvoiceCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_purchase)
):
    """Create a new invoice from purchase department"""
    if current_user.company_id is None:
        raise HTTPException(status_code=403, detail="Platform Admin cannot create invoices")
    if not body.items:
        raise HTTPException(status_code=400, detail="At least one line item is required")
    if body.tax is not None and body.tax < 0:
        raise HTTPException(status_code=400, detail="tax must be >= 0")
    if body.discount < 0:
        raise HTTPException(status_code=400, detail="discount must be >= 0")
    if body.due_days < 0:
        raise HTTPException(status_code=400, detail="due_days must be >= 0")
    for item in body.items:
        if item.quantity <= 0:
            raise HTTPException(status_code=400, detail="Quantity must be greater than zero for all line items")
        if (item.unit_price or 0) < 0:
            raise HTTPException(status_code=400, detail="Unit price cannot be negative")
    
    # Validate client
    client = apply_company_scope(db.query(Client), Client, current_user).filter(Client.id == body.client_id).first()
    if not client:
        raise HTTPException(status_code=404, detail="Client not found")
    
    import uuid
    inv_number = f"DRAFT-{uuid.uuid4().hex[:8].upper()}"
    
    settings = db.query(CompanySettings).filter(CompanySettings.company_id == current_user.company_id).first()
    tax_rate = company_tax_rate(settings)

    # Purchase invoices take nothing out of stock, so a line never records a stock item.
    try:
        validate_price_book_id(db, current_user.company_id, body.price_book_id)
        lines = resolve_sale_lines(
            db,
            company_id=current_user.company_id,
            items=body.items,
            company_tax_rate=tax_rate,
            price_book_id=body.price_book_id,
        )
        subtotal = sum((line.line_amount for line in lines), Decimal("0"))
        discount_amount = check_discount(body.discount, subtotal)
        line_taxes = discounted_line_taxes([(line.line_amount, line.tax_rate) for line in lines], discount_amount)
        gst = compute_gst(
            subtotal=subtotal,
            rate_percent=tax_rate,
            seller_gstin=getattr(settings, "gst_number", None) if settings else None,
            buyer_gstin=getattr(client, "gstin", None),
            tax_override=body.tax if body.tax is not None else sum(line_taxes),
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc))
    tax_amount = Decimal(str(gst.tax))
    total = subtotal + tax_amount - discount_amount
    
    today = datetime.now(timezone.utc).date()
    due_date = today + timedelta(days=body.due_days)
    
    invoice = Invoice(
        company_id=current_user.company_id,
        invoice_number=inv_number,
        client_id=body.client_id,
        subtotal=subtotal,
        tax=tax_amount,
        discount=discount_amount,
        total=total,
        status=InvoiceStatus.DRAFT,
        issued_date=today,
        due_date=due_date,
        notes=body.notes,
        created_by_id=current_user.id,
        cgst=gst.cgst,
        sgst=gst.sgst,
        igst=gst.igst,
        seller_gstin=gst.seller_gstin,
        buyer_gstin=gst.buyer_gstin,
        place_of_supply=gst.place_of_supply,
        tax_mode=gst.tax_mode,
    )
    db.add(invoice)
    db.flush()
    
    # Add line items
    for line, line_tax_amount in zip(lines, line_taxes):
        db.add(InvoiceItem(
            company_id=current_user.company_id,
            invoice_id=invoice.id,
            description=line.description,
            quantity=line.quantity,
            unit_price=line.unit_price,
            total=line.line_amount,
            hsn=line.hsn,
            product_id=line.product_id,
            tax_rate=line.tax_rate,
            tax=line_tax_amount,
        ))
    
    db.commit()
    db.refresh(invoice)
    
    return {
        "id": invoice.id,
        "number": inv_number,
        "total": float(total),
        "status": "Draft",
        "message": f"Invoice {inv_number} created successfully"
    }


@router.get("/invoices/{invoice_id}")
def get_invoice_detail(
    invoice_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_purchase)
):
    """Get detailed invoice information"""
    invoice = apply_company_scope(db.query(Invoice), Invoice, current_user).filter(Invoice.id == invoice_id).first()
    if not invoice:
        raise HTTPException(status_code=404, detail="Invoice not found")
    ensure_company_access(invoice, current_user)
    
    client = apply_company_scope(db.query(Client), Client, current_user).filter(Client.id == invoice.client_id).first()
    items = db.query(InvoiceItem).filter(InvoiceItem.invoice_id == invoice_id).all()
    
    return {
        "id": invoice.id,
        "number": invoice.invoice_number,
        "client": {
            "name": client.name if client else "Unknown",
            "email": client.email if client else None,
            "address": client.address if client else None
        },
        "items": [
            {
                "description": i.description,
                "quantity": i.quantity,
                "unit_price": i.unit_price,
                "total": i.total,
                "hsn": i.hsn,
            }
            for i in items
        ],
        "subtotal": invoice.subtotal,
        "tax": invoice.tax,
        "discount": invoice.discount,
        "cgst": invoice.cgst,
        "sgst": invoice.sgst,
        "igst": invoice.igst,
        "tax_mode": invoice.tax_mode,
        "seller_gstin": invoice.seller_gstin,
        "buyer_gstin": invoice.buyer_gstin,
        "place_of_supply": invoice.place_of_supply,
        "total": invoice.total,
        "status": invoice.status,
        "issued": invoice.issued_date.strftime("%Y-%m-%d") if invoice.issued_date else None,
        "due": invoice.due_date.strftime("%Y-%m-%d") if invoice.due_date else None,
        "paid_at": invoice.paid_date.strftime("%Y-%m-%d") if invoice.paid_date else None,
        "online_payment": online_payment_mode(),
        "share_active": bool(invoice.share_token_hash),
        "share_created_at": invoice.share_created_at.isoformat() if invoice.share_created_at else None,
    }


@router.post("/invoices/{invoice_id}/send", response_model=MessageResponse)
def send_invoice(
    invoice_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_purchase)
):
    """Email the invoice to the client. A draft is numbered and moves to Pending only if the email goes."""
    invoice = _locked_invoice(db, current_user, invoice_id)
    _ensure_open(invoice)
    ensure_not_negative(invoice)
    client = apply_company_scope(db.query(Client), Client, current_user).filter(Client.id == invoice.client_id).first()

    try:
        if _status(invoice) == InvoiceStatus.DRAFT.value:
            _assign_final_number(db, invoice)
            invoice.status = InvoiceStatus.PENDING
            invoice.issued_date = datetime.now(timezone.utc).date()
        date_invoice(db, invoice)
        address = email_invoice(db, invoice, client)
    except HTTPException:
        db.rollback()
        raise
    number = invoice.invoice_number
    db.commit()

    return {"message": f"Invoice {number} emailed to {address}"}


@router.post("/invoices/{invoice_id}/mark-paid", response_model=MessageResponse)
def mark_invoice_paid(
    invoice_id: int,
    payment_date: str = Query(...),
    payment_method: str = Query("bank_transfer"),
    reference: Optional[str] = Query(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_purchase)
):
    """Mark invoice as paid and auto-record in payments_received ledger"""
    invoice = _locked_invoice(db, current_user, invoice_id)
    _ensure_open(invoice)
    if _status(invoice) == InvoiceStatus.DRAFT.value:
        raise HTTPException(status_code=400, detail="This invoice is still a draft. Approve or send it first.")
    ensure_not_negative(invoice)

    # Update invoice status
    invoice.status = InvoiceStatus.PAID
    invoice.paid_date = datetime.strptime(payment_date, "%Y-%m-%d").date()
    invoice.payment_method = payment_method
    invoice.payment_reference = reference
    
    # Auto-record in payments_received ledger
    client = apply_company_scope(db.query(Client), Client, current_user).filter(Client.id == invoice.client_id).first()
    client_name = client.name if client else "Unknown"
    
    METHOD_LABELS = {
        "bank_transfer": "Bank Transfer",
        "upi": "UPI",
        "cash": "Cash",
        "cheque": "Cheque",
    }
    
    ledger_entry = LedgerEntry(
        company_id=invoice.company_id,
        ledger_slug="payments_received",
        data={
            "date": payment_date,
            "party_name": client_name,
            "mode": METHOD_LABELS.get(payment_method, payment_method),
            "reference": reference or "",
            "amount": float(invoice.total or 0),
            "invoice_no": invoice.invoice_number or "",
            "remarks": f"Auto-recorded from Invoice #{invoice.invoice_number}"
        },
        created_by=current_user.id
    )
    db.add(ledger_entry)
    
    db.commit()
    
    return {"message": f"Invoice {invoice_id} marked as paid and recorded in ledger"}



@router.post("/invoices/{invoice_id}/send-reminder", response_model=MessageResponse)
def send_payment_reminder(
    invoice_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_purchase)
):
    """Email the client a reminder for an unpaid invoice."""
    invoice = apply_company_scope(db.query(Invoice), Invoice, current_user).filter(Invoice.id == invoice_id).first()
    if not invoice:
        raise HTTPException(status_code=404, detail="Invoice not found")
    ensure_company_access(invoice, current_user)
    _ensure_open(invoice)
    if _status(invoice) == InvoiceStatus.DRAFT.value:
        raise HTTPException(status_code=400, detail="This invoice has not been sent yet")

    client = apply_company_scope(db.query(Client), Client, current_user).filter(Client.id == invoice.client_id).first()
    address = email_invoice(db, invoice, client, reminder=True)

    return {"message": f"Payment reminder emailed to {address}"}


# ===============================
# Purchase Monitoring
# ===============================

@router.get("/monitoring")
def get_purchase_monitoring(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_purchase)
):
    """Get purchase department monitoring and analytics"""
    inv_q = apply_company_scope(db.query(Invoice), Invoice, current_user)
    
    # Invoice stats
    overdue_count = inv_q.filter(Invoice.status == "Overdue").count()
    overdue_amount = inv_q.filter(Invoice.status == "Overdue").with_entities(func.sum(Invoice.total)).scalar() or 0
    pending_count = inv_q.filter(Invoice.status == "Pending").count()
    pending_amount = inv_q.filter(Invoice.status == "Pending").with_entities(func.sum(Invoice.total)).scalar() or 0
    paid_count = inv_q.filter(Invoice.status == "Paid").count()
    paid_amount = inv_q.filter(Invoice.status == "Paid").with_entities(func.sum(Invoice.total)).scalar() or 0
    draft_count = inv_q.filter(Invoice.status == "Draft").count()
    total_invoices = inv_q.count()
    
    # Build alerts dynamically
    alerts = []
    if overdue_count > 0:
        alerts.append({
            "id": 1, "type": "invoice", "severity": "High",
            "title": f"{overdue_count} invoices overdue",
            "message": f"{overdue_count} invoices overdue totaling ₹{float(overdue_amount):,.0f}",
            "category": "Finance", "detected": "Now",
            "evidence": [f"₹{float(overdue_amount):,.0f} outstanding"]
        })
    if pending_count > 3:
        alerts.append({
            "id": 2, "type": "invoice", "severity": "Medium",
            "title": f"{pending_count} invoices pending settlement",
            "message": f"High volume of pending invoices ({pending_count})",
            "category": "Operations", "detected": "Now",
            "evidence": [f"{pending_count} pending invoices"]
        })
    if draft_count > 0:
        alerts.append({
            "id": 3, "type": "invoice", "severity": "Low",
            "title": f"{draft_count} draft invoices need attention",
            "message": f"{draft_count} invoices still in draft status",
            "category": "Workflow", "detected": "Now",
            "evidence": [f"{draft_count} unsent drafts"]
        })
    
    # Dynamic risk trend (last 7 days of invoice activity)
    risk_trend = []
    day_names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    for i in range(6, -1, -1):
        d = datetime.now(timezone.utc) - timedelta(days=i)
        day_count = inv_q.filter(
            func.date(Invoice.created_at) == d.date()
        ).count()
        risk_trend.append({"date": day_names[d.weekday()], "value": day_count})
    
    # Determine trend direction
    trend_direction = "stable"
    if overdue_count > 0:
        trend_direction = "worsening"
    elif paid_count > pending_count:
        trend_direction = "improving"
    
    # Operational metrics
    settlement_rate = round((paid_count / total_invoices * 100), 1) if total_invoices > 0 else 0
    
    return {
        "alerts": alerts,
        "metrics": {
            "pending_invoices": pending_count,
            "overdue_invoices": overdue_count,
            "overdue_amount": float(overdue_amount),
            "paid_amount": float(paid_amount),
            "pending_amount": float(pending_amount),
            "total_invoices": total_invoices,
            "settlement_rate": settlement_rate
        },
        "risk_trend": risk_trend,
        "summary": {
            "trendDirection": trend_direction
        }
    }

