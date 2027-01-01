"""What an invoice comes to. Every path that makes or shows one goes through here."""
import re
from datetime import datetime, timedelta
from decimal import Decimal, ROUND_HALF_UP

from fastapi import HTTPException
from sqlalchemy.orm import Session

from app.models.core.company_settings import CompanySettings
from app.models.finance.invoice import Invoice
from app.services.finance.gst import line_tax
from app.utils.india_time import india_date

_PAISA = Decimal("0.01")
DEFAULT_TAX_RATE = 18.0


def company_tax_rate(settings: CompanySettings | None) -> float:
    """A configured 0 means no tax; the default is only for a company that has set nothing."""
    if settings is None or settings.tax_rate is None:
        return DEFAULT_TAX_RATE
    return float(settings.tax_rate)


def payment_term_days(settings: CompanySettings | None) -> int:
    """The days in the company's terms ("Net 15 days"), 30 where they name none."""
    terms = ((settings.payment_terms if settings else None) or "").lower()
    if "receipt" in terms:
        return 0
    days = re.search(r"\d{1,3}", terms)
    return int(days.group()) if days else 30


def date_invoice(db: Session, invoice: Invoice) -> None:
    """Give an invoice whatever date it is missing."""
    if invoice.issued_date is None:
        invoice.issued_date = india_date(datetime.utcnow())
    if invoice.due_date is None:
        settings = db.query(CompanySettings).filter(CompanySettings.company_id == invoice.company_id).first()
        invoice.due_date = invoice.issued_date + timedelta(days=payment_term_days(settings))


def to_paise(value) -> Decimal:
    return Decimal(str(value or 0)).quantize(_PAISA, rounding=ROUND_HALF_UP)


def check_discount(discount, subtotal) -> Decimal:
    """A discount comes off before tax, so it can be no more than the subtotal."""
    value = to_paise(discount)
    if value < 0:
        raise HTTPException(status_code=400, detail="discount must be >= 0")
    if value > to_paise(subtotal):
        raise HTTPException(status_code=400, detail="Discount cannot be more than the subtotal")
    return value


def apportion_discount(amounts: list, discount) -> list[Decimal]:
    """Each line's share of an invoice discount, pro rata to its amount. The shares add up exactly."""
    amounts = [to_paise(a) for a in amounts]
    discount = to_paise(discount)
    whole = sum(amounts, Decimal("0"))
    if not discount or not whole:
        return [Decimal("0.00")] * len(amounts)
    shares, running, given = [], Decimal("0"), Decimal("0")
    for amount in amounts:
        running += amount
        due = to_paise(discount * running / whole)
        shares.append(due - given)
        given = due
    return shares


def discounted_line_taxes(lines: list[tuple], discount) -> list[float]:
    """Tax on each (amount, rate) line once its share of the discount is off."""
    shares = apportion_discount([amount for amount, _ in lines], discount)
    return [line_tax(to_paise(amount) - share, rate) for (amount, rate), share in zip(lines, shares)]


def stored_discount_shares(invoice: Invoice, items: list) -> list[Decimal] | None:
    """The shares a saved invoice was taxed on. None where its tax was worked out before the
    discount, as invoices made before discounts came off first were."""
    shares = apportion_discount([item.total for item in items], invoice.discount)
    if not invoice.discount:
        return shares
    taxed = discounted_line_taxes([(item.total, item.tax_rate or 0) for item in items], invoice.discount)
    matches = all(item.tax_rate is not None for item in items) and all(
        to_paise(item.tax) == to_paise(tax) for item, tax in zip(items, taxed)
    )
    return shares if items and matches else None


def ensure_not_negative(invoice: Invoice) -> None:
    if (invoice.total or 0) < 0:
        raise HTTPException(
            status_code=400, detail="This invoice has a negative total. Reject it and raise a correct one."
        )
