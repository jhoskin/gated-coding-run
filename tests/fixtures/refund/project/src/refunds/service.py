"""In-memory refund service. Amounts are integer cents."""

from __future__ import annotations

from dataclasses import dataclass, field


class RefundError(Exception):
    """A rejected request. `code` is a stable error code."""

    def __init__(self, code: str) -> None:
        super().__init__(code)
        self.code = code


@dataclass
class _Capture:
    amount_cents: int
    refunds: list[int] = field(default_factory=list)


class RefundService:
    def __init__(self) -> None:
        self._captures: dict[str, _Capture] = {}

    def add_capture(self, capture_id: str, amount_cents: int) -> None:
        self._captures[capture_id] = _Capture(amount_cents)

    def refunds(self, capture_id: str) -> list[int]:
        """Return the recorded refund amounts of a capture, oldest first."""
        return list(self._capture(capture_id).refunds)

    def refunded_total(self, capture_id: str) -> int:
        return sum(self._capture(capture_id).refunds)

    def refund_full(self, capture_id: str) -> dict:
        """Refund the full captured amount."""
        capture = self._capture(capture_id)
        if capture.refunds:
            raise RefundError("ALREADY_REFUNDED")
        capture.refunds.append(capture.amount_cents)
        return {
            "status": "accepted",
            "capture_id": capture_id,
            "amount_cents": capture.amount_cents,
        }

    def _capture(self, capture_id: str) -> _Capture:
        try:
            return self._captures[capture_id]
        except KeyError:
            raise RefundError("CAPTURE_NOT_FOUND") from None
