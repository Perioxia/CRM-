"""OAuth SSO routes (Google / Microsoft)."""

from datetime import datetime, timezone
from typing import Optional
from urllib.parse import urlencode

from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from fastapi.responses import RedirectResponse
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.config import settings
from app.database import get_db
from app.routers.auth.auth import (
    _RATE_LIMITS,
    _check_company_status,
    _issue_refresh_token,
    _mfa_challenge_or_none,
    _set_auth_cookie,
    _set_refresh_cookie,
)
from app.services.auth.oauth import (
    APP_REDIRECT,
    PROVIDERS,
    OAuthError,
    authorization_url,
    fetch_profile,
    make_app_code,
    parse_state,
    provider_enabled,
    providers_status,
    read_app_code,
    resolve_user,
)
from app.schemas.admin import LoginResponse
from app.utils.rate_limit import auth_limiter
from app.utils.security import crm_access_token

router = APIRouter(prefix="/oauth", tags=["OAuth"])


def _frontend(path_query: str) -> str:
    base = (settings.FRONTEND_URL or "").rstrip("/")
    if not path_query.startswith("/"):
        path_query = "/" + path_query
    return f"{base}{path_query}"


def _error_redirect(code: str, app_challenge: Optional[str] = None) -> RedirectResponse:
    query = f"oauth_error={code}"
    return RedirectResponse(
        url=f"{APP_REDIRECT}?{query}" if app_challenge else _frontend(f"/login?{query}"),
        status_code=302,
    )


@router.get("/providers")
def list_oauth_providers():
    return providers_status()


@router.get("/{provider}/start")
def oauth_start(
    provider: str,
    app_challenge: Optional[str] = Query(None, pattern=r"^[A-Za-z0-9_-]{43}$"),
):
    provider = (provider or "").lower().strip()
    if provider not in PROVIDERS:
        raise HTTPException(status_code=400, detail="Unknown OAuth provider")
    if not provider_enabled(provider):
        raise HTTPException(status_code=503, detail="OAuth provider not configured")
    try:
        url = authorization_url(provider, app_challenge)
    except OAuthError as exc:
        raise HTTPException(status_code=503, detail="OAuth provider not configured") from exc
    return RedirectResponse(url=url, status_code=302)


@router.get("/{provider}/callback")
def oauth_callback(
    provider: str,
    request: Request,
    response: Response,
    db: Session = Depends(get_db),
    code: Optional[str] = None,
    state: Optional[str] = None,
    error: Optional[str] = None,
):
    provider = (provider or "").lower().strip()
    if provider not in PROVIDERS:
        return _error_redirect("provider")
    if not state:
        return _error_redirect("denied")
    try:
        app_challenge = parse_state(state, provider)
    except OAuthError as exc:
        return _error_redirect(exc.code)
    if error or not code:
        return _error_redirect("denied", app_challenge)

    try:
        profile = fetch_profile(provider, code)
        user = resolve_user(db, profile)
    except OAuthError as exc:
        return _error_redirect(exc.code, app_challenge)

    if user.status == "disabled" or not user.is_active:
        return _error_redirect("disabled", app_challenge)

    try:
        _check_company_status(user, db)
    except HTTPException:
        return _error_redirect("company", app_challenge)

    user.last_active_at = datetime.now(timezone.utc)
    db.commit()

    if app_challenge:
        app_code = make_app_code(user, app_challenge)
        return RedirectResponse(url=f"{APP_REDIRECT}?{urlencode({'code': app_code})}", status_code=302)

    challenge = _mfa_challenge_or_none(db, user)
    if challenge is not None:
        if challenge.get("mfa_required"):
            q = urlencode({"mfa_required": "1", "mfa_token": challenge["mfa_token"]})
            return RedirectResponse(url=_frontend(f"/login?{q}"), status_code=302)
        if challenge.get("mfa_setup_required"):
            q = urlencode({"mfa_setup_required": "1", "setup_token": challenge["setup_token"]})
            return RedirectResponse(url=_frontend(f"/login?{q}"), status_code=302)

    access_token = crm_access_token(user)
    refresh_token = _issue_refresh_token(db, user)
    db.commit()

    redirect = RedirectResponse(url=_frontend("/login?oauth=success"), status_code=302)
    _set_auth_cookie(redirect, access_token)
    _set_refresh_cookie(redirect, refresh_token)
    return redirect


class AppExchangeRequest(BaseModel):
    code: str
    verifier: str


@router.post("/exchange", response_model=LoginResponse)
def oauth_exchange(request: Request, payload: AppExchangeRequest, db: Session = Depends(get_db)):
    """Swap the code the mobile app received for a session, or for the 2FA step."""
    auth_limiter.check(request, "oauth_exchange", **_RATE_LIMITS["login"])
    try:
        user = read_app_code(db, payload.code, payload.verifier)
    except OAuthError:
        raise HTTPException(status_code=401, detail="Sign-in was cancelled or failed. Try again.")
    if user.status == "disabled" or not user.is_active:
        raise HTTPException(status_code=403, detail="User account is disabled")
    _check_company_status(user, db)

    challenge = _mfa_challenge_or_none(db, user)
    if challenge is not None:
        return challenge

    access_token = crm_access_token(user)
    refresh_token = _issue_refresh_token(db, user)
    db.commit()
    return {
        "access_token": access_token,
        "refresh_token": refresh_token,
        "token_type": "bearer",
        "user": {
            "id": user.id,
            "email": user.email,
            "full_name": user.full_name,
            "role": user.role,
            "company_id": user.company_id,
        },
    }
