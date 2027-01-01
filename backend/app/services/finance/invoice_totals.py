"""What an invoice comes to. Every path that makes or shows one goes through here."""
from decimal import Decimal, ROUND_HALF_UP

from fastapi import HTTPException

from app.models.finance.invoice import Invoice

_PAISA = Decimal("0.01")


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


def ensure_not_negative(invoice: Invoice) -> None:
    if (invoice.total or 0) < 0:
        raise HTTPException(
            status_code=400, detail="This invoice has a negative total. Reject it and raise a correct one."
        )
