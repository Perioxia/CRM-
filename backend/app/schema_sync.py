"""Idempotent schema apply: create_all + missing columns + RLS.

Importing this module does not touch the database.
"""
from sqlalchemy import inspect, text

from app.database import Base

MISSING_COLUMNS = [
    ("companies", "trial_ends_at", "TIMESTAMP WITH TIME ZONE"),
    ("documents", "file_size", "INTEGER DEFAULT 0"),
    ("invoices", "payment_url", "VARCHAR(500)"),
    ("follow_ups", "channel", "VARCHAR(20)"),
    ("leads", "deleted_at", "TIMESTAMP"),
    ("leads", "score", "INTEGER"),
    ("leads", "score_updated_at", "TIMESTAMP"),
    ("deals", "score", "INTEGER"),
    ("deals", "score_updated_at", "TIMESTAMP"),
    ("tasks", "reminded_at", "TIMESTAMP"),
    ("follow_ups", "reminded_at", "TIMESTAMP"),
    ("users", "totp_secret", "VARCHAR(255)"),
    ("users", "totp_enabled", "BOOLEAN DEFAULT FALSE"),
    ("users", "totp_confirmed_at", "TIMESTAMP WITH TIME ZONE"),
    ("users", "token_version", "INTEGER DEFAULT 0"),
    ("companies", "require_2fa", "BOOLEAN DEFAULT FALSE"),
    ("plans", "max_api_requests_per_day", "INTEGER"),
    ("clients", "gstin", "VARCHAR(15)"),
    ("invoices", "cgst", "NUMERIC(12,2) DEFAULT 0"),
    ("invoices", "sgst", "NUMERIC(12,2) DEFAULT 0"),
    ("invoices", "igst", "NUMERIC(12,2) DEFAULT 0"),
    ("invoices", "seller_gstin", "VARCHAR(15)"),
    ("invoices", "buyer_gstin", "VARCHAR(15)"),
    ("invoices", "place_of_supply", "VARCHAR(2)"),
    ("invoices", "tax_mode", "VARCHAR(10)"),
    ("invoice_items", "hsn", "VARCHAR(20)"),
    ("company_settings", "whatsapp_api_key", "VARCHAR(255)"),
    ("company_settings", "whatsapp_source", "VARCHAR(20)"),
    ("quotes", "cgst", "NUMERIC(12,2) DEFAULT 0"),
    ("quotes", "sgst", "NUMERIC(12,2) DEFAULT 0"),
    ("quotes", "igst", "NUMERIC(12,2) DEFAULT 0"),
    ("quotes", "seller_gstin", "VARCHAR(15)"),
    ("quotes", "buyer_gstin", "VARCHAR(15)"),
    ("quotes", "place_of_supply", "VARCHAR(2)"),
    ("quotes", "tax_mode", "VARCHAR(10)"),
    ("quote_items", "product_id", "INTEGER"),
    ("quote_items", "hsn", "VARCHAR(20)"),
    ("quote_items", "tax_rate", "NUMERIC(5,2)"),
    ("quote_items", "tax", "NUMERIC(12,2) DEFAULT 0"),
    ("invoice_items", "product_id", "INTEGER"),
    ("invoice_items", "tax_rate", "NUMERIC(5,2)"),
    ("invoice_items", "tax", "NUMERIC(12,2) DEFAULT 0"),
    ("pipelines", "blueprint_enabled", "BOOLEAN DEFAULT FALSE"),
    ("pipeline_stages", "required_fields", "TEXT"),
    ("invoices", "share_token_hash", "VARCHAR(64)"),
    ("invoices", "share_created_at", "TIMESTAMP"),
    ("quotes", "share_token_hash", "VARCHAR(64)"),
    ("quotes", "share_created_at", "TIMESTAMP"),
    ("companies", "is_sandbox", "BOOLEAN DEFAULT FALSE"),
    ("companies", "sandbox_parent_id", "INTEGER"),
    ("email_logs", "deal_id", "INTEGER"),
    ("email_logs", "direction", "VARCHAR(10) DEFAULT 'outbound'"),
    ("email_logs", "provider", "VARCHAR(20) DEFAULT 'smtp'"),
    ("email_logs", "provider_message_id", "VARCHAR(255)"),
    ("email_logs", "from_email", "VARCHAR(255)"),
    ("email_logs", "open_count", "INTEGER DEFAULT 0"),
    ("email_logs", "click_count", "INTEGER DEFAULT 0"),
    ("email_logs", "open_token_hash", "VARCHAR(64)"),
    ("email_logs", "click_token_hash", "VARCHAR(64)"),
    ("meetings", "calendar_event_id", "VARCHAR(255)"),
    ("meetings", "calendar_provider", "VARCHAR(32)"),
    ("company_settings", "exotel_sid", "VARCHAR(64)"),
    ("company_settings", "exotel_api_key", "VARCHAR(64)"),
    ("company_settings", "exotel_api_token_encrypted", "TEXT"),
    ("company_settings", "exotel_subdomain", "VARCHAR(255)"),
    ("company_settings", "exotel_caller_id", "VARCHAR(20)"),
    ("call_logs", "provider", "VARCHAR(20)"),
    ("call_logs", "provider_call_id", "VARCHAR(64)"),
    ("call_logs", "from_phone", "VARCHAR(20)"),
    ("call_logs", "to_phone", "VARCHAR(20)"),
    ("whatsapp_messages", "from_phone", "VARCHAR(20)"),
    ("whatsapp_messages", "direction", "VARCHAR(10) DEFAULT 'outbound'"),
    ("whatsapp_messages", "body", "TEXT"),
    ("whatsapp_messages", "provider_message_id", "VARCHAR(255)"),
    ("whatsapp_messages", "session_expires_at", "TIMESTAMP"),
    ("whatsapp_messages", "media_url", "TEXT"),
    ("whatsapp_messages", "media_type", "VARCHAR(20)"),
    ("whatsapp_messages", "media_name", "VARCHAR(255)"),
    ("whatsapp_messages", "read_at", "TIMESTAMP"),
    ("company_settings", "whatsapp_cadence_template_id", "INTEGER"),
    ("company_settings", "onboarding_dismissed", "INTEGER DEFAULT 0"),
    ("clients", "account_id", "INTEGER"),
    ("invoices", "irn", "VARCHAR(64)"),
    ("invoices", "ack_no", "VARCHAR(32)"),
    ("invoices", "ack_date", "TIMESTAMP"),
    ("invoices", "signed_qr", "TEXT"),
    ("company_settings", "retention_days", "INTEGER"),
    ("leads", "website", "VARCHAR(500)"),
    ("leads", "industry", "VARCHAR(100)"),
    ("leads", "linkedin_url", "VARCHAR(500)"),
    ("leads", "enriched_at", "TIMESTAMP"),
    ("leads", "enrichment_source", "VARCHAR(32)"),
    ("accounts", "industry", "VARCHAR(100)"),
    ("accounts", "linkedin_url", "VARCHAR(500)"),
    ("accounts", "enriched_at", "TIMESTAMP"),
    ("accounts", "enrichment_source", "VARCHAR(32)"),
    ("company_settings", "booking_slug", "VARCHAR(64)"),
    ("company_settings", "booking_host_user_id", "INTEGER"),
    ("meetings", "conference_url", "VARCHAR(500)"),
    ("accounting_connections", "tally_url", "VARCHAR(500)"),
    ("accounting_connections", "tally_company_name", "VARCHAR(200)"),
    ("company_settings", "einvoice_base_url", "VARCHAR(500)"),
    ("company_settings", "einvoice_username", "VARCHAR(100)"),
    ("company_settings", "einvoice_password_encrypted", "TEXT"),
    ("company_settings", "einvoice_client_id", "VARCHAR(100)"),
    ("company_settings", "einvoice_client_secret_encrypted", "TEXT"),
    ("tasks", "deal_id", "INTEGER"),
    ("deals", "due_reminded_at", "TIMESTAMP"),
    ("quotes", "sales_order_id", "INTEGER"),
    ("company_settings", "deal_approval_amount_threshold", "NUMERIC(12,2)"),
    ("company_settings", "discount_approval_percent_threshold", "FLOAT"),
    ("company_settings", "report_schedule_enabled", "INTEGER DEFAULT 0"),
    ("company_settings", "report_schedule_frequency", "VARCHAR(20)"),
    ("company_settings", "report_schedule_saved_report_id", "INTEGER"),
    ("company_settings", "report_schedule_last_sent_at", "TIMESTAMP"),
    ("deals", "approval_status", "VARCHAR(20)"),
    ("deals", "approved_by_id", "INTEGER"),
    ("deals", "approved_at", "TIMESTAMP"),
    ("quotes", "approval_status", "VARCHAR(20)"),
    ("quotes", "approved_by_id", "INTEGER"),
    ("quotes", "approved_at", "TIMESTAMP"),
    ("products", "kind", "VARCHAR(32) DEFAULT 'goods'"),
    ("products", "billing_interval", "VARCHAR(20)"),
    ("company_settings", "pan", "VARCHAR(20)"),
    ("company_settings", "cin", "VARCHAR(30)"),
    ("company_settings", "state", "VARCHAR(100)"),
    ("company_settings", "state_code", "VARCHAR(2)"),
    ("company_settings", "contact_phone", "VARCHAR(50)"),
    ("company_settings", "contact_email", "VARCHAR(255)"),
    ("company_settings", "bank_account_name", "VARCHAR(255)"),
    ("company_settings", "bank_name", "VARCHAR(255)"),
    ("company_settings", "bank_account_number", "VARCHAR(50)"),
    ("company_settings", "bank_ifsc", "VARCHAR(20)"),
    ("company_settings", "quote_validity_days", "INTEGER DEFAULT 5"),
    ("quotes", "plan_id", "INTEGER"),
    ("quotes", "plan_name", "VARCHAR(200)"),
    ("quotes", "project", "VARCHAR(255)"),
    ("quotes", "website", "VARCHAR(500)"),
    ("quotes", "validity_days", "INTEGER"),
    ("quotes", "currency", "VARCHAR(10)"),
    ("quotes", "billing_interval", "VARCHAR(20)"),
    ("quotes", "executive_summary", "TEXT"),
    ("quotes", "scope_text", "TEXT"),
    ("quotes", "fee_inclusive", "INTEGER DEFAULT 1"),
    ("company_settings", "lead_sheet_url", "VARCHAR(500)"),
    ("company_settings", "lead_sheet_last_synced_at", "TIMESTAMP"),
    ("company_settings", "lead_sheet_last_result", "VARCHAR(255)"),
]


