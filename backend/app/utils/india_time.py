"""The Indian calendar day. Times are stored as naive UTC."""
from datetime import date, datetime, time, timedelta

IST_OFFSET = timedelta(hours=5, minutes=30)


def india_date(now: datetime) -> date:
    return (now + IST_OFFSET).date()


def india_day(now: datetime) -> tuple[datetime, datetime]:
    """Start and end of the Indian day holding `now`, both naive UTC."""
    start = datetime.combine(india_date(now), time.min) - IST_OFFSET
    return start, start + timedelta(days=1)
