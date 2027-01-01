"""Emails an invoice to its client with the PDF attached. Anything that stops it is an HTTP error."""
from html import escape
from typing import Optional

from fastapi import HTTPException
from sqlalchemy.orm import Session

from app.models.core.company_settings import CompanySettings
from app.models.finance.invoice import Invoice
from app.models.sales.client import Client
from app.services.finance.invoice_pdf import build_invoice_pdf
from app.utils.email_service import is_configured, send_email_with_attachments


def email_invoice(db: Session, invoice: Invoice, client: Optional[Client], *, reminder: bool = False) -> str:
    """Returns the address it went to."""
    address = ((client.email if client else None) or "").strip()
    if not address:
        raise HTTPException(status_code=400, detail="This client has no email address. Add one to the client and try again.")
    if not is_configured():
        raise HTTPException(status_code=503, detail="Email is not set up on this server, so nothing was sent.")

    company = db.query(CompanySettings).filter(CompanySettings.company_id == invoice.company_id).first()
    seller = (company.company_name if company else None) or invoice.company.name
    number = invoice.invoice_number or str(invoice.id)
    amount = f"INR {invoice.total or 0:,.2f}"
    due = f", due on {invoice.due_date:%d %B %Y}" if invoice.due_date else ""
    if reminder:
        subject = f"Payment reminder: invoice {number} from {seller}"
        message = (f"This is a reminder that payment of {amount} for invoice {number}{due}, is still outstanding. "
                   "The invoice is attached. If you have already paid, please ignore this message.")
    else:
        subject = f"Invoice {number} from {seller}"
        message = f"Please find attached invoice {number} for {amount}{due}."

    filename = "".join(c if c.isalnum() or c in "-_." else "_" for c in number)
    sent = send_email_with_attachments(
        to_email=address,
        subject=subject,
        html_content=f"<p>Dear {escape(client.name)},</p><p>{escape(message)}</p><p>{escape(seller)}</p>",
        attachments=[(f"{filename}.pdf", build_invoice_pdf(db, invoice), "application/pdf")],
    )
    if not sent:
        raise HTTPException(status_code=502, detail="The email could not be sent. Please try again.")
    return address
