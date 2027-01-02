"""Customer invoice checkout (Razorpay payment link or local stub)."""
import uuid
from datetime import datetime, timezone
from decimal import Decimal

from fastapi import HTTPException
from sqlalchemy.orm import Session

from app.config import is_production, settings
from app.models.core.enums import InvoiceStatus
from app.models.finance.invoice import Invoice
from app.models.finance.ledger import LedgerEntry
from app.models.sales.client import Client

# A draft waits for Purchase to approve it, so nothing is due on it yet.
_PAYABLE = {InvoiceStatus.PENDING.value, InvoiceStatus.OVERDUE.value}


def _status(invoice: Invoice) -> str:
    value = invoice.status
    return value.value if hasattr(value, "value") else str(value)


def invoice_is_payable(invoice: Invoice) -> bool:
    return _status(invoice) in _PAYABLE


def razorpay_keys_configured() -> bool:
    return bool((settings.RAZORPAY_KEY_ID or "").strip() and (settings.RAZORPAY_KEY_SECRET or "").strip())


def online_payment_mode() -> str | None:
    """"live" with gateway keys, "test" for the stand-in outside production, otherwise None."""
    if razorpay_keys_configured():
        return "live"
    return None if is_production() else "test"


def is_test_payment_url(url: str | None) -> bool:
    return str(url or "").startswith("/p/pay/")


def usable_payment_url(invoice: Invoice) -> str | None:
    """The link on file, unless it is a test link that may no longer be used."""
    url = getattr(invoice, "payment_url", None)
    if is_test_payment_url(url) and online_payment_mode() != "test":
        return None
    return url


def ensure_payment_url(db: Session, invoice: Invoice) -> str:
    if not invoice_is_payable(invoice):
        raise HTTPException(status_code=400, detail="Invoice is not payable")
    url = usable_payment_url(invoice)
    if url:
        return url
    if online_payment_mode() is None:
        raise HTTPException(status_code=503, detail="Online payment is not set up. Please pay the seller directly.")
    total = Decimal(str(invoice.total or 0))
    if total <= 0:
        raise HTTPException(status_code=400, detail="Invoice total must be greater than 0")
    if online_payment_mode() == "live":
        try:
            import razorpay
            client = razorpay.Client(auth=(settings.RAZORPAY_KEY_ID, settings.RAZORPAY_KEY_SECRET))
            paise = int((total * 100).quantize(Decimal("1")))
            link = client.payment_link.create({
                "amount": paise,
                "currency": "INR",
                "accept_partial": False,
                "description": invoice.invoice_number or f"Invoice {invoice.id}",
                "notes": {"crm_invoice_id": str(invoice.id)},
            })
            invoice.payment_url = link.get("short_url") or link.get("url")
            invoice.payment_reference = link.get("id")
        except HTTPException:
            raise
        except Exception as exc:
            raise HTTPException(status_code=502, detail="Payment provider failed") from exc
    else:
        token = uuid.uuid4().hex
        invoice.payment_url = f"/p/pay/{token}"
        invoice.payment_reference = token
    db.commit()
    db.refresh(invoice)
    return invoice.payment_url


def mark_invoice_paid(db: Session, invoice: Invoice, *, method: str = "razorpay", reference: str | None = None) -> Invoice:
    # Locked and re-read, so two payments arriving together record one ledger row.
    db.refresh(invoice, with_for_update=True)
    if _status(invoice) == InvoiceStatus.PAID.value:
        return invoice
    today = datetime.now(timezone.utc).date()
    invoice.status = InvoiceStatus.PAID
    invoice.paid_date = today
    invoice.payment_method = method
    if reference:
        invoice.payment_reference = reference
    client = db.query(Client).filter(Client.id == invoice.client_id).first()
    db.add(LedgerEntry(
        company_id=invoice.company_id,
        ledger_slug="payments_received",
        data={
            "date": today.isoformat(),
            "party_name": client.name if client else "Unknown",
            "mode": "Razorpay" if method == "razorpay" else method,
            "reference": reference or invoice.payment_reference or "",
            "amount": float(invoice.total or 0),
            "invoice_no": invoice.invoice_number or "",
            "remarks": f"Auto-recorded from Invoice #{invoice.invoice_number}",
        },
        created_by=invoice.created_by_id,
    ))
    from app.services.sales.outbound_webhooks import emit_event
    emit_event(db, invoice.company_id, "invoice.paid", {
        "id": invoice.id,
        "invoice_number": invoice.invoice_number,
        "total": str(invoice.total or 0),
    })
    return invoice


def mark_invoice_paid_by_id(db: Session, invoice_id: int, *, method: str = "razorpay", reference: str | None = None) -> None:
    try:
        iid = int(invoice_id)
    except (TypeError, ValueError):
        return
    invoice = db.query(Invoice).filter(Invoice.id == iid).first()
    if invoice is None:
        return
    mark_invoice_paid(db, invoice, method=method, reference=reference)


def ensure_test_payments_allowed() -> None:
    if online_payment_mode() != "test":
        raise HTTPException(status_code=403, detail="Test payments are not available. Please pay the seller directly.")


def complete_stub_pay(db: Session, pay_token: str) -> Invoice:
    ensure_test_payments_allowed()
    invoice = db.query(Invoice).filter(Invoice.payment_reference == pay_token).first()
    if invoice is None or not is_test_payment_url(invoice.payment_url):
        raise HTTPException(status_code=404, detail="not found")
    db.refresh(invoice, with_for_update=True)
    if _status(invoice) != InvoiceStatus.PAID.value and not invoice_is_payable(invoice):
        raise HTTPException(status_code=400, detail="Invoice is not payable")
    invoice = mark_invoice_paid(db, invoice, method="stub", reference=pay_token)
    db.commit()
    db.refresh(invoice)
    return invoice
