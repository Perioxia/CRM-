"""Deleting a team: everything that names it is detached first."""

from fastapi import HTTPException
from sqlalchemy.orm import Session

from app.models.core.enums import TransferRequestStatus
from app.models.core.invite import Invite
from app.models.core.team import Team
from app.models.core.team_membership import TeamMembership
from app.models.core.user import User
from app.models.hr.transfer_request import TeamTransferRequest
from app.models.sales.client import Client
from app.models.sales.deal import Deal
from app.models.sales.lead import Lead
from app.models.sales.lead_form import LeadForm
from app.models.sales.territory import Territory
from app.utils.dependencies import apply_company_scope


def delete_team(db: Session, current_user: User, team: Team) -> dict:
    """Delete `team` without committing, and return what the audit entry should keep.

    Raises 409 while a pending transfer request or a territory still needs the team.
    """
    def scoped(model):
        return apply_company_scope(db.query(model), model, current_user)

    transfers = scoped(TeamTransferRequest)
    incoming = transfers.filter(TeamTransferRequest.target_team_id == team.id)
    pending = incoming.filter(TeamTransferRequest.status == TransferRequestStatus.PENDING).count()
    if pending:
        raise HTTPException(
            status_code=409,
            detail=f"Cannot delete: approve or reject the {pending} pending transfer request(s) into this team first.",
        )
    territories = scoped(Territory).filter(Territory.team_id == team.id).count()
    if territories:
        raise HTTPException(
            status_code=409,
            detail=f"Cannot delete: {territories} territories use this team. Move or delete them first.",
        )

    # A decided request cannot outlive its target team, so the audit entry keeps what it said.
    removed_transfers = [
        {
            "id": t.id,
            "user_id": t.user_id,
            "requested_by_id": t.requested_by_id,
            "status": t.status.value,
            "reason": t.reason,
            "admin_comment": t.admin_comment,
            "created_at": t.created_at.isoformat() if t.created_at else None,
        }
        for t in incoming.all()
    ]
    incoming.delete(synchronize_session="fetch")
    member_count = scoped(TeamMembership).filter(TeamMembership.team_id == team.id).delete(
        synchronize_session="fetch"
    )
    for model, column in (
        (TeamTransferRequest, TeamTransferRequest.current_team_id),
        (User, User.team_id),
        (Lead, Lead.team_id),
        (Client, Client.team_id),
        (Deal, Deal.team_id),
        (Invite, Invite.team_id),
        (LeadForm, LeadForm.default_team_id),
    ):
        scoped(model).filter(column == team.id).update({column.key: None}, synchronize_session="fetch")

    removed = {"name": team.name, "member_count": member_count, "removed_transfer_requests": removed_transfers}
    db.delete(team)
    return removed
