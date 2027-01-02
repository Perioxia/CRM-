"""Whether an account that is not disabled may use the CRM."""

from sqlalchemy.orm import Session

from app.models.core.enums import UserRole, UserStatus
from app.models.core.user import User

PENDING_DETAIL = "Your account is waiting for approval"
INVALID_DETAIL = "This account is not set up correctly. Ask your admin to set its role and status."


def sign_in_block(db: Session, user: User) -> str | None:
    """The reason `user` may not use the CRM, or None."""
    if not isinstance(user.role, UserRole) or not isinstance(user.status, UserStatus):
        return INVALID_DETAIL
    if user.status != UserStatus.PENDING:
        return None
    if user.role == UserRole.ADMIN:
        # A company approved without its founder being activated would otherwise have nobody to approve them.
        active_admin = db.query(User.id).filter(
            User.company_id == user.company_id,
            User.role == UserRole.ADMIN,
            User.status == UserStatus.ACTIVE,
        ).first()
        if active_admin is None:
            return None
    return PENDING_DETAIL