def _load_models() -> None:
    import app.models.billing  # noqa: F401
    import app.models.core  # noqa: F401
    import app.models.finance  # noqa: F401
    import app.models.hr  # noqa: F401
    import app.models.ops  # noqa: F401
    import app.models.sales  # noqa: F401


def add_missing_columns(bind):
    """Idempotently add columns from MISSING_COLUMNS if absent. SQLite and Postgres."""
    inspector = inspect(bind)
    existing_tables = set(inspector.get_table_names())
    engine = bind.engine if hasattr(bind, "engine") else bind

    def apply(conn):
        for table, column, ddl_type in MISSING_COLUMNS:
            if table not in existing_tables:
                continue
            existing_columns = {c["name"] for c in inspect(conn).get_columns(table)}
            if column in existing_columns:
                continue
            conn.execute(text(f"ALTER TABLE {table} ADD COLUMN {column} {ddl_type}"))
            print(f"Added missing column: {table}.{column}")

    if bind is engine:
        with engine.begin() as conn:
            apply(conn)
    else:
        apply(bind)


def migration_owned_tables() -> frozenset[str]:
    """Tables created only by their own Alembic migration, never by apply_schema."""
    from app.models.core.chat import CHAT_TABLES

    return frozenset(CHAT_TABLES)


def apply_schema(bind) -> int:
    """create_all, missing columns, RLS where missing. Returns tables whose RLS changed (0 on SQLite).

    Skips migration-owned tables entirely (no CREATE, no policy DDL) and leaves
    existing correct policies alone, so a routine run on an up-to-date database
    issues no DDL.
    """
    _load_models()
    owned = migration_owned_tables()
    Base.metadata.create_all(
        bind=bind,
        tables=[t for t in Base.metadata.sorted_tables if t.name not in owned],
    )
    add_missing_columns(bind)
    from app.tenancy import enable_rls
    return enable_rls(bind, exclude=owned, only_missing=True)
