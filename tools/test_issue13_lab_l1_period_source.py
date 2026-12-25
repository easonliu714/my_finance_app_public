import contextlib
import io
import os
from pathlib import Path
import unittest
from unittest.mock import patch

from issue13_lab_l1_period_source import (
    require_source, verify_source, verify_pair, main,
)

PERIOD = "115-09-10"
TIER = "cloud-500"
SORTED = os.environ.get("LAB_C500_SORTED_PDF")
DRAW = os.environ.get("LAB_C500_DRAW_PDF")
REAL = bool(SORTED and DRAW)


class DescriptorTests(unittest.TestCase):
    def test_explicit_roles_have_distinct_pins(self):
        s = require_source(PERIOD, TIER, "SORTED")
        d = require_source(PERIOD, TIER, "DRAW_ORDER")
        self.assertEqual(s.bytes, 135200171)
        self.assertEqual(d.bytes, 165808376)
        self.assertEqual(s.page_count, d.page_count)
        self.assertEqual(s.official_group_count, 4350000)
        self.assertNotEqual(s.sha256, d.sha256)
        self.assertNotEqual(s.storage_namespace(), d.storage_namespace())

    def test_reject_unregistered_period_tier_role_and_types(self):
        for period, tier, role in [
            ("115-07-08", TIER, "SORTED"), ("115-05-06", TIER, "SORTED"),
            (PERIOD, "cloud-1000", "SORTED"), (PERIOD, TIER, "sorted"),
            (PERIOD, TIER, []), (None, TIER, "DRAW_ORDER"),
        ]:
            with self.subTest(period=period, tier=tier, role=role):
                with self.assertRaisesRegex(ValueError, "UNSUPPORTED"):
                    require_source(period, tier, role)

    def test_pinned_hash_forwarded_and_digest_failure_propagates(self):
        with patch("issue13_lab_l1_period_source.pdf_identity",
                   side_effect=ValueError("PDF_OFFICIAL_BYTES_SHA_MISMATCH")) as check:
            path = Path(__file__)
            with self.assertRaisesRegex(ValueError, "SHA_MISMATCH"):
                verify_source(path, period=PERIOD, tier=TIER, role="SORTED")
            pin = require_source(PERIOD, TIER, "SORTED")
            check.assert_called_once_with(path, expected_bytes=pin.bytes,
                                          expected_sha256=pin.sha256)


@unittest.skipUnless(REAL, "real official pair not supplied")
class RealOfficialPairTests(unittest.TestCase):
    def test_real_pair_verified_only_source_custody(self):
        report = verify_pair(SORTED, DRAW, period=PERIOD, tier=TIER)
        self.assertEqual(report["pair_source_bytes"], "PASS")
        self.assertEqual(report["global_not_win_authority"], "HOLD")
        self.assertEqual(report["owner_device"], "HOLD")
        for item, role in zip(report["sources"], ("SORTED", "DRAW_ORDER")):
            self.assertEqual(item["descriptor"]["role"], role)
            self.assertEqual(item["observed"]["sha256"], item["descriptor"]["sha256"])
            self.assertEqual(item["observed"]["bytes"], item["descriptor"]["bytes"])
            self.assertEqual(item["renderer_evidence"], "NOT_RUN")

    def test_swapped_role_refused(self):
        with self.assertRaisesRegex(ValueError, "SIZE_EXCEEDED|SHA_MISMATCH"):
            verify_pair(DRAW, SORTED, period=PERIOD, tier=TIER)

    def test_same_file_refused_before_hash(self):
        with self.assertRaisesRegex(ValueError, "ROLE_ALIAS"):
            verify_pair(SORTED, SORTED, period=PERIOD, tier=TIER)

    def test_short_file_rejected(self):
        with self.assertRaisesRegex(ValueError, "SHA_MISMATCH"):
            verify_source(Path(__file__), period=PERIOD, tier=TIER, role="SORTED")

    def test_cli_rejects_wrong_period(self):
        with contextlib.redirect_stdout(io.StringIO()) as output:
            code = main(["--period", "115-07-08", "--tier", TIER,
                         "--sorted-pdf", SORTED, "--draw-pdf", DRAW])
        self.assertEqual(code, 49)
        self.assertIn('"pair_source_bytes": "HOLD"', output.getvalue())


if __name__ == "__main__":
    unittest.main()
