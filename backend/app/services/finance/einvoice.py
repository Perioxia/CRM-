"""India e-invoice IRN: stub SHA-256 (6.16) or live NIC/IRP when configured (7.6)."""
import hashlib
import json
from datetime import datetime, timezone
from decimal import Decimal

from fastapi import HTTPException
from sqlalchemy.orm import Session

from app.config import is_production
from app.models.core.company_settings import CompanySettings
from app.models.finance.invoice import Invoice, InvoiceItem
from app.services.finance.einvoice_settings import decrypt_creds, live_configured
from app.services.finance.einvoice_transport import EinvoicePushError, auth_token, generate_live_irn
from app.services.finance.invoice_totals import stored_discount_shares


def _money(value) -> float:
    return float(Decimal(str(value or 0)).quantize(Decimal("0.01")))


def irp_payload(invoice: Invoice, items: list[InvoiceItem]) -> dict:
    issued = invoice.issued_date.isoformat() if invoice.issued_date else datetime.now(timezone.utc).date().isoformat()
    # An invoice taxed before its discount carries the discount in ValDtls instead of on its lines.
    shares = stored_discount_shares(invoice, items)
    line_shares = shares if shares is not None else [Decimal("0")] * len(items)
    return {
        "Version": "1.1",
        "TranDtls": {"TaxSch": "GST", "SupTyp": "B2B"},
        "DocDtls": {"Typ": "INV", "No": invoice.invoice_number, "Dt": issued},
        "SellerDtls": {"Gstin": invoice.seller_gstin},
        "BuyerDtls": {"Gstin": invoice.buyer_gstin, "Pos": invoice.place_of_supply},
        "ItemList": [
            {
                "SlNo": str(i),
                "Desc": item.description,
                "HsnCd": item.hsn or "",
                "Qty": int(item.quantity or 0),
                "UnitPrice": _money(item.unit_price),
                "TotAmt": _money(item.total),
                "Discount": _money(share),
                "AssAmt": _money(Decimal(str(item.total or 0)) - share),
            }
            for i, (item, share) in enumerate(zip(items, line_shares), start=1)
        ],
        "ValDtls": {
            "AssVal": _money(Decimal(str(invoice.subtotal or 0)) - sum(line_shares)),
            "Discount": _money(invoice.discount if shares is None else 0),
            "CgstVal": _money(invoice.cgst),
            "SgstVal": _money(invoice.sgst),
            "IgstVal": _money(invoice.igst),
            "TotInvVal": _money(invoice.total),
        },
    }


def stub_irn(payload: dict) -> str:
    canonical = json.dumps(payload, sort_keys=True, separators=(",", ":"), ensure_ascii=True)
    return hashlib.sha256(canonical.encode("utf-8")).hexdigest()


def _settings(db: Session, company_id: int) -> CompanySettings | None:
    return db.query(CompanySettings).filter(CompanySettings.company_id == company_id).first()


def _parse_ack_date(value: str | None) -> datetime:
    if not value:
        return datetime.now(timezone.utc)
    for fmt in ("%Y-%m-%d %H:%M:%S", "%Y-%m-%dT%H:%M:%S", "%d/%m/%Y %H:%M:%S", "%Y-%m-%d"):
        try:
            return datetime.strptime(value[:19], fmt).replace(tzinfo=timezone.utc)
        except ValueError:
            continue
    return datetime.now(timezone.utc)


def einvoice_mode(db: Session, company_id: int) -> str | None:
    """"live" with NIC/IRP credentials, "test" for a made-up IRN outside production, otherwise None."""
    if live_configured(_settings(db, company_id)):
        return "live"
    return None if is_production() else "test"


def is_test_irn(invoice: Invoice) -> bool:
    # A made-up IRN stands in for its own signed QR; the IRP always signs one.
    return bool(invoice.irn) and invoice.signed_qr == invoice.irn


def visible_irn(invoice: Invoice) -> str | None:
    """The IRN that may be shown or printed."""
    if is_test_irn(invoice) and is_production():
        return None
    return invoice.irn


def irn_fields(invoice: Invoice) -> dict:
    irn = visible_irn(invoice)
    return {
        "irn": irn,
        "ack_no": invoice.ack_no if irn else None,
        "ack_date": invoice.ack_date.isoformat() if irn and invoice.ack_date else None,
        "irn_test": bool(irn) and is_test_irn(invoice),
    }


def generate_irn(db: Session, invoice: Invoice) -> tuple[Invoice, str]:
    mode = einvoice_mode(db, invoice.company_id)

    if not (invoice.seller_gstin and invoice.buyer_gstin):
        raise HTTPException(status_code=400, detail="Seller and buyer GSTIN required for e-invoice")
    # A test IRN is replaced once real credentials exist.
    if visible_irn(invoice) and not (is_test_irn(invoice) and mode == "live"):
        return invoice, "stub" if is_test_irn(invoice) else "live"
    if mode is None:
        raise HTTPException(
            status_code=503,
            detail="E-invoicing is not set up. Add the NIC/IRP credentials in Settings to generate an IRN.",
        )

    items = db.query(InvoiceItem).filter(InvoiceItem.invoice_id == invoice.id).all()
    payload = irp_payload(invoice, items)

    if mode == "live":
        creds = decrypt_creds(_settings(db, invoice.company_id))
        try:
            token = auth_token(
                creds["base_url"],
                gstin=invoice.seller_gstin,
                username=creds["username"],
                password=creds["password"],
                client_id=creds["client_id"],
                client_secret=creds["client_secret"],
            )
            result = generate_live_irn(creds["base_url"], token=token, payload=payload)
        except EinvoicePushError as exc:
            raise HTTPException(status_code=502, detail=str(exc)) from exc

        invoice.irn = result["irn"]
        invoice.ack_no = result["ack_no"] or datetime.now(timezone.utc).strftime("%Y%m%d") + f"{invoice.id:08d}"
        invoice.ack_date = _parse_ack_date(result.get("ack_date"))
        invoice.signed_qr = result.get("signed_qr")
        db.commit()
        db.refresh(invoice)
        return invoice, "live"

    invoice.irn = stub_irn(payload)
    now = datetime.now(timezone.utc)
    invoice.ack_date = now
    invoice.ack_no = now.strftime("%Y%m%d") + f"{invoice.id:08d}"
    invoice.signed_qr = invoice.irn
    db.commit()
    db.refresh(invoice)
    return invoice, "stub"
