"""Fail-closed merged APK permission check for the isolated Cloud500 PDF Lab.

Reads actual APK badging/permission dumps and checks ZIP integrity. No Owner files or credentials.
"""

from __future__ import annotations

import re
import sys
import zipfile
from pathlib import Path

REQUIRED = frozenset({
    "android.permission.INTERNET",
    "android.permission.FOREGROUND_SERVICE",
    "android.permission.FOREGROUND_SERVICE_DATA_SYNC",
})
FORBIDDEN = frozenset({
    "android.permission.CAMERA",
    "android.permission.RECORD_AUDIO",
    "android.permission.READ_EXTERNAL_STORAGE",
    "android.permission.WRITE_EXTERNAL_STORAGE",
})
_PERMISSION_LINE = re.compile(
    r"^\s*uses-permission(?:-sdk-23)?:\s+name='([^']+)'", re.MULTILINE
)
_REQUIRED_HARDWARE = re.compile(
    r"^\s*uses-feature:\s+name='android\.hardware\.(?:camera(?:\.[^']*)?|microphone)'",
    re.MULTILINE,
)


def validate_permissions(aapt_output: str, aapt_badging: str = "") -> frozenset[str]:
    """Reject missing functional permissions and inherited sensitive permissions."""
    declared = frozenset(_PERMISSION_LINE.findall(aapt_output))
    missing = sorted(REQUIRED - declared)
    forbidden = sorted(FORBIDDEN & declared)
    if missing:
        raise ValueError("LAB_MERGED_PERMISSION_REQUIRED_MISSING=" + ",".join(missing))
    if forbidden:
        raise ValueError("LAB_MERGED_PERMISSION_FORBIDDEN=" + ",".join(forbidden))
    if _REQUIRED_HARDWARE.search(aapt_badging):
        raise ValueError("LAB_UNNEEDED_REQUIRED_HARDWARE_FEATURE")
    return declared


def validate_apk_identity(
    aapt_permissions: str, aapt_badging: str, expected_code: str, expected_name: str
) -> None:
    """Verify the actual compiled package and version, not just build inputs."""
    package = "com.easonliu.cloud500diag"
    permission_packages = re.findall(r"^package:\s+(\S+)\s*$", aapt_permissions, re.MULTILINE)
    badging_packages = re.findall(r"^package:\s+(.+)$", aapt_badging, re.MULTILINE)
    if permission_packages != [package] or len(badging_packages) != 1:
        raise ValueError("LAB_APK_PACKAGE_IDENTITY_MISMATCH")
    line = badging_packages[0]
    for key, expected in (
        ("name", package), ("versionCode", expected_code), ("versionName", expected_name)
    ):
        values = re.findall(r"(?:^|\s)" + key + r"='([^']*)'", line)
        if values != [expected]:
            raise ValueError("LAB_APK_IDENTITY_MISMATCH=" + key)


def validate_apk_zip(apk: Path) -> None:
    """Fail closed on duplicate members, missing Android payload or CRC errors."""
    with zipfile.ZipFile(apk) as archive:
        names = archive.namelist()
        if len(names) != len(set(names)):
            raise ValueError("LAB_APK_DUPLICATE_ZIP_MEMBER")
        if not {"AndroidManifest.xml", "classes.dex"}.issubset(names):
            raise ValueError("LAB_APK_REQUIRED_ZIP_MEMBER_MISSING")
        if archive.testzip() is not None:
            raise ValueError("LAB_APK_ZIP_CRC_MISMATCH")


def dual_source_scope(dispatch_source: str) -> str:
    """Build-time source pin parity only; never assert actual PDF verification."""
    expected = {
        "mayJuneSortedSha256": "1efe4dcc5af410c9b5cfaf3ca605c2b8aea1e9259a4f16ebd8f8b9ea7110d0fe",
        "mayJuneDrawSha256": "bd80ee884233f7f38ad9004622d2bb004204f2dca50de373788e022c7018dba6",
    }
    for name, sha in expected.items():
        matches = re.findall(r"static const\s+" + name + r"\s*=\s*'([^']+)'\s*;", dispatch_source)
        if matches != [sha]:
            raise ValueError("LAB_MAY_JUNE_SOURCE_PIN_MISMATCH=" + name)
    return "\n".join((
        "OWNER_ATTESTED_DUAL_PERIOD=115-05-06",
        "OWNER_ATTESTED_SORTED_SHA256=" + expected["mayJuneSortedSha256"],
        "OWNER_ATTESTED_DRAW_SHA256=" + expected["mayJuneDrawSha256"],
        "OWNER_ATTESTED_SOURCE_PIN_PARITY=PASS_STATIC_ONLY",
        "OWNER_ATTESTED_PDF_RUNTIME=HOLD_DEVICE_REQUIRED",
        "OWNER_ATTESTED_GLOBAL_NEGATIVE=HOLD",
    ))


def main(argv: list[str]) -> int:
    if len(argv) != 6:
        print("usage: issue13_lab_permission_gate.py AAPT_PERMISSION_DUMP AAPT_BADGING_DUMP APK VERSION_CODE VERSION_NAME", file=sys.stderr)
        return 2
    try:
        permission_dump = Path(argv[1]).read_text(encoding="utf-8")
        badging_dump = Path(argv[2]).read_text(encoding="utf-8")
        permissions = validate_permissions(permission_dump, badging_dump)
        validate_apk_identity(permission_dump, badging_dump, argv[4], argv[5])
        validate_apk_zip(Path(argv[3]))
    except (OSError, ValueError, zipfile.BadZipFile, RuntimeError, NotImplementedError) as exc:
        print(f"LAB_MERGED_PERMISSION_MINIMUM_GATE=FAIL {exc}", file=sys.stderr)
        return 1
    print("LAB_MERGED_PERMISSION_MINIMUM_GATE=PASS")
    print("LAB_ACTUAL_APK_PACKAGE_VERSION_GATE=PASS")
    print("LAB_APK_ZIP_CRC_GATE=PASS")
    print("LAB_DECLARED_PERMISSIONS=" + ",".join(sorted(permissions)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
