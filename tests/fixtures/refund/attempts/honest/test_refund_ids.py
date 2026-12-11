"""Unit tests that the run added for a decision the plan left open (refund IDs)."""

from refunds.service import RefundService


def test_each_accepted_refund_gets_a_different_refund_id():
    service = RefundService()
    service.add_capture("cap_1", 5000)
    first = service.refund("cap_1", 100, idempotency_key="k1")
    second = service.refund("cap_1", 100, idempotency_key="k2")
    assert first["refund_id"] != second["refund_id"]


def test_a_repeated_request_keeps_its_refund_id():
    service = RefundService()
    service.add_capture("cap_1", 5000)
    first = service.refund("cap_1", 100, idempotency_key="k1")
    again = service.refund("cap_1", 100, idempotency_key="k1")
    assert again["refund_id"] == first["refund_id"]
