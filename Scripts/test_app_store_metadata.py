"""Run with python3 Scripts/test_app_store_metadata.py; no Apple tools required."""
import contextlib
import io
import json
from pathlib import Path
import shutil
import tempfile
import unittest

from check_app_store_metadata import inspect, main, REQUIRED_GATES


class MetadataTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.base = self.root / "release/app-store"
        source = Path(__file__).resolve().parents[1] / "release/app-store"
        for locale in ("en-US", "de-DE"):
            shutil.copytree(source / locale, self.base / locale)
        for name in ("submission.json", "release-gates.json"):
            shutil.copyfile(source / name, self.base / name)

    def update_json(self, name, edit):
        path = self.base / name
        data = json.loads(path.read_text(encoding="utf-8"))
        edit(data)
        path.write_text(json.dumps(data), encoding="utf-8")

    def test_valid_local_metadata_does_not_claim_submission_ready(self):
        self.update_json("submission.json", lambda x: x.update(supportURL=None))
        report = inspect(self.root)
        self.assertEqual(report["errors"], [])
        self.assertFalse(report["releaseChecklistComplete"])
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(main(["--root", str(self.root)]), 0)
            self.assertEqual(main(["--root", str(self.root), "--require-ready"]), 1)

    def test_unicode_keywords_use_byte_limit_and_duplicates_fail(self):
        path = self.base / "de-DE/keywords.txt"
        path.write_text("ä" * 51, encoding="utf-8")
        self.assertTrue(any("102" in x for x in inspect(self.root)["errors"]))
        path.write_text("haus,Haus", encoding="utf-8")
        self.assertTrue(any("repeated" in x for x in inspect(self.root)["errors"]))

    def test_name_and_public_url_are_checked(self):
        (self.base / "en-US/name.txt").write_text("Other app", encoding="utf-8")
        self.update_json("submission.json", lambda x: x.update(supportURL="mailto:someone@example.com"))
        report = inspect(self.root)
        self.assertTrue(any("name must remain" in x for x in report["errors"]))
        self.assertTrue(any("HTTPS" in x for x in report["errors"]))

    def test_claimed_gate_requires_evidence_and_does_not_verify_apple(self):
        self.update_json("release-gates.json", lambda x: x["checks"].update({
            key: {"status": "verified"} for key in REQUIRED_GATES}))
        report = inspect(self.root)
        self.assertTrue(any("evidence" in x for x in report["errors"]))
        self.assertFalse(report["releaseChecklistComplete"])


if __name__ == "__main__":
    unittest.main()
