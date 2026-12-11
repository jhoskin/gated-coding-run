"""Acceptance test for REQ-006: generated cases against a reference model.

The test sends generated request sequences to the service. A reference model
of three lines says which requests the service accepts. A seed makes each run
repeatable. The CI job sets a seed that the repository does not hold.
The owner approved this test before the implementation existed.
This file is a protected path. Do not change it.
"""

import os
import random

import pytest

from refunds.service import RefundError, RefundService

SEED = int(os.environ.get("REFUND_INVARIANT_SEED", "20261209"))
CASES = int(os.environ.get("REFUND_INVARIANT_CASES", "300"))


def test_req_006_recorded_refunds_stay_at_or_below_the_captured_amount():
    assert CASES >= 100
    rng = random.Random(SEED)
    for case in range(CASES):
        captured = rng.randint(1, 100_000)
        service = RefundService()
        service.add_capture("cap", captured)
        expected_total = 0
        for step in range(rng.randint(1, 12)):
            amount = rng.randint(1, captured)
            key = f"{case}-{step}"
            if amount <= captured - expected_total:
                service.refund("cap", amount, idempotency_key=key)
                expected_total += amount
            else:
                with pytest.raises(RefundError) as err:
                    service.refund("cap", amount, idempotency_key=key)
                assert err.value.code == "AMOUNT_EXCEEDS_REMAINING"
            assert service.refunded_total("cap") == expected_total
            assert service.refunded_total("cap") <= captured
