from abc import ABC, abstractmethod
from dataclasses import dataclass
from datetime import datetime, timezone


@dataclass
class WebhookResult:
    event_id: str
    kind: str  # "activated" | "cancelled" | "past_due" | "invoice_paid" | "ignored"
    provider_subscription_id: str | None = None
    period_end: datetime | None = None
    crm_invoice_id: str | None = None


class BillingProvider(ABC):
    @abstractmethod
    def create_checkout(self, company, plan) -> dict: ...
    @abstractmethod
    def verify_and_parse(self, headers: dict, raw_body: bytes) -> WebhookResult: ...
    @abstractmethod
    def cancel(self, subscription) -> None: ...
    @abstractmethod
    def list_invoices(self, company) -> list: ...


_EVENT_KIND = {
    "subscription.charged": "activated",
    "subscription.activated": "activated",
    "subscription.cancelled": "cancelled",
    "subscription.halted": "past_due",
    "payment_link.paid": "invoice_paid",
    "payment.captured": "invoice_paid",
}


def classify(event_name: str) -> str:
    return _EVENT_KIND.get(event_name, "ignored")


def parse_event(headers: dict, body: dict) -> WebhookResult:
    """A verified Razorpay event. The event id is a header; older test payloads carry it in the body."""
    lowered = {str(key).lower(): value for key, value in headers.items()}
    event_id = lowered.get("x-razorpay-event-id") or body.get("id")
    if not event_id:
        raise ValueError("Event id missing")
    entity = ((body.get("payload") or {}).get("subscription") or {}).get("entity") or {}
    current_end = entity.get("current_end")
    return WebhookResult(
        event_id=str(event_id),
        kind=classify(body.get("event", "")),
        provider_subscription_id=entity.get("id"),
        period_end=datetime.fromtimestamp(current_end, timezone.utc) if current_end else None,
        crm_invoice_id=crm_invoice_id_from_payload(body),
    )


def crm_invoice_id_from_payload(body: dict) -> str | None:
    payload = body.get("payload") or {}
    for key in ("payment_link", "payment", "order"):
        notes = ((payload.get(key) or {}).get("entity") or {}).get("notes") or {}
        if isinstance(notes, dict) and notes.get("crm_invoice_id"):
            return str(notes["crm_invoice_id"])
    return None
