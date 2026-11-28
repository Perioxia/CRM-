"""Routes that create or edit company-owned rows refuse the platform admin (no company) with 403
instead of crashing on a NULL company_id or reaching another company's rows."""

import pytest

from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user, login_user
from tests.helpers.factories import create_company

ROUTES = [
    ("GET", "/api/dashboards/default", None),
    ("POST", "/api/dashboards/default/widgets", {}),
    ("PATCH", "/api/dashboards/default/widgets/1", {}),
    ("DELETE", "/api/dashboards/default/widgets/1", None),
    ("GET", "/api/deals/pipelines", None),
    ("GET", "/api/deals/board", None),
    ("POST", "/api/deals", {"title": "x", "amount": "1"}),
    ("GET", "/api/privacy/me", None),
    ("GET", "/api/privacy/retention", None),
    ("PUT", "/api/privacy/retention", {"retention_days": 30}),
    ("POST", "/api/privacy/retention/apply", None),
    ("GET", "/api/privacy/export/leads/1", None),
    ("POST", "/api/privacy/erase/leads/1", None),
    ("POST", "/api/predictions/train", {"kind": "deal_convert"}),
]

COMPANY_ADMIN_OK = [
    ("GET", "/api/dashboards/default", None),
    ("GET", "/api/deals/pipelines", None),
    ("GET", "/api/deals/board", None),
    ("GET", "/api/privacy/me", None),
    ("GET", "/api/privacy/retention", None),
    ("PUT", "/api/privacy/retention", {"retention_days": 30}),
    ("POST", "/api/predictions/train", {"kind": "deal_convert"}),
]


@pytest.fixture(autouse=True)
def _reset_auth_rate_limit():
    auth_limiter._buckets.clear()
    yield


def _call(client, method, path, body):
    return client.request(method, path, json=body) if body is not None else client.request(method, path)


@pytest.mark.parametrize("method,path,body", ROUTES)
def test_platform_admin_gets_403_not_500(client, db, method, path, body):
    create_company(db, name="Tenant", company_code="TEN")
    create_active_user(db, email="platform@admin.com", role="admin", company_id=None)
    login_user(client, "platform@admin.com")
    r = _call(client, method, path, body)
    assert r.status_code == 403, r.text
    assert r.json()["detail"] == "Company context required"


@pytest.mark.parametrize("method,path,body", COMPANY_ADMIN_OK)
def test_company_admin_still_allowed(client, db, method, path, body):
    company = create_company(db, name="Tenant", company_code="TEN")
    create_active_user(db, email="admin@tenant.com", role="admin", company_id=company.id)
    login_user(client, "admin@tenant.com")
    r = _call(client, method, path, body)
    assert r.status_code == 200, r.text


def test_platform_admin_cannot_read_another_companys_dashboard(client, db):
    company = create_company(db, name="Tenant", company_code="TEN")
    create_active_user(db, email="admin@tenant.com", role="admin", company_id=company.id)
    login_user(client, "admin@tenant.com")
    assert client.get("/api/dashboards/default").status_code == 200
    client.headers.pop("Authorization", None)

    create_active_user(db, email="platform@admin.com", role="admin", company_id=None)
    login_user(client, "platform@admin.com")
    assert client.get("/api/dashboards/default").status_code == 403
