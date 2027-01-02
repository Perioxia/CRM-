"""GST tax invoice PDF (no extra pip deps)."""
from decimal import Decimal

from sqlalchemy.orm import Session

from app.models.core.company_settings import CompanySettings
from app.models.finance.invoice import Invoice, InvoiceItem
from app.models.sales.client import Client
from app.services.finance.einvoice import is_test_irn, visible_irn
from app.services.finance.invoice_totals import stored_discount_shares
from app.services.sales.quote_pdf import multi_page_pdf, wrap_line


def _money(value) -> str:
    return f"INR {Decimal(str(value or 0)).quantize(Decimal('0.01'))}"


def _date(value) -> str:
    return value.strftime("%d %B %Y") if value else "-"


def build_invoice_pdf(db: Session, invoice: Invoice) -> bytes:
    settings = db.query(CompanySettings).filter(CompanySettings.company_id == invoice.company_id).first()
    seller_name = (settings.company_name if settings else None) or "Seller"
    client = db.query(Client).filter(Client.id == invoice.client_id, Client.company_id == invoice.company_id).first()
    items = db.query(InvoiceItem).filter(InvoiceItem.invoice_id == invoice.id).order_by(InvoiceItem.id).all()
    lines = [
        "TAX INVOICE",
        seller_name,
        f"Invoice {invoice.invoice_number}",
        *wrap_line(f"Bill to: {client.name if client else '-'}"),
        f"Issue date: {_date(invoice.issued_date)}",
        f"Due date: {_date(invoice.due_date)}",
        f"Seller GSTIN: {invoice.seller_gstin or '-'}",
        f"Buyer GSTIN: {invoice.buyer_gstin or '-'}",
        f"Place of supply: {invoice.place_of_supply or '-'}",
        f"Tax mode: {invoice.tax_mode or '-'}",
        "",
        "Items (HSN)",
    ]
    for item in items:
        lines.extend(wrap_line(f"{item.description} HSN {item.hsn or '-'} x{item.quantity} {_money(item.total)}"))
    shares = stored_discount_shares(invoice, items)
    discount = [f"Discount {_money(invoice.discount)}"] if invoice.discount else []
    before_tax = discount and shares is not None
    lines.extend(["", f"Subtotal {_money(invoice.subtotal)}"])
    if before_tax:
        lines.extend([*discount, f"Taxable value {_money(invoice.subtotal - sum(shares))}"])
    lines.extend([
        f"CGST {_money(invoice.cgst)}",
        f"SGST {_money(invoice.sgst)}",
        f"IGST {_money(invoice.igst)}",
        f"Tax {_money(invoice.tax)}",
        *([] if before_tax else discount),
        f"Total {_money(invoice.total)}",
    ])
    if visible_irn(invoice):
        label = "TEST IRN (not registered with the government)" if is_test_irn(invoice) else "IRN"
        lines.extend(["", f"{label} {invoice.irn}"])
        if invoice.ack_no:
            lines.append(f"Ack No {invoice.ack_no}")
    return multi_page_pdf(lines)
