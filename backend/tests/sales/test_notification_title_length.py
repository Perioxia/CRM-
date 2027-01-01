"""A 255-character task title plus a prefix must still fit the notification title column (PostgreSQL)."""
from app.models.sales.notification import Notification
from app.utils.notify import send_notification
from tests.helpers.auth import create_active_user
from tests.helpers.factories import create_company


def test_long_title_is_cut_to_the_column(db):
    company = create_company(db, name="Co LNG", company_code="LNG")
    user = create_active_user(db, email="admin@lng.com", role="admin", company_id=company.id)
    assert send_notification(db, user.id, "Task due: " + "x" * 255)
    db.commit()
    assert len(db.query(Notification).filter(Notification.user_id == user.id).one().title) == 255
