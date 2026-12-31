import base64
import hashlib
from urllib.parse import parse_qs, urlparse

import pytest

from app.config import settings
from app.services.auth.oauth import OAuthProfile, make_state
from app.utils.rate_limit import auth_limiter
from tests.helpers.auth import create_active_user
from tests.helpers.factories import create_company

VERIFIER = "v" * 43
CHALLENGE = base64.urlsafe_b64encode(hashlib.sha256(VERIFIER.encode()).digest()).rstrip(b"=").decode()


@pytest.fixture
def user(db, monkeypatch):
    auth_limiter._buckets.clear()
    monkeypatch.setattr(settings, "GOOGLE_OAUTH_CLIENT_ID", "gid")
    monkeypatch.setattr(settings, "GOOGLE_OAUTH_CLIENT_SECRET", "gsecret")
    monkeypatch.setattr(
        "app.routers.auth.oauth.fetch_profile",
        lambda provider, code: OAuthProfile(provider="google", subject="sub-app", email="app@oa.com"),
    )
    company = create_company(db, name="App Co", company_code="APP")
    return create_active_user(db, email="app@oa.com", role="sales", company_id=company.id)


def _callback(client, challenge=CHALLENGE, **params):
    params.setdefault("code", "good-code")
    params["state"] = make_state("google", challenge)
    res = client.get("/api/auth/oauth/google/callback", params=params, follow_redirects=False)
    assert res.status_code == 302, res.text
    return res


def _exchange(client, code, verifier=VERIFIER):
    return client.post("/api/auth/oauth/exchange", json={"code": code, "verifier": verifier})


def _code_from(res):
    location = urlparse(res.headers["location"])
    assert (location.scheme, location.path) == ("perioxiacrm", "/sso")
    return parse_qs(location.query)["code"][0]


def test_the_app_gets_a_code_and_swaps_it_for_a_session(client, user):
    res = _callback(client)

    assert "set-cookie" not in res.headers
    swapped = _exchange(client, _code_from(res))
    assert swapped.status_code == 200, swapped.text
    body = swapped.json()
    assert body["refresh_token"]
    me = client.get("/api/auth/me", headers={"Authorization": f"Bearer {body['access_token']}"})
    assert me.json()["email"] == user.email


def test_the_code_is_useless_without_the_verifier(client, user):
    code = _code_from(_callback(client))

    assert _exchange(client, code, "w" * 43).status_code == 401


def test_two_factor_is_still_asked_for(db, client, user):
    user.totp_enabled = True
    db.commit()

    body = _exchange(client, _code_from(_callback(client))).json()

    assert body["mfa_required"] is True
    assert body["access_token"] is None


def test_cancelling_returns_to_the_app(client, user):
    res = _callback(client, error="access_denied")

    assert res.headers["location"] == "perioxiacrm:///sso?oauth_error=denied"


def test_start_rejects_a_malformed_challenge(client, user):
    res = client.get(
        "/api/auth/oauth/google/start", params={"app_challenge": "short"}, follow_redirects=False
    )
    assert res.status_code == 422
