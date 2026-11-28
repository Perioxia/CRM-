"""Stored times must not depend on the Postgres server's timezone.

Most DateTime columns are naive and the app treats them as UTC (isoformat_utc). If the session
timezone is anything else, Postgres shifts aware datetimes and now() into that zone before dropping
the offset, so an IST server stores 10:00 UTC as 15:30. Every ORM transaction must run in UTC.
"""

from datetime import datetime, timezone

import pytest
from sqlalchemy import create_engine, text
from sqlalchemy.orm import sessionmaker

from tests.conftest import PG_TEST_URL

pytestmark = pytest.mark.skipif(not PG_TEST_URL, reason="CRM_PG_TEST_URL not set")


@pytest.fixture
def ist_session():
    engine = create_engine(
        PG_TEST_URL.replace("postgresql://", "postgresql+psycopg://", 1),
        connect_args={"options": "-c timezone=Asia/Kolkata"},
    )
    with engine.connect() as conn:
        assert conn.execute(text("SHOW timezone")).scalar() == "Asia/Kolkata"
    session = sessionmaker(bind=engine)()
    try:
        yield session
    finally:
        session.close()
        engine.dispose()


def test_orm_transactions_run_in_utc_on_a_non_utc_server(ist_session):
    assert ist_session.execute(text("SHOW timezone")).scalar() == "UTC"


def test_aware_utc_datetime_round_trips_through_a_naive_column(ist_session):
    sent = datetime(2026, 9, 21, 10, 0, tzinfo=timezone.utc)
    stored = ist_session.execute(
        text("SELECT CAST(:t AS timestamp without time zone)"), {"t": sent}
    ).scalar()
    assert stored == datetime(2026, 9, 21, 10, 0)


def test_server_now_in_a_naive_column_is_utc_wall_clock(ist_session):
    stored = ist_session.execute(text("SELECT CAST(now() AS timestamp without time zone)")).scalar()
    utc_now = datetime.now(timezone.utc).replace(tzinfo=None)
    assert abs((stored - utc_now).total_seconds()) < 120
