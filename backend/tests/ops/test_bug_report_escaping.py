"""What a user types in a bug report reaches the developer's inbox as text, never as markup."""
from unittest.mock import patch

from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company


@patch("app.routers.ops.bug_report.send_email_with_attachments", return_value=True)
def test_bug_report_html_is_escaped(send, client, db):
    auth_limiter._buckets.clear()
    company = create_company(db, name="Bug Co", company_code="BUG")
    user = create_active_user(db, email="rep@bug.co", role="sales", company_id=company.id,
                              full_name='<img src=x onerror="steal()">')
    login_user(client, user.email)

    response = client.post("/api/bug-report", data={
        "message": '<a href="https://evil.test">reset your password</a>',
        "category": "<b>Bug</b>",
    })

    assert response.status_code == 200, response.text
    body = send.call_args.kwargs["html_content"]
    for raw in ("<a href", "<img", "<b>Bug"):
        assert raw not in body
    assert "&lt;a href=&quot;https://evil.test&quot;&gt;reset your password&lt;/a&gt;" in body
    assert "&lt;img src=x" in body
    assert "&lt;b&gt;Bug&lt;/b&gt;" in body


@patch("app.routers.ops.bug_report.send_email_with_attachments", return_value=False)
def test_a_report_that_cannot_be_emailed_is_not_called_recorded(send, client, db):
    auth_limiter._buckets.clear()
    company = create_company(db, name="Bug Co", company_code="BUG")
    user = create_active_user(db, email="rep@bug.co", role="sales", company_id=company.id)
    login_user(client, user.email)

    response = client.post("/api/bug-report", data={"message": "The list does not load"})

    assert response.status_code == 503, response.text
    assert "was not saved" in response.json()["detail"]
