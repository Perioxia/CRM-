"""The scheduled-job runner: every company, its own tenant, no double sends, honest exit code."""
import importlib.util
import secrets
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import patch

import pytest
from sqlalchemy import create_engine, text
from sqlalchemy.orm import sessionmaker

from app.models.core.company_settings import CompanySettings
from app.models.core.enums import CompanyStatus, TaskStatus
from app.models.sales.follow_up import FollowUp
from app.models.sales.lead import Lead
from app.models.sales.notification import Notification
from app.models.sales.saved_report import SavedReport
from app.models.sales.scoring import ScoringRule
from app.models.sales.task import Task
from app.models.sales.webhook_endpoint import WebhookDelivery, WebhookEndpoint
from app.models.sales.whatsapp import WhatsAppTemplate
from app.services.scheduled_jobs import JOBS, active_company_ids, job_lock, run_for_all
from app.tenancy import bind_tenant, enable_rls, reset_tenant, tenant_table_names
from app.utils.totp_crypto import encrypt_secret
from tests.conftest import PG_TEST_URL, TestingSessionLocal
from tests.helpers.auth import create_active_user
from tests.helpers.factories import create_company

needs_pg = pytest.mark.skipif(not PG_TEST_URL, reason="needs CRM_PG_TEST_URL (row-level security, advisory locks)")

SCRIPT = Path(__file__).resolve().parents[2] / "scripts" / "run_scheduled_jobs.py"


def _company(db, code, **kwargs):
    company = create_company(db, name=f"Co {code}", company_code=code, **kwargs)
    admin = create_active_user(db, email=f"admin@{code.lower()}.com", role="admin", company_id=company.id)
    md = create_active_user(db, email=f"md@{code.lower()}.com", role="md", company_id=company.id)
    task = Task(
        company_id=company.id, title=f"Task {code}", assigned_to_id=admin.id,
        due_date=datetime.utcnow(), status=TaskStatus.PENDING,
    )
    db.add(task)
    db.commit()
    return company, admin, md


def _everything(db, code):
    """One of each kind of periodic work."""
    company, admin, md = _company(db, code)
    template = WhatsAppTemplate(
        company_id=company.id, name="Day 1", provider_template_id="t1", body="Hi", variable_keys="[]",
    )
    report = SavedReport(company_id=company.id, name="Weekly", report_type="gst_invoices", filters={})
    db.add_all([template, report])
    db.flush()
    db.add(CompanySettings(
        company_id=company.id, company_name=code, whatsapp_api_key="k", whatsapp_source="919999999999",
        whatsapp_cadence_template_id=template.id, report_schedule_enabled=1,
        report_schedule_frequency="weekly", report_schedule_saved_report_id=report.id,
        lead_sheet_url="https://docs.google.com/spreadsheets/d/abc123/edit",
    ))
    lead = Lead(company_id=company.id, name=f"Lead {code}", phone="9876543210", created_by_id=admin.id)
    endpoint = WebhookEndpoint(
        company_id=company.id, url="https://example.com/hook", secret_encrypted=encrypt_secret("s"),
        is_active=True, created_by_id=admin.id,
    )
    db.add_all([lead, endpoint])
    db.flush()
    db.add_all([
        FollowUp(
            company_id=company.id, lead_id=lead.id, scheduled_date=datetime.utcnow().date(),
            status="Pending", channel="whatsapp", created_by_id=admin.id,
        ),
        WebhookDelivery(
            company_id=company.id, endpoint_id=endpoint.id, event="lead.created", delivery_key=f"k-{code}",
            payload={"id": f"k-{code}", "event": "lead.created"}, attempts=1,
            next_retry_at=datetime.utcnow() - timedelta(minutes=5),
        ),
        ScoringRule(company_id=company.id, entity_type="lead", field="phone", operator="is_set", points=5),
    ])
    db.commit()
    return company, admin, md


class _Ok:
    status_code = 200


@pytest.fixture
def outbound():
    """Every channel that leaves the server, faked."""
    with patch("app.services.sales.reminders.send_email", return_value=True) as mail, \
         patch("app.services.sales.whatsapp.post_gupshup_template", return_value=(True, "ok")) as whatsapp, \
         patch("app.services.sales.report_schedule.send_email_with_attachments", return_value=True) as report, \
         patch("app.services.sales.outbound_webhooks.post_signed", return_value=_Ok()) as webhook, \
         patch("app.services.sales.lead_sheet.fetch_sheet_csv",
               return_value=b"name,phone\nSheet Person,9123456780\n") as sheet:
        yield {"mail": mail, "whatsapp": whatsapp, "report": report, "webhook": webhook, "sheet": sheet}


def _assert_all_done(db, outbound, companies, reminder_runs=1):
    n = len(companies)
    assert outbound["mail"].call_count == 2 * n  # task + follow-up
    assert outbound["whatsapp"].call_count == n
    assert outbound["report"].call_count == 2 * n  # admin + md
    assert outbound["webhook"].call_count == n
    assert outbound["sheet"].call_count == n * reminder_runs  # pulled every time, rows added once
    db.expire_all()
    for company, admin, md in companies:
        assert db.query(Lead).filter(Lead.company_id == company.id, Lead.name == "Sheet Person").count() == 1
        assert db.query(Lead).filter(Lead.company_id == company.id, Lead.phone.isnot(None), Lead.score == 5).count()
        delivery = db.query(WebhookDelivery).filter(WebhookDelivery.company_id == company.id).one()
        assert delivery.delivered_at is not None
        assert db.query(Notification).filter(Notification.user_id == md.id, Notification.title == "Daily desk").count() == 1


