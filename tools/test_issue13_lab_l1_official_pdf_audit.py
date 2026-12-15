"""L1 negative/positive contract tests use synthetic data, never official PASS."""
import hashlib
import json
import os
import tempfile
import unittest
from unittest.mock import patch
from pathlib import Path

from issue13_lab_l1_official_pdf_audit import (
    ENGINE, EXPECTED_SHA256, PERIOD, TIER, MAY_JUNE_SORTED_SHA256,
    MAY_JUNE_PERIOD, MAY_JUNE_PAGES, MAY_JUNE_TOKENS_PER_PAGE,
    audit_pages, pdf_identity, read_jsonl, main,
)


def page(number, total, text):
    return {"page": number, "page_count": total,
            "pdf_sha256": EXPECTED_SHA256, "engine": ENGINE,
            "period": PERIOD, "tier": TIER, "text": text}


def owner_page(number, total, first, count=50):
    result = page(number, total, " ".join(
        f"AB{i:08d}" for i in range(first, first + count)))
    result["period"] = MAY_JUNE_PERIOD
    result["pdf_sha256"] = MAY_JUNE_SORTED_SHA256
    return result


class L1AuditTest(unittest.TestCase):
    def test_audit_never_overwrites_source_or_existing_evidence(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            pdf = root / "source.pdf"
            pages = root / "pages.jsonl"
            report = root / "previous.json"
            pdf.write_bytes(b"immutable pdf fixture")
            pages.write_bytes(b"immutable page fixture")
            report.write_bytes(b"previous report")
            alias = root / "pdf-hardlink"
            os.link(pdf, alias)
            symlink = root / "pages-symlink"
            symlink.symlink_to(pages)
            broken = root / "broken-symlink"
            broken.symlink_to(root / "absent")
            for output in (pdf, pages, report, alias, symlink, broken):
                with self.subTest(output=output.name):
                    self.assertEqual(main(["--official-pdf", str(pdf),
                        "--pages-jsonl", str(pages), "--output", str(output)]), 49)
            self.assertEqual(pdf.read_bytes(), b"immutable pdf fixture")
            self.assertEqual(pages.read_bytes(), b"immutable page fixture")
            self.assertEqual(report.read_bytes(), b"previous report")
            self.assertFalse((root / "absent").exists())

    def test_audit_output_race_fails_closed_without_clobber(self):
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "report.json"
            def source_identity(_):
                output.write_bytes(b"concurrent evidence")
                return {"sha256": EXPECTED_SHA256}
            with patch("issue13_lab_l1_official_pdf_audit.pdf_identity", side_effect=source_identity), \
                 patch("issue13_lab_l1_official_pdf_audit.read_jsonl", return_value=[
                     page(1, 1, "AB12345678")]):
                self.assertEqual(main(["--official-pdf", "fixture",
                    "--pages-jsonl", "fixture", "--output", str(output)]), 49)
            self.assertEqual(output.read_bytes(), b"concurrent evidence")

    def test_audit_new_report_remains_fail_closed(self):
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "new.json"
            with patch("issue13_lab_l1_official_pdf_audit.pdf_identity", return_value={
                "sha256": EXPECTED_SHA256}), \
                 patch("issue13_lab_l1_official_pdf_audit.read_jsonl", return_value=[
                     page(1, 1, "AB12345678")]):
                self.assertEqual(main(["--official-pdf", "fixture",
                    "--pages-jsonl", "fixture", "--output", str(output)]), 0)
            report = json.loads(output.read_text(encoding="utf-8"))
            self.assertEqual(report["global_not_win_authority"], "HOLD")
            self.assertEqual(report["page_evidence"],
                             "STRUCTURAL_AUDIT_PASS_UNATTESTED_EXTRACTION")

    def test_owner_scope_exact_page_and_token_count_contract(self):
        self.assertEqual(MAY_JUNE_PAGES * MAY_JUNE_TOKENS_PER_PAGE, 3850000)
        with self.assertRaisesRegex(ValueError, "PAGE_COVERAGE_OR_ORDER_MISMATCH"):
            audit_pages([owner_page(1, 2, 1)], owner_may_june_sorted=True)
        with self.assertRaisesRegex(ValueError, "OWNER_PAGE_TOKEN_COUNT_MISMATCH"):
            audit_pages([owner_page(1, 77000, 1, 49)], owner_may_june_sorted=True)
        with self.assertRaisesRegex(ValueError, "INCOMPLETE_PAGE_COVERAGE"):
            audit_pages([owner_page(1, 77000, 1)], owner_may_june_sorted=True)

    def test_owner_scope_wrong_period_or_draw_role_rejected(self):
        wrong = owner_page(1, 77000, 1)
        wrong["pdf_sha256"] = "bd80ee884233f7f38ad9004622d2bb004204f2dca50de373788e022c7018dba6"
        with self.assertRaisesRegex(ValueError, "PAGE_EVIDENCE_SOURCE_OR_SCOPE_MISMATCH"):
            audit_pages([wrong], owner_may_june_sorted=True)
        with self.assertRaisesRegex(ValueError, "PAGE_EVIDENCE_SOURCE_OR_SCOPE_MISMATCH"):
            audit_pages([], pdf_sha256=wrong["pdf_sha256"], owner_may_june_sorted=True)
        wrong["pdf_sha256"] = MAY_JUNE_SORTED_SHA256
        wrong["period"] = PERIOD
        with self.assertRaisesRegex(ValueError, "PAGE_EVIDENCE_SOURCE_OR_SCOPE_MISMATCH"):
            audit_pages([wrong], owner_may_june_sorted=True)

    def test_owner_scope_bounded_order_and_complete_synthetic_only(self):
        # Reduced page count is injected only in this synthetic unit test.
        with patch("issue13_lab_l1_official_pdf_audit.MAY_JUNE_PAGES", 2):
            result = audit_pages(iter([owner_page(1, 2, 1), owner_page(2, 2, 51)]),
                                 owner_may_june_sorted=True)
            self.assertEqual(result["canonical_tokens"], 100)
            self.assertEqual(result["unique_tokens"], 100)
            self.assertEqual(result["global_not_win_authority"], "HOLD")
            self.assertEqual(result["extraction_completeness"], "UNATTESTED")
            with self.assertRaisesRegex(ValueError, "DUPLICATE_INVOICE_TOKEN"):
                audit_pages([owner_page(1, 2, 1), owner_page(2, 2, 50)],
                            owner_may_june_sorted=True)
            with self.assertRaisesRegex(ValueError, "GLOBAL_PAGE_SORT_ORDER_UNPROVEN"):
                audit_pages([owner_page(1, 2, 51), owner_page(2, 2, 1)],
                            owner_may_june_sorted=True)

    def test_synthetic_sorted_pages_only_structural_audit_not_verdict(self):
        result = audit_pages([page(1, 2, "AB12345678 CD12345678"),
                              page(2, 2, "EF12345678 GH12345678")])
        self.assertEqual(result["canonical_tokens"], 4)
        self.assertEqual(result["global_not_win_authority"], "HOLD")
        self.assertEqual(result["extraction_completeness"], "UNATTESTED")

    def test_intra_page_inversion_rejected_before_monotonic_claim(self):
        with self.assertRaisesRegex(ValueError, "INTRA_PAGE_SORT_ORDER_UNPROVEN"):
            audit_pages([page(1, 1, "CD12345678 AB12345678")])

    def test_overrun_rejected_without_consuming_remaining_stream(self):
        def rows():
            yield page(1, 1, "AB12345678")
            yield page(2, 1, "CD12345678")
            self.fail("audit consumed evidence beyond declared page count")
        with self.assertRaisesRegex(ValueError, "PAGE_COVERAGE_OR_ORDER_MISMATCH"):
            audit_pages(rows())

    def test_missing_page_rejected(self):
        with self.assertRaisesRegex(ValueError, "INCOMPLETE_PAGE_COVERAGE"):
            audit_pages([page(1, 2, "AB12345678")])

    def test_out_of_order_pages_rejected(self):
        with self.assertRaisesRegex(ValueError, "PAGE_COVERAGE_OR_ORDER_MISMATCH"):
            audit_pages([page(2, 2, "AB12345678")])

    def test_cross_page_sort_inversion_rejected(self):
        with self.assertRaisesRegex(ValueError, "GLOBAL_PAGE_SORT_ORDER_UNPROVEN"):
            audit_pages([page(1, 2, "CD12345678"), page(2, 2, "AB12345678")])

    def test_legacy_scope_cannot_override_expected_source_hash(self):
        wrong = page(1, 1, "AB12345678")
        wrong["pdf_sha256"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "PAGE_EVIDENCE_SOURCE_OR_SCOPE_MISMATCH"):
            audit_pages([wrong], pdf_sha256=wrong["pdf_sha256"])

    def test_legacy_cross_page_boundary_duplicate_rejected(self):
        with self.assertRaisesRegex(ValueError, "DUPLICATE_INVOICE_TOKEN"):
            audit_pages(iter([page(1, 2, "AB12345678 CD12345678"),
                              page(2, 2, "CD12345678 EF12345678")]))

    def test_legacy_nonadjacent_duplicate_fails_order(self):
        with self.assertRaisesRegex(ValueError, "GLOBAL_PAGE_SORT_ORDER_UNPROVEN"):
            audit_pages(iter([page(1, 3, "AB12345678"),
                              page(2, 3, "CD12345678"),
                              page(3, 3, "AB12345678")]))

    def test_duplicate_invoice_rejected(self):
        with self.assertRaisesRegex(ValueError, "DUPLICATE_INVOICE_TOKEN"):
            audit_pages([page(1, 2, "AB12345678"), page(2, 2, "AB12345678")])

    def test_unicode_fullwidth_ambiguity_rejected(self):
        with self.assertRaisesRegex(ValueError, "UNICODE_COMPATIBILITY_TOKEN_AMBIGUITY"):
            audit_pages([page(1, 1, "ＡＢ１２３４５６７８ AB12345678")])

    def test_period_or_tier_mismatch_rejected(self):
        altered = page(1, 1, "AB12345678")
        altered["period"] = "115-05-06"
        with self.assertRaisesRegex(ValueError, "PAGE_EVIDENCE_SOURCE_OR_SCOPE_MISMATCH"):
            audit_pages([altered])

    def test_unexpected_field_rejected(self):
        altered = page(1, 1, "AB12345678")
        altered["verdict"] = "NOT_WIN"
        with self.assertRaisesRegex(ValueError, "PAGE_EVIDENCE_SCHEMA_MISMATCH"):
            audit_pages([altered])

    def test_streaming_pdf_identity_synthetic_injected_expectation_only(self):
        data = b"%PDF-1.7\nSYNTHETIC-TEST-ONLY\n%%EOF\n"
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "fake.pdf"
            path.write_bytes(data)
            result = pdf_identity(path, expected_bytes=len(data),
                                  expected_sha256=hashlib.sha256(data).hexdigest())
            self.assertEqual(result["bytes"], len(data))
            with self.assertRaisesRegex(ValueError, "PDF_OFFICIAL_BYTES_SHA_MISMATCH"):
                pdf_identity(path)

    def test_duplicate_json_keys_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "pages.jsonl"
            path.write_text('{"page":1,"page":2}\n', encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "DUPLICATE_PAGE_EVIDENCE_FIELD"):
                list(read_jsonl(path))

    def test_full_jsonl_rejects_nested_structure_before_decode(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "pages.jsonl"
            for invalid in ("[" * 2000 + "0" + "]" * 2000,
                            '{"text":{"nested":"AB12345678"}}'):
                path.write_text(invalid + "\n", encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "PAGE_EVIDENCE_JSONL_INVALID"):
                    list(read_jsonl(path))
            output = Path(tmp) / "hold.json"
            with patch("issue13_lab_l1_official_pdf_audit.pdf_identity",
                       return_value={"sha256": EXPECTED_SHA256}):
                self.assertEqual(main(["--official-pdf", "fixture",
                    "--pages-jsonl", str(path), "--output", str(output)]), 49)
            report = json.loads(output.read_text(encoding="utf-8"))
            self.assertEqual(report["page_evidence"], "HOLD")
            self.assertEqual(report["global_not_win_authority"], "HOLD")

    def test_full_jsonl_rejects_utf8_byte_overrun_before_decode(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "pages.jsonl"
            # Character count is within the old limit, encoded bytes are not.
            data = json.dumps(page(1, 1, "AB12345678" + "中" * 750000),
                              ensure_ascii=False) + "\n"
            self.assertLess(len(data), 2100000)
            self.assertGreater(len(data.encode("utf-8")), 2100000)
            path.write_bytes(data.encode("utf-8"))
            with self.assertRaisesRegex(ValueError, "PAGE_EVIDENCE_LINE_UNBOUNDED"):
                list(read_jsonl(path))

    def test_full_jsonl_invalid_utf8_is_controlled_hold(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "pages.jsonl"
            path.write_bytes(b'{"text":"\xff"}\n')
            with self.assertRaisesRegex(ValueError, "PAGE_EVIDENCE_JSONL_INVALID"):
                list(read_jsonl(path))

    def test_full_jsonl_preserves_quoted_brackets_and_escapes(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "pages.jsonl"
            expected = page(1, 1, 'AB12345678 [text] {"quoted"} \\')
            path.write_text(json.dumps(expected) + "\n", encoding="utf-8")
            self.assertEqual(list(read_jsonl(path)), [expected])

    def test_page_text_embedded_in_lowercase_word_not_token(self):
        with self.assertRaisesRegex(ValueError, "PAGE_WITHOUT_CANONICAL_TOKENS"):
            audit_pages([page(1, 1, "abcAB12345678def")])

    def test_no_empty_page_is_accepted_as_complete(self):
        with self.assertRaisesRegex(ValueError, "PAGE_WITHOUT_CANONICAL_TOKENS"):
            audit_pages([page(1, 1, "cover page only")])


if __name__ == "__main__":
    unittest.main()
