"""Self-service account deletion (both app stores require it).

The row stays, stripped of personal data: invoices, notes and chat messages point at it and belong
to the company.
"""

import secrets

from sqlalchemy.orm import Session

from app.models.core.enums import UserRole, UserStatus
from app.models.core.mfa_recovery_code import MfaRecoveryCode
from app.models.core.oauth_identity import OAuthIdentity
from app.models.core.otp import OTPCode
from app.models.core.refresh_token import RefreshToken
from app.models.core.team_membership import TeamMembership
from app.models.core.user import User
from app.models.sales.ai_conversation import AIConversation
from app.models.sales.audit import AuditLog
from app.models.sales.calendar import CalendarConnection
from app.models.sales.client import Client
from app.models.sales.lead import Lead
from app.models.sales.mailbox import MailboxConnection
from app.models.sales.notification import Notification
from app.models.sales.saved_filter import SavedFilter
from app.models.sales.task import Task
from app.utils.security import get_password_hash

DELETED_NAME = "Deleted user"


def is_last_admin(db: Session, user: User) -> bool:
    """True when deleting `user` would leave colleagues with nobody to administer the company."""
    if user.role != UserRole.ADMIN:
        return False
    colleagues = db.query(User).filter(
        User.company_id == user.company_id,
        User.id != user.id,
        User.status == UserStatus.ACTIVE,
    )
    return colleagues.count() > 0 and colleagues.filter(User.role == UserRole.ADMIN).count() == 0


def delete_account(db: Session, user: User) -> None:
    db.query(OTPCode).filter(OTPCode.email == user.email.lower()).delete(synchronize_session=False)
    for model in (
        RefreshToken,
        MfaRecoveryCode,
        OAuthIdentity,
        MailboxConnection,
        CalendarConnection,
        AIConversation,
        SavedFilter,
        Notification,
        TeamMembership,
    ):
        db.query(model).filter(model.user_id == user.id).delete(synchronize_session=False)
    for model in (Lead, Client, Task):
        db.query(model).filter(model.assigned_to_id == user.id).update(
            {"assigned_to_id": None}, synchronize_session=False
        )

    db.add(AuditLog(
        company_id=user.company_id,
        admin_id=user.id,
        admin_name=DELETED_NAME,
        action="account_deleted",
        entity_type="user",
        entity_id=str(user.id),
    ))

    user.full_name = DELETED_NAME
    user.email = f"deleted-{user.id}@deleted.invalid"
    user.phone = None
    user.twilio_phone_number = None
    user.twilio_ring_mobile = None
    user.notification_prefs_json = None
    user.hashed_password = get_password_hash(secrets.token_urlsafe(32))
    user.totp_secret = None
    user.totp_enabled = False
    user.totp_confirmed_at = None
    user.team_id = None
    user.manager_id = None
    user.status = UserStatus.DISABLED
    user.is_active = False
    user.token_version += 1
    db.commit()
