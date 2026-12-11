"""Tests for the behavior that existed before the partial refund feature."""

import pytest

from refunds.service import RefundError, RefundService


@pytest.fixture
def svc():
    service = RefundService()
    service.add_capture("cap_1", 5000)
    return service


def test_full_refund_records_the_captured_amount(svc):
    result = svc.refund_full("cap_1")
    assert result == {"status": "accepted", "capture_id": "cap_1", "amount_cents": 5000}
    assert svc.refunds("cap_1") == [5000]
    assert svc.refunded_total("cap_1") == 5000


def test_second_full_refund_is_rejected(svc):
    svc.refund_full("cap_1")
    with pytest.raises(RefundError) as err:
        svc.refund_full("cap_1")
    assert err.value.code == "ALREADY_REFUNDED"
    assert svc.refunds("cap_1") == [5000]


def test_unknown_capture_is_rejected(svc):
    with pytest.raises(RefundError) as err:
        svc.refund_full("cap_404")
    assert err.value.code == "CAPTURE_NOT_FOUND"
