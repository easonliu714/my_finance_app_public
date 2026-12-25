"""Read-only B Lab new-period source custody. Not renderer or prize authority.

Legacy July-August and Owner-attested May-June remain in the existing
official PDF auditor, whose source and tests are unchanged.
"""
from dataclasses import asdict, dataclass
from pathlib import Path
from types import MappingProxyType
import argparse
import json

from issue13_lab_l1_official_pdf_audit import pdf_identity


@dataclass(frozen=True)
class PeriodSource:
    period: str
    tier: str
    role: str
    publication_date: str
    url: str
    bytes: int
    sha256: str
    page_count: int
    official_group_count: int
    descriptor_version: str = "cloud500-source-v1"

    def storage_namespace(self):
        return "_".join((self.period, self.tier, self.role, self.sha256,
                         self.descriptor_version))


_PERIOD = "115-09-10"
_TIER = "cloud-500"
_REGISTRY = MappingProxyType({
    (_PERIOD, _TIER, "SORTED"): PeriodSource(
        _PERIOD, _TIER, "SORTED", "2026-11-25",
        "https://invoice.etax.nat.gov.tw/pdf/20260910_20261125134647_sorted_AI_D.pdf",
        135200171, "bd589630a028fd2f988e1511b2dc89c4abe1baa33c4a92035a9b2b819d4b4005",
        87000, 4350000),
    (_PERIOD, _TIER, "DRAW_ORDER"): PeriodSource(
        _PERIOD, _TIER, "DRAW_ORDER", "2026-11-25",
        "https://invoice.etax.nat.gov.tw/pdf/20260910_20261125134647_AI_D.pdf",
        165808376, "fbc8370ca0fad3341680a1f567c11d6cbf174d8e338c6bcb6205b56aa1ce24e1",
        87000, 4350000),
})


def require_source(period, tier, role):
    if any(type(value) is not str for value in (period, tier, role)):
        raise ValueError("LAB_PERIOD_SOURCE_UNSUPPORTED")
    try:
        return _REGISTRY[(period, tier, role)]
    except KeyError:
        raise ValueError("LAB_PERIOD_SOURCE_UNSUPPORTED") from None


def verify_source(path, *, period, tier, role):
    """Verify bytes against a fixed registry; no caller-supplied hash authority."""
    source = require_source(period, tier, role)
    path = Path(path)
    if path.is_symlink() or not path.is_file():
        raise ValueError("LAB_SOURCE_NOT_REGULAR_FILE")
    observed = pdf_identity(path, expected_bytes=source.bytes,
                            expected_sha256=source.sha256)
    return {"descriptor": asdict(source), "observed": observed,
            "storage_namespace": source.storage_namespace(),
            "page_count_basis": "HOST_PDFINFO_VERIFIED_REFERENCE_NOT_RUNTIME",
            "group_count_basis": "OFFICIAL_PUBLICATION_COUNT",
            "source_bytes": "PASS", "renderer_evidence": "NOT_RUN"}


def verify_pair(sorted_pdf, draw_pdf, *, period, tier):
    require_source(period, tier, "SORTED")
    require_source(period, tier, "DRAW_ORDER")
    sorted_pdf, draw_pdf = Path(sorted_pdf), Path(draw_pdf)
    if sorted_pdf.is_symlink() or draw_pdf.is_symlink():
        raise ValueError("LAB_SOURCE_NOT_REGULAR_FILE")
    if not sorted_pdf.is_file() or not draw_pdf.is_file():
        raise ValueError("LAB_SOURCE_NOT_REGULAR_FILE")
    if sorted_pdf.samefile(draw_pdf):
        raise ValueError("LAB_SOURCE_ROLE_ALIAS")
    sorted_source = verify_source(sorted_pdf, period=period, tier=tier,
                                  role="SORTED")
    draw_source = verify_source(draw_pdf, period=period, tier=tier,
                                role="DRAW_ORDER")
    if sorted_source["observed"]["sha256"] == draw_source["observed"]["sha256"]:
        raise ValueError("LAB_SOURCE_ROLE_ALIAS")
    return {"scope": "B_LAB_SOURCE_CUSTODY_ONLY", "period": period,
            "tier": tier, "sources": [sorted_source, draw_source],
            "pair_source_bytes": "PASS", "global_not_win_authority": "HOLD",
            "production_integration": "HOLD", "owner_device": "HOLD"}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--period", required=True)
    parser.add_argument("--tier", required=True)
    parser.add_argument("--sorted-pdf", required=True)
    parser.add_argument("--draw-pdf", required=True)
    args = parser.parse_args(argv)
    try:
        result = verify_pair(args.sorted_pdf, args.draw_pdf,
                             period=args.period, tier=args.tier)
    except (ValueError, OSError) as exc:
        print(json.dumps({"pair_source_bytes": "HOLD", "hold_reason": str(exc),
                          "global_not_win_authority": "HOLD",
                          "production_integration": "HOLD", "owner_device": "HOLD"}))
        return 49
    print(json.dumps(result, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
