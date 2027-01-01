from decimal import Decimal
from typing import Optional

from fastapi import HTTPException

# Money columns are NUMERIC(12, 2).
MAX_MONEY = Decimal("9999999999.99")


def ensure_money_fits(value: Optional[Decimal], field: str) -> None:
    if value is not None and value > MAX_MONEY:
        raise HTTPException(status_code=400, detail=f"{field} is too large")
