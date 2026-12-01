"""Synthetic archive-validator tests; these do not build or sign an Apple app."""
import contextlib
import io
import json
from pathlib import Path
import plistlib
import runpy
import shutil
import sys
import tempfile
import unittest
from unittest.mock import patch


class ArchiveValidatorTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(__file__).resolve().parents[1]
        self.archive = Path(self.temp.name) / "fixture.xcarchive"
        self.app = self.archive / "Products/Applications/dWalkScan.app"
        self.app.mkdir(parents=True)
        submission = json.loads((self.root / "release/app-store/submission.json").read_text(encoding="utf-8"))
        self.info = {
            "CFBundleIdentifier": "io.github.itsmebablu.dwalkscan", "UIDeviceFamily": [1, 2],
            "MinimumOSVersion": "18.0", "CFBundleDisplayName": "dWalkScan",
            "CFBundleShortVersionString": submission["version"], "CFBundleVersion": submission["build"],
            "NSCameraUsageDescription": "Camera purpose", "NSMicrophoneUsageDescription": "Microphone purpose",
            "ITSAppUsesNonExemptEncryption": False, "UISupportedInterfaceOrientations~ipad": [1, 2, 3, 4],
            "DTXcode": "2700", "DTSDKName": "iphoneos27.0",
            "CFBundleDocumentTypes": [{"LSItemContentTypes": ["io.github.itsmebablu.dwalkscan.project"]}],
        }
        for language in ("en", "de"):
            folder = self.app / (language + ".lproj")
            folder.mkdir(); (folder / "InfoPlist.strings").write_text("fixture", encoding="utf-8")
        for name in ("ThirdPartyNotices.txt", "Assets.car"):
            (self.app / name).write_bytes(b"fixture")
        shutil.copyfile(self.root / "RoomScanner/Resources/PrivacyInfo.xcprivacy", self.app / "PrivacyInfo.xcprivacy")
        sdk = self.app / "GoogleSignIn_resources.bundle"
        sdk.mkdir(); (sdk / "PrivacyInfo.xcprivacy").write_bytes(b"fixture")
        (self.archive / "dSYMs/dWalkScan.app.dSYM").mkdir(parents=True)

    def run_check(self):
        with (self.app / "Info.plist").open("wb") as stream:
            plistlib.dump(self.info, stream)
        output = io.StringIO()
        with patch.object(sys, "argv", ["check_app_store_archive.py", str(self.archive)]), \
             patch("subprocess.check_output", return_value="arm64\n"), \
             contextlib.redirect_stdout(output):
            runpy.run_path(str(self.root / "Scripts/check_app_store_archive.py"), run_name="__main__")
        return json.loads(output.getvalue())

    def test_synthetic_archive_only_claims_offline_preflight(self):
        result = self.run_check()
        self.assertEqual(result["status"], "passed-offline-preflight")
        self.assertIn("Not performed", result["distributionValidation"])

    def test_old_xcode_or_sdk_is_rejected(self):
        for field, value in (("DTXcode", "1640"), ("DTSDKName", "iphoneos18.5")):
            original = self.info[field]
            self.info[field] = value
            with self.assertRaises(ValueError):
                self.run_check()
            self.info[field] = original

    def test_online_configuration_and_missing_project_type_are_rejected(self):
        self.info["GIDServerClientID"] = "unexpected-online-configuration"
        with self.assertRaisesRegex(ValueError, "online configuration"):
            self.run_check()
        self.info.pop("GIDServerClientID")
        self.info["CFBundleDocumentTypes"] = []
        with self.assertRaisesRegex(ValueError, "document registration"):
            self.run_check()

    def test_version_mismatch_and_missing_symbols_are_rejected(self):
        version = self.info["CFBundleShortVersionString"]
        self.info["CFBundleShortVersionString"] = "999.0.0"
        with self.assertRaisesRegex(ValueError, "version/build"):
            self.run_check()
        self.info["CFBundleShortVersionString"] = version
        (self.archive / "dSYMs/dWalkScan.app.dSYM").rmdir()
        with self.assertRaisesRegex(ValueError, "symbols missing"):
            self.run_check()


if __name__ == "__main__":
    unittest.main()
