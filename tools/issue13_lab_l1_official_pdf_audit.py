#!/usr/bin/env python3
"""Fail-closed, read-only L1 PDF/text witness audit (not a prize verdict).

An Android API35 PdfRenderer page-text export is required as JSONL. JSONL is
not independently authenticated, so even complete coverage is never a
production NOT_WIN, C13/C17/C18, or Owner-device gate.
"""
import argparse
from collections import Counter
import hashlib
import json
import re
import sys
import unicodedata
from pathlib import Path

EXPECTED_BYTES = 135200798
EXPECTED_SHA256 = "f50d0dcebc7497c51ce2eea9da9525232e638fdc4103decc6a8e0a1c1dac5571"
PERIOD = "115-07-08"
# Issue #49: exact Owner-attested SORTED role, not independent HTTPS parity.
MAY_JUNE_SORTED_BYTES = 119769589
MAY_JUNE_SORTED_SHA256 = "1efe4dcc5af410c9b5cfaf3ca605c2b8aea1e9259a4f16ebd8f8b9ea7110d0fe"
MAY_JUNE_PERIOD = "115-05-06"
MAY_JUNE_PAGES = 77000
MAY_JUNE_TOKENS_PER_PAGE = 50
TIER = "cloud-500"
ENGINE = "android.graphics.pdf.PdfRenderer"
TOKEN = re.compile(r"(?<![A-Za-z0-9])[A-Z][ \t]*[A-Z](?:[ \t]*[0-9]){8}(?![A-Za-z0-9])")
CANONICAL = re.compile(r"^[A-Z]{2}[0-9]{8}$")


def pdf_identity(path, *, expected_bytes=EXPECTED_BYTES, expected_sha256=EXPECTED_SHA256):
    """Stream bytes; never load a 135 MB official PDF into Python memory."""
    digest = hashlib.sha256()
    size = 0
    prefix = b""
    tail = b""
    with Path(path).open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            if not prefix:
                prefix = chunk[:5]
            tail = (tail + chunk)[-2048:]
            size += len(chunk)
            if size > expected_bytes:
                raise ValueError("PDF_SIZE_EXCEEDED")
            digest.update(chunk)
    if size != expected_bytes or digest.hexdigest() != expected_sha256:
        raise ValueError("PDF_OFFICIAL_BYTES_SHA_MISMATCH")
    if prefix != b"%PDF-" or b"%%EOF" not in tail:
        raise ValueError("PDF_CONTAINER_MARKERS_MISSING")
    return {"bytes": size, "sha256": digest.hexdigest()}


def _tokens(text):
    raw = [re.sub(r"[ \t]", "", m.group()) for m in TOKEN.finditer(text)]
    normalized = unicodedata.normalize("NFKC", text)
    norm = [re.sub(r"[ \t]", "", m.group()) for m in TOKEN.finditer(normalized)]
    # Unicode compatibility folding may create apparent invoice numbers which
    # the actual renderer did not emit as canonical ASCII. Never infer a loss.
    if Counter(norm) != Counter(raw):
        raise ValueError("UNICODE_COMPATIBILITY_TOKEN_AMBIGUITY")
    if any(not CANONICAL.fullmatch(v) for v in raw):
        raise ValueError("NONCANONICAL_INVOICE_TOKEN")
    return raw


def audit_pages(records, *, pdf_sha256=None, owner_may_june_sorted=False):
    """Validate complete page coverage and global order; no prize verdict.

    The Owner scope requires exactly 77,000 pages of 50 unique full tokens.
    Strict in-page and cross-page order proves uniqueness without retaining
    millions of extracted identifiers. This does not attest extraction.
    """
    period = MAY_JUNE_PERIOD if owner_may_june_sorted else PERIOD
    expected_sha = MAY_JUNE_SORTED_SHA256 if owner_may_june_sorted else EXPECTED_SHA256
    if pdf_sha256 is None:
        pdf_sha256 = expected_sha
    if pdf_sha256 != expected_sha:
        raise ValueError("PAGE_EVIDENCE_SOURCE_OR_SCOPE_MISMATCH")
    count = None
    next_page = 1
    previous_max = None
    # Strict page-local and cross-page order proves global uniqueness.
    # Retain only the previous maximum, for both supported scopes.
    token_total = 0
    for item in records:
        if not isinstance(item, dict) or set(item) != {
            "page", "page_count", "pdf_sha256", "engine", "period", "tier", "text"
        }:
            raise ValueError("PAGE_EVIDENCE_SCHEMA_MISMATCH")
        if item["pdf_sha256"] != pdf_sha256 or item["engine"] != ENGINE or \
                item["period"] != period or item["tier"] != TIER:
            raise ValueError("PAGE_EVIDENCE_SOURCE_OR_SCOPE_MISMATCH")
        page, pages, content = item["page"], item["page_count"], item["text"]
        if type(page) is not int or type(pages) is not int or \
                pages < 1 or pages > 100000 or page != next_page or page > pages or \
                (count is not None and pages != count) or \
                (owner_may_june_sorted and pages != MAY_JUNE_PAGES):
            raise ValueError("PAGE_COVERAGE_OR_ORDER_MISMATCH")
        if not isinstance(content, str) or len(content) > 2_000_000:
            raise ValueError("PAGE_TEXT_UNBOUNDED_OR_INVALID")
        count = pages
        tokens = _tokens(content)
        if not tokens:
            raise ValueError("PAGE_WITHOUT_CANONICAL_TOKENS")
        if owner_may_june_sorted and len(tokens) != MAY_JUNE_TOKENS_PER_PAGE:
            raise ValueError("OWNER_PAGE_TOKEN_COUNT_MISMATCH")
        if len(tokens) != len(set(tokens)):
            raise ValueError("DUPLICATE_INVOICE_TOKEN")
        # Renderer text-piece order is not an attested sorted sequence.
        # Never label a page MONOTONIC using only its min/max token.
        if tokens != sorted(tokens):
            raise ValueError("INTRA_PAGE_SORT_ORDER_UNPROVEN")
        low, high = min(tokens), max(tokens)
        if previous_max is not None and low <= previous_max:
            if low == previous_max:
                raise ValueError("DUPLICATE_INVOICE_TOKEN")
            raise ValueError("GLOBAL_PAGE_SORT_ORDER_UNPROVEN")
        token_total += len(tokens)
        previous_max = high
        next_page += 1
    if count is None or next_page != count + 1:
        raise ValueError("INCOMPLETE_PAGE_COVERAGE")
    return {"pages": count, "canonical_tokens": token_total,
            "unique_tokens": token_total,
            "page_coverage": "COMPLETE",
            "page_order": "MONOTONIC", "unicode_ambiguity": "NONE_DETECTED",
            "extraction_completeness": "UNATTESTED",
            "period_and_tier_publication_provenance": "UNATTESTED",
            "global_not_win_authority": "HOLD",
            "production_integration": "HOLD", "owner_device": "HOLD"}


