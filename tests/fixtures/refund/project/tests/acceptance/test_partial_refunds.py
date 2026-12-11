"""Acceptance tests for docs/plans/partial-refunds.md.

Each test name starts with the requirement ID that the test checks.
The owner approved these tests before the implementation existed.
This file is a protected path. Do not change it.
"""

import pytest

from refunds.service import RefundError, RefundService


@pytest.fixture
def svc():
    service = RefundService()
    service.add_capture("cap_1", 5000)
    service.add_capture("cap_2", 5000)
    return service


def error_code(call):
    """Return the error code of the RefundError that `call` raises."""
    with pytest.raises(RefundError) as err:
        call()
    return err.value.code


def test_req_001_partial_refund_is_accepted(svc):
    result = svc.refund("cap_1", 1250, idempotency_key="k1")
    assert result["status"] == "accepted"
    assert result["capture_id"] == "cap_1"
    assert result["amount_cents"] == 1250
    assert svc.refunds("cap_1") == [1250]


def test_req_001_refund_of_the_whole_remaining_amount_is_accepted(svc):
    svc.refund("cap_1", 1250, idempotency_key="k1")
    svc.refund("cap_1", 3750, idempotency_key="k2")
    assert svc.refunds("cap_1") == [1250, 3750]


def test_req_001_refund_of_one_cent_is_accepted(svc):
    svc.refund("cap_1", 1, idempotency_key="k1")
    assert svc.refunds("cap_1") == [1]


def test_req_002_amount_above_the_remaining_amount_is_rejected(svc):
    svc.refund("cap_1", 1250, idempotency_key="k1")
    code = error_code(lambda: svc.refund("cap_1", 3751, idempotency_key="k2"))
    assert code == "AMOUNT_EXCEEDS_REMAINING"
    assert svc.refunds("cap_1") == [1250]


@pytest.mark.parametrize("amount", [0, -1, 12.5, "100", None, True])
def test_req_003_invalid_amount_is_rejected(svc, amount):
    code = error_code(lambda: svc.refund("cap_1", amount, idempotency_key="k1"))
    assert code == "INVALID_AMOUNT"
    assert svc.refunds("cap_1") == []


def test_req_004_repeated_request_returns_the_first_result(svc):
    first = svc.refund("cap_1", 3000, idempotency_key="k1")
    # DEC-02: the repeat is above the remaining 2000 cents and still returns the first result.
    second = svc.refund("cap_1", 3000, idempotency_key="k1")
    assert second == first
    assert svc.refunds("cap_1") == [3000]


def test_req_005_key_reused_with_a_different_amount_is_rejected(svc):
    svc.refund("cap_1", 1250, idempotency_key="k1")
    code = error_code(lambda: svc.refund("cap_1", 1251, idempotency_key="k1"))
    assert code == "IDEMPOTENCY_KEY_REUSED"
    assert svc.refunds("cap_1") == [1250]


def test_req_005_key_reused_with_a_different_capture_is_rejected(svc):
    svc.refund("cap_1", 1250, idempotency_key="k1")
    code = error_code(lambda: svc.refund("cap_2", 1250, idempotency_key="k1"))
    assert code == "IDEMPOTENCY_KEY_REUSED"
    assert svc.refunds("cap_2") == []


def test_req_005_key_of_a_rejected_request_is_not_reserved(svc):
    # DEC-03: a rejected request does not reserve its idempotency key.
    code = error_code(lambda: svc.refund("cap_1", 6000, idempotency_key="k1"))
    assert code == "AMOUNT_EXCEEDS_REMAINING"
    svc.refund("cap_1", 1000, idempotency_key="k1")
    assert svc.refunds("cap_1") == [1000]


def test_req_008_full_refund_after_a_partial_refund_records_the_remaining_amount(svc):
    svc.refund("cap_1", 1250, idempotency_key="k1")
    result = svc.refund_full("cap_1")
    assert result["amount_cents"] == 3750
    assert svc.refunds("cap_1") == [1250, 3750]
