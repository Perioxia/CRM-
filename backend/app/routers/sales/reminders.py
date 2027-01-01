from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.database import get_db
from app.models.core.user import User
from app.services.scheduled_jobs import run_now
from app.utils.dependencies import require_admin_or_md

router = APIRouter()


@router.post("/run")
def run_reminders(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_admin_or_md),
):
    return run_now(db, "reminders", current_user.company_id)
