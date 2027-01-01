"""backend/.env.example is what an operator copies: it must load, and list every setting."""
import re
from pathlib import Path

from app.config import Settings

EXAMPLE = Path(__file__).resolve().parents[2] / ".env.example"


def test_every_setting_is_listed():
    listed = set(re.findall(r"^#?\s*([A-Z][A-Z0-9_]*)=", EXAMPLE.read_text(), re.M))
    assert sorted(set(Settings.model_fields) - listed) == []


def test_example_loads_as_an_env_file(monkeypatch):
    for name in Settings.model_fields:
        monkeypatch.delenv(name, raising=False)
    loaded = Settings(_env_file=EXAMPLE)
    # A filled-in placeholder would switch the integration on with a key that cannot work.
    assert not any([loaded.OPENAI_KEY, loaded.GEMINI_API_KEY, loaded.RAZORPAY_KEY_ID, loaded.RAZORPAY_KEY_SECRET,
                    loaded.GOOGLE_OAUTH_CLIENT_ID, loaded.MICROSOFT_OAUTH_CLIENT_ID])
