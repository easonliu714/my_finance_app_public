from pathlib import Path
import unittest

from issue13_lab_sep_oct_source_gate import source_scope
from issue13_lab_l1_period_source import require_source


class SepOctSourceGateTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        root = Path(__file__).resolve().parents[1]
        cls.dart = (root / "lib/issue13_lab_sep_oct_descriptor.dart").read_text(
            encoding="utf-8")
        cls.kotlin = (root / "packages/flutter_pdf_text/android/src/main/kotlin/"
                      "me/movenext/flutter_pdf_text/LabL1PeriodSourceIdentity.kt").read_text(
                          encoding="utf-8")
        cls.sorted = require_source("115-09-10", "cloud-500", "SORTED")
        cls.draw = require_source("115-09-10", "cloud-500", "DRAW_ORDER")

    def test_exact_sources_are_parity_bound(self):
        report = source_scope(self.dart, self.kotlin)
        self.assertIn("SEP_OCT_SORTED_SHA256=" + self.sorted.sha256, report)
        self.assertIn("SEP_OCT_DRAW_ORDER_SHA256=" + self.draw.sha256, report)
        self.assertIn("SEP_OCT_OFFICIAL_PDF_IO=NOT_RUN_IN_CI", report)
        self.assertIn("SEP_OCT_GLOBAL_NOT_WIN=HOLD", report)

    def test_cross_role_and_wrong_metadata_rejected(self):
        for dart, kotlin in [
            (self.dart.replace(self.sorted.sha256, self.draw.sha256), self.kotlin),
            (self.dart, self.kotlin.replace(self.draw.url, self.sorted.url)),
            (self.dart.replace("87000", "77000"), self.kotlin),
            (self.dart, self.kotlin.replace("135200171L", "165808376L")),
            (self.dart + "\nstatic const period = '115-09-10';", self.kotlin),
        ]:
            with self.subTest():
                with self.assertRaisesRegex(ValueError, "SOURCE_PIN_MISMATCH"):
                    source_scope(dart, kotlin)