def test_runs_every_job_for_every_company_once(db, outbound):
    companies = [_everything(db, "SJA"), _everything(db, "SJB")]
    assert run_for_all(TestingSessionLocal, JOBS) == 0
    _assert_all_done(db, outbound, companies)
    assert run_for_all(TestingSessionLocal, ["reminders", "reports", "webhooks"]) == 0
    _assert_all_done(db, outbound, companies, reminder_runs=2)


def test_one_company_failing_does_not_stop_the_others(db, outbound):
    _company(db, "BAD")
    _, good_admin, _ = _company(db, "GUD")

    def send(to, *_args):
        if to == "admin@bad.com":
            raise RuntimeError("boom")
        return True

    outbound["mail"].side_effect = send
    assert run_for_all(TestingSessionLocal, ["reminders"]) == 1
    assert [c.args[0] for c in outbound["mail"].call_args_list] == ["admin@bad.com", good_admin.email]


def test_undelivered_report_and_broken_sheet_count_as_failures(db, outbound):
    _everything(db, "UND")
    outbound["report"].return_value = False
    outbound["sheet"].side_effect = RuntimeError("timeout")
    assert run_for_all(TestingSessionLocal, ["reports"]) == 1
    assert run_for_all(TestingSessionLocal, ["reminders"]) == 1


def test_only_companies_that_can_sign_in_are_processed(db):
    now = datetime.now(timezone.utc)
    active, _, _ = _company(db, "ACT")
    trial, _, _ = _company(db, "TRL", status=CompanyStatus.TRIAL)
    expired, _, _ = _company(db, "EXP", status=CompanyStatus.TRIAL)
    suspended, _, _ = _company(db, "SUS", status=CompanyStatus.SUSPENDED)
    sandbox, _, _ = _company(db, "SBX")
    trial.trial_ends_at = now + timedelta(days=1)
    expired.trial_ends_at = now - timedelta(days=1)
    sandbox.is_sandbox = True
    db.commit()
    assert active_company_ids(db) == [active.id, trial.id]


def _script():
    spec = importlib.util.spec_from_file_location("run_scheduled_jobs", SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_script_exit_code_reflects_failures(db, outbound, monkeypatch):
    _company(db, "EXT")
    module = _script()
    monkeypatch.setattr(module, "SessionLocal", TestingSessionLocal)
    assert module.main(["reminders"]) == 0
    with patch("app.services.scheduled_jobs.run_due_reminders", side_effect=RuntimeError("boom")):
        assert module.main(["reminders"]) == 1
    with pytest.raises(SystemExit) as bad:
        module.main(["nonsense"])
    assert bad.value.code == 2


@needs_pg
def test_overlapping_run_skips_the_company_that_is_busy(db, outbound):
    busy, busy_admin, _ = _company(db, "BSY")
    _, free_admin, _ = _company(db, "FRE")
    with job_lock(db.get_bind(), "reminders", busy.id) as acquired:
        assert acquired
        assert run_for_all(TestingSessionLocal, ["reminders"]) == 0
    assert [c.args[0] for c in outbound["mail"].call_args_list] == [free_admin.email]
    assert run_for_all(TestingSessionLocal, ["reminders"]) == 0
    assert [c.args[0] for c in outbound["mail"].call_args_list] == [free_admin.email, busy_admin.email]


@pytest.fixture
def restricted(db, db_engine):
    """Sessions of a role that row-level security applies to, with the production policies on."""
    role = f"crm_jobs_rls_{secrets.token_hex(4)}"
    db.rollback()
    enable_rls(db_engine)
    with db_engine.begin() as conn:
        conn.execute(text(f"CREATE ROLE {role} NOSUPERUSER NOBYPASSRLS"))
        conn.execute(text(f"GRANT USAGE ON SCHEMA public TO {role}"))
        conn.execute(text(f"GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO {role}"))
        conn.execute(text(f"GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO {role}"))
    engine = create_engine(db_engine.url, connect_args={"options": f"-c role={role}"})
    try:
        yield sessionmaker(bind=engine, autocommit=False, autoflush=False)
    finally:
        reset_tenant()
        db.rollback()  # its open transaction would block the ALTER TABLE below
        engine.dispose()
        with db_engine.begin() as conn:
            existing = set(conn.execute(text("SELECT tablename FROM pg_tables WHERE schemaname = 'public'")).scalars())
            for table in set(tenant_table_names()) & existing:
                conn.execute(text(f"DROP POLICY IF EXISTS tenant_isolation ON {table}"))
                conn.execute(text(f"ALTER TABLE {table} NO FORCE ROW LEVEL SECURITY"))
                conn.execute(text(f"ALTER TABLE {table} DISABLE ROW LEVEL SECURITY"))
            conn.execute(text(f"DROP OWNED BY {role}"))
            conn.execute(text(f"DROP ROLE {role}"))


@needs_pg
def test_works_under_rls_with_a_role_that_cannot_bypass_it(db, outbound, restricted):
    companies = [_everything(db, "RLA"), _everything(db, "RLB")]
    ids = [company.id for company, _, _ in companies]
    db.commit()
    with restricted() as session:
        assert session.query(Lead).count() == 0, "row-level security is not in force for this role"
    bind_tenant(company_id=ids[0])
    with restricted() as session:
        assert {row.company_id for row in session.query(Lead)} == {ids[0]}
    reset_tenant()

    assert run_for_all(restricted, JOBS) == 0

    _assert_all_done(db, outbound, companies)
