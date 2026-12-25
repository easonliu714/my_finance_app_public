"""B Lab static SepOct cross-language fixed descriptor parity, no PDF I/O."""
import re
from pathlib import Path

from issue13_lab_l1_period_source import require_source


def _one(pattern, text, label):
    matches = re.findall(pattern, text, flags=re.MULTILINE)
    if len(matches) != 1:
        raise ValueError("LAB_SEP_OCT_SOURCE_PIN_MISMATCH=" + label)
    return matches[0]


def _same(actual, expected, label):
    if actual != expected:
        raise ValueError("LAB_SEP_OCT_SOURCE_PIN_MISMATCH=" + label)


def source_scope(dart_source, kotlin_source):
    period, tier = "115-09-10", "cloud-500"
    sorted_pin = require_source(period, tier, "SORTED")
    draw_pin = require_source(period, tier, "DRAW_ORDER")
    meta = [
        ("period", period), ("tier", tier),
        ("pages", str(sorted_pin.page_count)),
        ("officialGroups", str(sorted_pin.official_group_count)),
        ("descriptorVersion", sorted_pin.descriptor_version),
    ]
    for name, expected in meta:
        pattern = rf"\bstatic const {name}\s*=\s*['\"]?([^;'\"]+)['\"]?;"
        _same(_one(pattern, dart_source, "dart_" + name), expected,
              "dart_" + name)
    for name, expected in [
        ("sepOctPeriod", period), ("cloud500Tier", tier),
        ("sepOctDescriptorVersion", sorted_pin.descriptor_version),
    ]:
        pattern = rf'\bconst val {name}\s*=\s*"([^"]+)"'
        _same(_one(pattern, kotlin_source, "kotlin_" + name), expected,
              "kotlin_" + name)
    kotlin_meta = _one(
        r'return SepOctPinned\s*\(\s*sepOctPeriod,\s*cloud500Tier,\s*role,\s*"([^"]+)",\s*url,\s*bytes,\s*sha,\s*(\d+),\s*(\d+),\s*sepOctDescriptorVersion\s*\)',
        kotlin_source, "kotlin_descriptor_meta")
    _same(kotlin_meta, (sorted_pin.publication_date,
          str(sorted_pin.page_count), str(sorted_pin.official_group_count)),
          "kotlin_descriptor_meta")
    for dart_name, dart_role, pin in [
        ("sorted", "sorted", sorted_pin), ("draw", "drawOrder", draw_pin),
    ]:
        dart_pattern = rf"\bstatic const {dart_name}\s*=\s*LabSepOctSource\._\(\s*LabSepOctRole\.{dart_role},\s*'([^']+)',\s*(\d+),\s*'([0-9a-f]{{64}})',\s*\);"
        kotlin_pattern = rf'SepOctRole\.{pin.role}\s*->\s*Triple\(\s*"([^"]+)",\s*(\d+)L,\s*"([0-9a-f]{{64}})"\s*\)'
        expected = (pin.url, str(pin.bytes), pin.sha256)
        _same(_one(dart_pattern, dart_source, "dart_" + pin.role),
              expected, "dart_" + pin.role)
        _same(_one(kotlin_pattern, kotlin_source, "kotlin_" + pin.role),
              expected, "kotlin_" + pin.role)
    lines = [
        "SEP_OCT_PERIOD=115-09-10",
        "SEP_OCT_TIER=cloud-500",
        "SEP_OCT_PUBLICATION_DATE=" + sorted_pin.publication_date,
        "SEP_OCT_DESCRIPTOR_VERSION=" + sorted_pin.descriptor_version,
        "SEP_OCT_SCOPE=ISOLATED_DUAL_PDF_POSITIVE_DIAGNOSTIC",
        "SEP_OCT_EXPECTED_PAGE_COUNT=" + str(sorted_pin.page_count),
        "SEP_OCT_OFFICIAL_GROUP_COUNT=" + str(sorted_pin.official_group_count),
        "SEP_OCT_DESCRIPTOR_PARITY=PASS_STATIC_SOURCE_PINS_ONLY",
        "SEP_OCT_OFFICIAL_PDF_IO=NOT_RUN_IN_CI",
        "SEP_OCT_ANDROID_RENDERER_OWNER_DEVICE=HOLD",
        "SEP_OCT_GLOBAL_NOT_WIN=HOLD",
    ]
    for pin in (sorted_pin, draw_pin):
        prefix = "SEP_OCT_" + pin.role
        lines.extend([prefix + "_URL=" + pin.url,
                      prefix + "_BYTES=" + str(pin.bytes),
                      prefix + "_SHA256=" + pin.sha256])
    return "\n".join(lines)


def main():
    root = Path(__file__).resolve().parents[1]
    dart = (root / "lib/issue13_lab_sep_oct_descriptor.dart").read_text(
        encoding="utf-8")
    kotlin = (root / "packages/flutter_pdf_text/android/src/main/kotlin/"
              "me/movenext/flutter_pdf_text/LabL1PeriodSourceIdentity.kt").read_text(
                  encoding="utf-8")
    print(source_scope(dart, kotlin))


if __name__ == "__main__":
    main()
