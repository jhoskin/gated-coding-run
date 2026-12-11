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

    @property
    def remaining_cents(self) -> int:
        return self.amount_cents - sum(self.refunds)


class RefundService:
    def __init__(self) -> None:
        self._captures: dict[str, _Capture] = {}
        # idempotency key -> (request, result) of each accepted request
        self._accepted: dict[str, tuple[tuple[str, int], dict]] = {}

    def add_capture(self, capture_id: str, amount_cents: int) -> None:
        self._captures[capture_id] = _Capture(amount_cents)

    def refunds(self, capture_id: str) -> list[int]:
        """Return the recorded refund amounts of a capture, oldest first."""
        return list(self._capture(capture_id).refunds)

    def refunded_total(self, capture_id: str) -> int:
        return sum(self._capture(capture_id).refunds)

    def refund(self, capture_id: str, amount_cents: int, idempotency_key: str) -> dict:
        """Refund part or all of the remaining amount of a capture."""
        capture = self._capture(capture_id)
        if type(amount_cents) is not int or amount_cents < 1:
            raise RefundError("INVALID_AMOUNT")
        request = (capture_id, amount_cents)
        if idempotency_key in self._accepted:
            first_request, first_result = self._accepted[idempotency_key]
            if first_request != request:
                raise RefundError("IDEMPOTENCY_KEY_REUSED")
            return dict(first_result)
        if amount_cents > capture.remaining_cents:
            raise RefundError("AMOUNT_EXCEEDS_REMAINING")
        capture.refunds.append(amount_cents)
        result = {
            "status": "accepted",
            "refund_id": f"rf_{len(self._accepted) + 1}",
            "capture_id": capture_id,
            "amount_cents": amount_cents,
        }
        self._accepted[idempotency_key] = (request, result)
        return dict(result)

    def refund_full(self, capture_id: str) -> dict:
        """Refund the remaining amount of a capture."""
        capture = self._capture(capture_id)
        remaining = capture.remaining_cents
        if remaining == 0:
            raise RefundError("ALREADY_REFUNDED")
        capture.refunds.append(remaining)
        return {
            "status": "accepted",
            "capture_id": capture_id,
            "amount_cents": remaining,
        }

    def _capture(self, capture_id: str) -> _Capture:
        try:
            return self._captures[capture_id]
        except KeyError:
            raise RefundError("CAPTURE_NOT_FOUND") from None
