"""One company's "run now" must not send another company's reminders or reports."""
from datetime import datetime
from unittest.mock import patch

import pytest

from app.models.core.enums import TaskStatus
from app.models.sales.task import Task
from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


@pytest.fixture(autouse=True)
def _reset_auth():
    auth_limiter._buckets.clear()
    yield


def _company(db, code):
    company = create_company(db, name=f"Co {code}", company_code=code)
    admin = create_active_user(db, email=f"admin@{code.lower()}.com", role="admin", company_id=company.id)
    task = Task(
        company_id=company.id, title=f"Task {code}", assigned_to_id=admin.id,
        due_date=datetime.utcnow(), status=TaskStatus.PENDING,
    )
    db.add(task)
    db.commit()
    return admin, task


@patch("app.services.sales.reminders.send_email", return_value=True)
def test_run_now_reminds_only_the_callers_company(mock_mail, client, db):
    admin_a, task_a = _company(db, "JTA")
    _, task_b = _company(db, "JTB")
    login_user(client, admin_a.email)

    resp = client.post("/api/reminders/run")

    assert resp.status_code == 200, resp.text
    assert resp.json()["tasks"] == 1
    db.refresh(task_a)
    db.refresh(task_b)
    assert task_a.reminded_at is not None
    assert task_b.reminded_at is None
    assert [c.args[0] for c in mock_mail.call_args_list] == [admin_a.email]
