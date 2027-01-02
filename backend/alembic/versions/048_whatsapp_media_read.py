"""WhatsApp attachments and read state.

Four optional columns on whatsapp_messages, empty on existing rows; old code ignores them.
Existing inbound messages are marked read so nobody starts with a backlog of unread badges.
Skipped where the columns already exist. A 10 s lock timeout makes it give up rather than queue
behind live traffic.

Revision ID: 048_whatsapp_media_read
Revises: 047_invoice_item_stock
Create Date: 2027-01-02
"""
from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op

revision: str = "048_whatsapp_media_read"
down_revision: Union[str, None] = "047_invoice_item_stock"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

COLUMNS = (
    ("media_url", sa.Text()),
    ("media_type", sa.String(20)),
    ("media_name", sa.String(255)),
    ("read_at", sa.DateTime()),
)


def _existing(bind) -> set:
    return {c["name"] for c in sa.inspect(bind).get_columns("whatsapp_messages")}


def upgrade() -> None:
    bind = op.get_bind()
    existing = _existing(bind)
    if bind.dialect.name == "postgresql":
        bind.execute(sa.text("SET LOCAL lock_timeout = '10s'"))
    for name, column_type in COLUMNS:
        if name not in existing:
            op.add_column("whatsapp_messages", sa.Column(name, column_type, nullable=True))
    if "read_at" not in existing:
        bind.execute(sa.text("UPDATE whatsapp_messages SET read_at = created_at WHERE direction = 'inbound'"))


def downgrade() -> None:
    bind = op.get_bind()
    existing = _existing(bind)
    if bind.dialect.name == "postgresql":
        bind.execute(sa.text("SET LOCAL lock_timeout = '10s'"))
    with op.batch_alter_table("whatsapp_messages") as batch:
        for name, _ in COLUMNS:
            if name in existing:
                batch.drop_column(name)
