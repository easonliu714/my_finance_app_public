"""Synthetic-only L1 native-batch chain regressions; no official verdict."""
import json
import os
from unittest.mock import patch
import tempfile
import unittest
from pathlib import Path

from issue13_lab_l1_batch_chain_audit import audit_chain, main
from issue13_lab_l1_official_pdf_audit import (
    ENGINE, EXPECTED_SHA256, PERIOD, TIER,
    MAY_JUNE_SORTED_SHA256, MAY_JUNE_PERIOD,
)


def page(n, total, text):
    return {"page": n, "page_count": total, "pdf_sha256": EXPECTED_SHA256,
            "engine": ENGINE, "period": PERIOD, "tier": TIER, "text": text}


def write_batch(root, start, rows, request="123456"):
    target = root / f"l1-pages-{start}-{request}.jsonl"
    target.write_text("".join(json.dumps(row) + "\n" for row in rows),
                      encoding="utf-8")
    return target


class ChainTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)

    def test_owner_sorted_chain_scope_and_exact_counts(self):
        def owner_row(i, count=50):
            row = page(i, 5, " ".join(
                f"AB{n:08d}" for n in range((i - 1) * 50, (i - 1) * 50 + count)))
            row["period"] = MAY_JUNE_PERIOD
            row["pdf_sha256"] = MAY_JUNE_SORTED_SHA256
            return row
        write_batch(self.root, 1, [owner_row(i) for i in range(1, 5)])
        write_batch(self.root, 5, [owner_row(5)])
        with patch("issue13_lab_l1_batch_audit.MAY_JUNE_PAGES", 5), \
             patch("issue13_lab_l1_official_pdf_audit.MAY_JUNE_PAGES", 5):
            result = audit_chain(self.root, owner_may_june_sorted=True)
            self.assertEqual(result["canonical_tokens"], 250)
            self.assertEqual(result["global_not_win_authority"], "HOLD")
            self.assertEqual(result["extraction_completeness"], "UNATTESTED")
            write_batch(self.root, 5, [owner_row(5, 49)])
            with self.assertRaisesRegex(ValueError, "L1_BATCH_OWNER_TOKEN_COUNT"):
                audit_chain(self.root, owner_may_june_sorted=True)
        with self.assertRaisesRegex(ValueError, "L1_BATCH_SOURCE_SCOPE"):
            audit_chain(self.root)

    def test_owner_chain_output_never_overwrites_input_or_racing_report(self):
        batch = write_batch(self.root, 1, [page(1, 1, "AB12345678")])
        before = batch.read_bytes()
        with tempfile.TemporaryDirectory() as tmp:
            alias = Path(tmp) / "alias"
            os.link(batch, alias)
            args = ["--official-pdf", "fixture", "--batch-dir", str(self.root)]
            self.assertEqual(main(args + ["--output", str(alias)]), 49)
            self.assertEqual(batch.read_bytes(), before)
            output = Path(tmp) / "new.json"
            def identity(_):
                output.write_bytes(b"concurrent")
                return {"sha256": EXPECTED_SHA256}
            with patch("issue13_lab_l1_batch_chain_audit.pdf_identity",
                       side_effect=identity):
                self.assertEqual(main(args + ["--output", str(output)]), 49)
            self.assertEqual(output.read_bytes(), b"concurrent")

    def test_two_batches_complete_structural_only(self):
        write_batch(self.root, 1, [page(i, 6, f"AB{i:08d}") for i in range(1, 5)])
        write_batch(self.root, 5, [page(i, 6, f"AB{i:08d}") for i in range(5, 7)])
        result = audit_chain(self.root)
        self.assertEqual(result["pages"], 6)
        self.assertEqual(result["batches"], 2)
        self.assertEqual(result["page_order"], "MONOTONIC")
        self.assertEqual(result["global_not_win_authority"], "HOLD")

    def test_missing_middle_batch_rejected(self):
        write_batch(self.root, 1, [page(i, 9, f"AB{i:08d}") for i in range(1, 5)])
        write_batch(self.root, 9, [page(9, 9, "AB00000009")])
        with self.assertRaisesRegex(ValueError, "L1_CHAIN_GAP_OR_OVERLAP"):
            audit_chain(self.root)

    def test_duplicate_start_rejected(self):
        write_batch(self.root, 1, [page(i, 4, f"AB{i:08d}") for i in range(1, 5)])
        write_batch(self.root, 1, [page(i, 4, f"AB{i:08d}") for i in range(1, 5)], "999999")
        with self.assertRaisesRegex(ValueError, "L1_CHAIN_GAP_OR_OVERLAP"):
            audit_chain(self.root)

    def test_extra_batch_rejected_before_open_after_complete_coverage(self):
        from issue13_lab_l1_batch_chain_audit import _read_batch
        first = write_batch(self.root, 1, [page(1, 1, "AB12345678")])
        extra = write_batch(self.root, 2, [page(2, 2, "AB12345679")])
        with patch("issue13_lab_l1_batch_chain_audit._read_batch",
                   wraps=_read_batch) as reader:
            with self.assertRaisesRegex(ValueError, "L1_CHAIN_PAGE_COUNT_OVERRUN"):
                audit_chain(self.root)
            reader.assert_called_once_with(first)
        self.assertTrue(extra.is_file())

    def test_incomplete_nonterminal_batch_rejected(self):
        write_batch(self.root, 1, [page(1, 5, "AB00000001")])
        with self.assertRaisesRegex(ValueError, "L1_CHAIN_PARTIAL_BATCH"):
            audit_chain(self.root)

    def test_page_count_drift_rejected(self):
        write_batch(self.root, 1, [page(i, 6, f"AB{i:08d}") for i in range(1, 5)])
        write_batch(self.root, 5, [page(i, 7, f"AB{i:08d}") for i in range(5, 8)])
        with self.assertRaisesRegex(ValueError, "L1_CHAIN_PAGE_COUNT_DRIFT"):
            audit_chain(self.root)

    def test_intra_page_sort_inversion_rejected(self):
        write_batch(self.root, 1, [page(1, 1, "CD12345678 AB12345678")])
        with self.assertRaisesRegex(ValueError, "L1_BATCH_INTRA_PAGE_SORT_UNPROVEN"):
            audit_chain(self.root)

    def test_duplicate_json_field_rejected(self):
        (self.root / "l1-pages-1-123456.jsonl").write_text(
            '{"page":1,"page":2}\n', encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "DUPLICATE_PAGE_EVIDENCE_FIELD"):
            audit_chain(self.root)

    def test_deeply_nested_json_returns_controlled_hold_report(self):
        (self.root / "l1-pages-1-123456.jsonl").write_text(
            "[" * 2000 + "0" + "]" * 2000 + "\n", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "L1_CHAIN_JSONL_INVALID"):
            audit_chain(self.root)
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "hold.json"
            with patch("issue13_lab_l1_batch_chain_audit.pdf_identity",
                       return_value={"sha256": EXPECTED_SHA256}):
                self.assertEqual(main(["--official-pdf", "fixture",
                    "--batch-dir", str(self.root), "--output", str(output)]), 49)
            report = json.loads(output.read_text(encoding="utf-8"))
            self.assertEqual(report["page_evidence"], "HOLD")
            self.assertEqual(report["global_not_win_authority"], "HOLD")

    def test_nested_object_rejected_but_quoted_brackets_and_escapes_allowed(self):
        from issue13_lab_l1_batch_chain_audit import _read_batch
        valid = page(1, 1, 'AB12345678 [text] {"quoted"} \\')
        batch = write_batch(self.root, 1, [valid])
        self.assertEqual(_read_batch(batch), [valid])
        invalid = dict(valid, text={"nested": "AB12345678"})
        write_batch(self.root, 1, [invalid])
        with self.assertRaisesRegex(ValueError, "L1_CHAIN_JSONL_INVALID"):
            _read_batch(batch)

    def test_unbounded_page_filename_rejected_before_integer_conversion(self):
        (self.root / "l1-pages-1234567-1.jsonl").write_text("x")
        with self.assertRaisesRegex(ValueError, "L1_CHAIN_UNEXPECTED_ENTRY"):
            audit_chain(self.root)

    def test_actual_read_budget_checked_even_if_stat_is_stale(self):
        from issue13_lab_l1_batch_chain_audit import _read_batch
        batch = write_batch(self.root, 1, [page(1, 1, "AB12345678")])
        with patch("issue13_lab_l1_batch_chain_audit.MAX_BATCH_BYTES", 10), \
             patch.object(Path, "stat", return_value=os.stat_result(
                 (0o100644, 0, 0, 1, 0, 0, 1, 0, 0, 0))):
            with self.assertRaisesRegex(ValueError, "L1_CHAIN_BATCH_BYTES_BUDGET"):
                _read_batch(batch)

    def test_over_budget_line_rejected(self):
        (self.root / "l1-pages-1-123456.jsonl").write_bytes(b"x" * 1000001 + b"\n")
        with self.assertRaisesRegex(ValueError, "L1_CHAIN_JSONL_LINE_BUDGET"):
            audit_chain(self.root)

    def test_symlink_and_unexpected_file_rejected(self):
        write_batch(self.root, 1, [page(1, 1, "AB12345678")])
        (self.root / "untrusted.txt").write_text("x", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "L1_CHAIN_UNEXPECTED_ENTRY"):
            audit_chain(self.root)
        (self.root / "untrusted.txt").unlink()
        (self.root / "l1-pages-2-123456.jsonl").symlink_to(
            self.root / "l1-pages-1-123456.jsonl")
        with self.assertRaisesRegex(ValueError, "L1_CHAIN_UNEXPECTED_ENTRY"):
            audit_chain(self.root)

    def test_cross_batch_unicode_ambiguity_rejected(self):
        write_batch(self.root, 1, [page(i, 5, f"AB{i:08d}") for i in range(1, 5)])
        write_batch(self.root, 5, [page(5, 5, "ＡＢ１２３４５６７８")])
        with self.assertRaisesRegex(ValueError, "UNICODE_COMPATIBILITY_TOKEN_AMBIGUITY"):
            audit_chain(self.root)


if __name__ == "__main__":
    unittest.main()
