"""Numbers and names on the manager's Team and Settings screens come from the records."""
from datetime import datetime, timedelta, timezone

from app.models.sales.task import Task


def _task(db, org, due, status="Pending"):
    db.add(Task(
        company_id=org.company.id, title="t", due_date=due, status=status, priority="Medium",
        assigned_to_id=org.owner.id, assigned_by_id=org.mgr_same_team.id,
    ))


def test_a_task_due_today_is_not_overdue_and_completed_ones_are_counted(api, db, org):
    today = datetime.now(timezone.utc).replace(tzinfo=None, hour=0, minute=0, second=0, microsecond=0)
    _task(db, org, today)
    _task(db, org, today - timedelta(days=1))
    _task(db, org, today - timedelta(days=1), status="Completed")
    db.commit()

    body = api.call("mgr_same_team", "GET", "/api/manager/monitoring").json()
    member = next(m for m in body["team_members"] if m["id"] == org.owner.id)
    assert (member["overdue_tasks"], member["pending_tasks"], member["completed_tasks"]) == (1, 2, 1)
    assert body["team_name"] == "Alpha"
    assert member["joined_at"]


def test_a_transfer_to_the_current_team_is_refused(api, org):
    team = api.call("mgr_same_team", "GET", "/api/manager/team").json()["team"]
    assert {m["team_id"] for m in team} == {org.alpha.id}

    body = {"user_id": org.owner.id, "reason": "x"}
    same = api.call("mgr_same_team", "POST", "/api/manager/transfer-request",
                    json=body | {"target_team_id": org.alpha.id})
    assert same.status_code == 400, same.text
    other = api.call("mgr_same_team", "POST", "/api/manager/transfer-request",
                     json=body | {"target_team_id": org.beta.id})
    assert other.status_code == 200, other.text
