"""Bugs that only show once the periodic work runs unattended, every few minutes."""
from datetime import date, datetime, timedelta
from unittest.mock import patch

import httpx
import pytest

from app.models.core.company_settings import CompanySettings
from app.models.core.enums import TaskStatus
from app.models.sales.follow_up import FollowUp
from app.models.sales.lead import Lead
from app.models.sales.task import Task
from app.models.sales.whatsapp import WhatsAppTemplate
from app.services.sales.reminders import run_due_reminders
from tests.helpers.auth import create_active_user
from tests.helpers.factories import create_company


def _company(db, code):
    company = create_company(db, name=f"Co {code}", company_code=code)
    user = create_active_user(db, email=f"admin@{code.lower()}.com", role="admin", company_id=company.id)
    return company, user


def _whatsapp_follow_up(db, company, user):
    template = WhatsAppTemplate(
        company_id=company.id, name="Day 1", provider_template_id="t1", body="Hi", variable_keys="[]",
    )
    db.add(template)
    db.flush()
    db.add(CompanySettings(
        company_id=company.id, company_name="Co", whatsapp_api_key="k", whatsapp_source="919999999999",
        whatsapp_cadence_template_id=template.id,
    ))
    lead = Lead(company_id=company.id, name="Asha", phone="9876543210", created_by_id=user.id)
    db.add(lead)
    db.flush()
    item = FollowUp(
        company_id=company.id, lead_id=lead.id, scheduled_date=datetime.utcnow().date(),
        status="Pending", channel="whatsapp", created_by_id=user.id,
    )
    db.add(item)
    db.commit()
    return item


def _due_task(db, company, user, title="Call site"):
    task = Task(
        company_id=company.id, title=title, assigned_to_id=user.id,
        due_date=datetime.utcnow(), status=TaskStatus.PENDING,
    )
    db.add(task)
    db.commit()
    return task


@patch("app.services.sales.reminders.send_email", return_value=True)
@patch("app.services.sales.whatsapp.post_gupshup_template", return_value=(True, "ok"))
def test_whatsapp_follow_up_with_an_owner_is_sent_once(mock_post, _mail, db):
    company, user = _company(db, "WA1")
    _whatsapp_follow_up(db, company, user)
    run_due_reminders(db)
    assert mock_post.call_count == 1


@patch("app.services.sales.reminders.send_email", return_value=True)
@patch("app.services.sales.whatsapp.post_gupshup_template", side_effect=httpx.ConnectError("down"))
def test_whatsapp_network_error_does_not_abort_the_run(_post, mock_mail, db):
    company, user = _company(db, "WA2")
    _whatsapp_follow_up(db, company, user)
    result = run_due_reminders(db)
    assert result["follow_ups"] == 1
    assert result["whatsapp"] == 0
    run_due_reminders(db)
    assert mock_mail.call_count == 1


@patch("app.services.sales.reminders.send_email", return_value=True)
def test_a_later_failure_does_not_resend_emails_already_sent(mock_mail, db):
    company, user = _company(db, "RSD")
    _due_task(db, company, user)
    with patch("app.services.sales.reminders.run_daily_digests", side_effect=RuntimeError("boom")):
        with pytest.raises(RuntimeError):
            run_due_reminders(db)
    db.rollback()
    run_due_reminders(db)
    assert mock_mail.call_count == 1
