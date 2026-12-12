"""Positive and negative contract tests for the merged Lab APK permission gate."""

import tempfile
import unittest
import warnings
import zipfile
from pathlib import Path

from tool.issue13_lab_permission_gate import (
    FORBIDDEN, REQUIRED, main, validate_apk_identity, validate_apk_zip,
    validate_permissions,
)


def dump(*names: str) -> str:
    return "package: com.easonliu.cloud500diag\n" + "".join(
        f"uses-permission: name='{name}'\n" for name in names
    )


class LabPermissionGateTest(unittest.TestCase):
    def test_minimal_lab_permissions_pass(self):
        self.assertEqual(validate_permissions(dump(*sorted(REQUIRED))), REQUIRED)

    def test_each_inherited_sensitive_permission_fails(self):
        for name in sorted(FORBIDDEN):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "FORBIDDEN"):
                validate_permissions(dump(*sorted(REQUIRED), name))

    def test_required_permissions_cannot_be_dropped(self):
        for name in sorted(REQUIRED):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "REQUIRED_MISSING"):
                validate_permissions(dump(*(REQUIRED - {name})))

    def test_sdk23_variant_is_checked(self):
        text = dump(*sorted(REQUIRED)) + (
            "uses-permission-sdk-23: name='android.permission.CAMERA'\n"
        )
        with self.assertRaisesRegex(ValueError, "FORBIDDEN"):
            validate_permissions(text)

    def test_required_camera_or_microphone_feature_fails(self):
        for feature in ("android.hardware.camera.any", "android.hardware.camera", "android.hardware.microphone"):
            with self.subTest(feature=feature), self.assertRaisesRegex(ValueError, "REQUIRED_HARDWARE"):
                validate_permissions(dump(*sorted(REQUIRED)), f"uses-feature: name='{feature}'\n")
        self.assertEqual(
            validate_permissions(dump(*sorted(REQUIRED)), "uses-feature-not-required: name='android.hardware.camera.any'\n"),
            REQUIRED,
        )

    def test_empty_or_non_permission_lines_fail_closed(self):
        with self.assertRaisesRegex(ValueError, "REQUIRED_MISSING"):
            validate_permissions("uses-feature: name='android.hardware.camera'\n")


class LabApkIdentityGateTest(unittest.TestCase):
    def setUp(self):
        self.permissions = dump(*sorted(REQUIRED))
        self.badging = "package: name='com.easonliu.cloud500diag' versionCode='900148' versionName='0.4.148'\n"

    def test_actual_package_and_versions(self):
        validate_apk_identity(self.permissions, self.badging, "900148", "0.4.148")
        for wrong in (
            self.badging.replace("com.easonliu.cloud500diag", "com.example.my_finance_app"),
            self.badging.replace("900148", "900147"),
            self.badging.replace("0.4.148", "0.4.147"),
            self.badging + self.badging,
            self.badging.replace("versionCode='900148'", ""),
            self.badging.replace("versionCode='900148'", "versionCode='900148' versionCode='900149'"),
            "",
        ):
            with self.subTest(wrong=wrong), self.assertRaisesRegex(ValueError, "LAB_APK_"):
                validate_apk_identity(self.permissions, wrong, "900148", "0.4.148")

    def test_permission_package_cannot_disagree(self):
        with self.assertRaisesRegex(ValueError, "PACKAGE_IDENTITY_MISMATCH"):
            validate_apk_identity(self.permissions.replace("com.easonliu.cloud500diag", "wrong"),
                                  self.badging, "900148", "0.4.148")

    def test_zip_crc_missing_and_duplicate_members(self):
        with tempfile.TemporaryDirectory() as directory:
            apk = Path(directory) / "lab.apk"
            with zipfile.ZipFile(apk, "w") as archive:
                archive.writestr("AndroidManifest.xml", b"manifest-fixture")
                archive.writestr("classes.dex", b"payload-fixture")
            validate_apk_zip(apk)
            apk.write_bytes(apk.read_bytes().replace(b"payload-fixture", b"corrupt-fixture"))
            with self.assertRaisesRegex(ValueError, "CRC_MISMATCH"):
                validate_apk_zip(apk)
            with zipfile.ZipFile(apk, "w") as archive:
                archive.writestr("classes.dex", b"payload")
            with self.assertRaisesRegex(ValueError, "REQUIRED_ZIP_MEMBER"):
                validate_apk_zip(apk)
            with warnings.catch_warnings():
                warnings.simplefilter("ignore", UserWarning)
                with zipfile.ZipFile(apk, "w") as archive:
                    archive.writestr("AndroidManifest.xml", b"manifest")
                    archive.writestr("classes.dex", b"one")
                    archive.writestr("classes.dex", b"two")
            with self.assertRaisesRegex(ValueError, "DUPLICATE_ZIP_MEMBER"):
                validate_apk_zip(apk)

    def test_cli_fail_closed_and_success(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            permissions, badging, apk = root / "permissions", root / "badging", root / "lab.apk"
            permissions.write_text(self.permissions)
            badging.write_text(self.badging)
            with zipfile.ZipFile(apk, "w") as archive:
                archive.writestr("AndroidManifest.xml", b"manifest")
                archive.writestr("classes.dex", b"payload")
            args = ["gate", str(permissions), str(badging), str(apk), "900148", "0.4.148"]
            self.assertEqual(main(args), 0)
            self.assertEqual(main(args[:-1] + ["wrong"]), 1)
            self.assertEqual(main(args[:-1]), 2)


if __name__ == "__main__":
    unittest.main()
