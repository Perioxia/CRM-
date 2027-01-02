"""Files sent over WhatsApp. Gupshup fetches them by URL, so downloads are signed rather than logged in."""
from __future__ import annotations

import hashlib
import hmac
import os
import time
import uuid

from app.config import settings
from app.services.chat import filetypes

UPLOAD_DIR = "uploads/whatsapp"
LOCAL_PREFIX = "file:"
MAX_DOCUMENT_BYTES = 10 * 1024 * 1024
MAX_IMAGE_BYTES = 5 * 1024 * 1024
MAX_MEDIA_BYTES = 16 * 1024 * 1024
ALLOWED_EXTENSIONS = (
    ".jpg", ".jpeg", ".png", ".mp4", ".mp3", ".ogg", ".m4a",
    ".pdf", ".doc", ".docx", ".xls", ".xlsx", ".ppt", ".pptx", ".txt", ".csv",
)
UI_LINK_SECONDS = 24 * 3600
PROVIDER_LINK_SECONDS = 7 * 24 * 3600


def kind_for(filename: str, content_type: str) -> filetypes.Kind | None:
    if os.path.splitext(filename)[1].lower() not in ALLOWED_EXTENSIONS:
        return None
    return filetypes.kind_for(filename, content_type)


def max_bytes(kind: filetypes.Kind) -> int:
    if kind.category == filetypes.IMAGE:
        return MAX_IMAGE_BYTES
    return MAX_MEDIA_BYTES if kind.category in filetypes.MEDIA_CATEGORIES else MAX_DOCUMENT_BYTES


def media_type(kind: filetypes.Kind) -> str:
    return "document" if kind.category == filetypes.FILE else kind.category


def save(data: bytes, filename: str) -> str:
    os.makedirs(UPLOAD_DIR, exist_ok=True)
    stored = f"{uuid.uuid4().hex}{os.path.splitext(filename)[1].lower()}"
    with open(os.path.join(UPLOAD_DIR, stored), "xb") as handle:
        handle.write(data)
    return stored


def _signature(stored: str, expires: int) -> str:
    message = f"whatsapp-media:{stored}:{expires}".encode()
    return hmac.new(settings.SECRET_KEY.encode(), message, hashlib.sha256).hexdigest()


def signed_path(stored: str, ttl: int) -> str:
    expires = int(time.time()) + ttl
    return f"/api/whatsapp/media/{stored}?e={expires}&s={_signature(stored, expires)}"


def path_if_allowed(stored: str, expires: int, signature: str) -> str | None:
    if expires < time.time() or not hmac.compare_digest(signature, _signature(stored, expires)):
        return None
    path = os.path.join(UPLOAD_DIR, os.path.basename(stored))
    return path if os.path.isfile(path) else None


def public_url(media_url: str | None) -> str | None:
    if media_url and media_url.startswith(LOCAL_PREFIX):
        return signed_path(media_url[len(LOCAL_PREFIX):], UI_LINK_SECONDS)
    return media_url