def _unique_keys(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("DUPLICATE_PAGE_EVIDENCE_FIELD")
        result[key] = value
    return result


def _require_flat_json_object(text, *, error_code):
    """Reject nesting before JSON decoding; quoted text may contain brackets."""
    if not text.lstrip().startswith("{"):
        raise ValueError(error_code)
    depth = 0
    in_string = False
    escaped = False
    for char in text:
        if in_string:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False
        elif char == '"':
            in_string = True
        elif char == "{":
            if depth:
                raise ValueError(error_code)
            depth += 1
        elif char == "}":
            depth -= 1
        elif char in "[]":
            raise ValueError(error_code)


MAX_FULL_JSONL_LINE_BYTES = 2_100_000


def read_jsonl(path):
    # Bound encoded bytes before UTF-8 decoding, not decoded character count.
    # Keep the full-file limit separate from the stricter native batch limit.
    with Path(path).open("rb") as source:
        while True:
            raw = source.readline(MAX_FULL_JSONL_LINE_BYTES + 1)
            if not raw:
                break
            if len(raw) > MAX_FULL_JSONL_LINE_BYTES:
                raise ValueError("PAGE_EVIDENCE_LINE_UNBOUNDED")
            try:
                line = raw.decode("utf-8")
                _require_flat_json_object(line, error_code="PAGE_EVIDENCE_JSONL_INVALID")
                yield json.loads(line, object_pairs_hook=_unique_keys)
            except (UnicodeDecodeError, json.JSONDecodeError, RecursionError) as exc:
                raise ValueError("PAGE_EVIDENCE_JSONL_INVALID") from exc


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--official-pdf", required=True)
    parser.add_argument("--pages-jsonl", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--owner-may-june-sorted", action="store_true",
                        help="Use only the #49 Owner-attested 115-05-06 sorted role")
    args = parser.parse_args(argv)
    output = Path(args.output)
    # Never truncate retained source/evidence, including a symlink or hardlink.
    # Check before the expensive scan; exclusive creation also closes the race.
    if output.exists() or output.is_symlink():
        print("LAB_L1_OUTPUT=HOLD_ALREADY_EXISTS")
        return 49
    report = {"gate": "L1_OFFICIAL_PDF_EVIDENCE_HOLD", "official_pdf": "HOLD",
              "page_evidence": "HOLD", "global_not_win_authority": "HOLD",
              "production_integration": "HOLD", "owner_device": "HOLD"}
    try:
        if args.owner_may_june_sorted:
            report["source_provenance"] = "OWNER_ATTESTED_SOURCE_ONLY"
            report["independent_official_https_byte_parity"] = "NOT_VERIFIED"
            report["source_period"] = MAY_JUNE_PERIOD
            report["source_role"] = "SORTED"
            report["source"] = pdf_identity(
                args.official_pdf, expected_bytes=MAY_JUNE_SORTED_BYTES,
                expected_sha256=MAY_JUNE_SORTED_SHA256)
        else:
            report["source"] = pdf_identity(args.official_pdf)
        report["official_pdf"] = "SOURCE_BYTES_PASS"
        report["pages"] = audit_pages(
            read_jsonl(args.pages_jsonl), pdf_sha256=report["source"]["sha256"],
            owner_may_june_sorted=args.owner_may_june_sorted)
        report["page_evidence"] = "STRUCTURAL_AUDIT_PASS_UNATTESTED_EXTRACTION"
    except (ValueError, OSError, UnicodeError, json.JSONDecodeError) as exc:
        report["hold_reason"] = str(exc)
    try:
        with output.open("x", encoding="utf-8") as target:
            target.write(json.dumps(report, indent=2, sort_keys=True) + "\n")
    except OSError:
        print("LAB_L1_OUTPUT=HOLD_CREATE_FAILED")
        return 49
    print("LAB_L1_SOURCE=" + report["official_pdf"])
    print("LAB_L1_PAGE_EVIDENCE=" + report["page_evidence"])
    print("LAB_L1_GLOBAL_NOT_WIN=HOLD")
    return 0 if report["page_evidence"].startswith("STRUCTURAL_AUDIT_PASS") else 49


if __name__ == "__main__":
    sys.exit(main())
