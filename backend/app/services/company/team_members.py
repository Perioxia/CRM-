"""Joining and leaving teams. Callers commit."""

from sqlalchemy.orm import Session

from app.models.core.enums import UserRole, UserStatus
from app.models.core.team_membership import TeamMembership
from app.models.core.user import User


def team_ids_of(db: Session, user: User) -> set[int]:
    rows = db.query(TeamMembership.team_id).filter(TeamMembership.user_id == user.id)
    return {team_id for (team_id,) in rows}


def leave_team(db: Session, user: User, team_id: int) -> None:
    """Drop the membership. A person whose primary team it was falls back to another one they belong to."""
    db.query(TeamMembership).filter(
        TeamMembership.user_id == user.id, TeamMembership.team_id == team_id
    ).delete(synchronize_session="fetch")
    if user.team_id == team_id:
        latest = (
            db.query(TeamMembership.team_id)
            .filter(TeamMembership.user_id == user.id)
            .order_by(TeamMembership.id.desc())
            .first()
        )
        user.team_id = latest[0] if latest else None


def team_manager(db: Session, company_id: int, team_id: int) -> User | None:
    return (
        db.query(User)
        .join(TeamMembership, TeamMembership.user_id == User.id)
        .filter(
            TeamMembership.team_id == team_id,
            User.company_id == company_id,
            User.role == UserRole.MANAGER,
            User.status != UserStatus.DISABLED,
        )
        .first()
    )


def report_to_team_manager(db: Session, user: User, team_id: int | None) -> None:
    """A sales rep who changes team reports to the new team's manager, or to nobody."""
    if user.role != UserRole.SALES:
        return
    manager = team_manager(db, user.company_id, team_id) if team_id else None
    user.manager_id = manager.id if manager else None
