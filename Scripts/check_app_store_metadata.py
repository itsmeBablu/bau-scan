"""Dependency-free local listing checks. Never uploads or certifies a release."""
import argparse
import json
from pathlib import Path
import re
from urllib.parse import urlsplit

REQUIRED_GATES = (
    "developerMembership", "productionSigning", "iosTests", "macTests",
    "productionArchive", "physicalIPhoneAndIPad", "airDropAndRecovery",
    "screenshots", "publicPolicyAndSupport", "privacyAndQuestionnaires",
    "ownerReleaseReview",
)


def inspect(root):
    base = Path(root) / "release/app-store"
    errors, pending, locales = [], [], {}
    try:
        submission = json.loads((base / "submission.json").read_text(encoding="utf-8"))
        gates = json.loads((base / "release-gates.json").read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        return {"status": "invalid-local-metadata", "errors": [str(error)],
                "pending": [], "locales": {}, "releaseChecklistComplete": False}
    if submission.get("name") != "dWalkScan":
        errors.append("Submission name must remain dWalkScan")
    if submission.get("bundleID") != "io.github.itsmebablu.dwalkscan":
        errors.append("Unexpected production bundle ID")
    if not re.fullmatch(r"\d+\.\d+\.\d+", submission.get("version", "")):
        errors.append("Expected a numeric three-component marketing version")
    if not re.fullmatch(r"[1-9]\d*(?:\.\d+){0,2}", submission.get("build", "")):
        errors.append("Invalid build number")
    for locale in ("en-US", "de-DE"):
        counts = {}
        for field, maximum in (("name", 30), ("subtitle", 30), ("keywords", 100),
                               ("promotional_text", 170), ("description", 4000),
                               ("release_notes", 4000)):
            try:
                value = (base / locale / (field + ".txt")).read_text(encoding="utf-8").strip()
            except OSError as error:
                errors.append(str(error))
                continue
            size = len(value.encode("utf-8")) if field == "keywords" else len(value)
            counts[field] = size
            if not value or size > maximum:
                errors.append(f"{locale}/{field}: {size}, expected 1–{maximum}")
            if field == "name" and value != "dWalkScan":
                errors.append(f"{locale}: name must remain dWalkScan")
            if field in ("name", "subtitle", "keywords") and any(c in value for c in "\r\n\t"):
                errors.append(f"{locale}/{field}: must be one line")
            if field == "keywords":
                terms = value.casefold().split(",")
                if any(not x or x != x.strip() for x in terms) or len(terms) != len(set(terms)):
                    errors.append(f"{locale}: empty, padded or repeated keyword")
        locales[locale] = counts
    for field in ("supportURL", "privacyPolicyURL"):
        url = submission.get(field)
        if not url:
            pending.append(f"{field}: publish and verify a public HTTPS page")
        elif not isinstance(url, str):
            errors.append(f"{field}: expected an HTTPS URL string")
        else:
            try:
                parts = urlsplit(url)
                valid = (parts.scheme == "https" and parts.hostname and not parts.username
                         and not parts.password and not parts.fragment and parts.port in (None, 443)
                         and not any(c.isspace() for c in url))
            except ValueError:
                valid = False
            if not valid:
                errors.append(f"{field}: expected a public HTTPS URL without credentials")
    if gates.get("schemaVersion") != 1:
        errors.append("Unsupported release-gates version")
    checks = gates.get("checks", {})
    for key in REQUIRED_GATES:
        gate = checks.get(key, {})
        if gate.get("status") not in ("pending", "blocked", "verified"):
            errors.append(f"{key}: missing/invalid gate status")
        elif gate["status"] != "verified":
            pending.append(f"{key}: {gate.get('detail', gate['status'])}")
        elif not isinstance(gate.get("evidence"), str) or not gate["evidence"].strip():
            errors.append(f"{key}: verified requires an evidence reference")
    return {"status": "invalid-local-metadata" if errors else "passed-local-metadata",
            "errors": errors, "pending": pending, "locales": locales,
            "releaseChecklistComplete": not errors and not pending,
            "scope": "Offline metadata only; no Apple build, signing, URL reachability or device verification"}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--require-ready", action="store_true", help="Also fail on unresolved release gates")
    args = parser.parse_args(argv)
    report = inspect(args.root)
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return int(bool(report["errors"]) or (args.require_ready and not report["releaseChecklistComplete"]))


if __name__ == "__main__":
    raise SystemExit(main())
