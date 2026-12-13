#!/usr/bin/env python3
"""Independent OpenUSD schema/material gate; never repairs the delivered file.

Run with an existing OpenUSD Python environment. Geometry, element identities,
world bounds and analytic areas are checked separately by inspect_project_usd.py.
This gate validates the composed stage with its currently selected variants.
"""
import argparse
import json
import math
from pathlib import Path
import sys


def inspect(path, strict_warnings=False):
    from pxr import Usd, UsdGeom, UsdValidation

    stage = Usd.Stage.Open(str(path))
    if stage is None:
        raise ValueError("OpenUSD could not open the delivered file")
    registry = UsdValidation.ValidationRegistry()
    validators = registry.GetOrLoadAllValidators()
    required = {"usdShadeValidators:MaterialBindingApiAppliedValidator",
                "usdShadeValidators:ShaderSdrCompliance",
                "usdGeomValidators:StageMetadataChecker"}
    available = {str(validator.GetMetadata().name) for validator in validators}
    missing = required-available
    if missing:
        raise RuntimeError("Required OpenUSD validators are unavailable: "+", ".join(sorted(missing)))
    diagnostics = []
    counts = {"error": 0, "warning": 0, "info": 0}
    for error in UsdValidation.ValidationContext(validators).Validate(stage):
        kind = error.GetType()
        if kind == UsdValidation.ValidationErrorType.None_:
            continue
        if kind == UsdValidation.ValidationErrorType.Error:
            severity = "error"
        elif kind == UsdValidation.ValidationErrorType.Warn:
            severity = "warning"
        elif kind == UsdValidation.ValidationErrorType.Info:
            severity = "info"
        else:
            raise RuntimeError("Unsupported OpenUSD diagnostic severity: "+str(kind))
        counts[severity] += 1
        diagnostics.append({"severity": severity,
                            "identifier": str(error.GetIdentifier()),
                            "message": error.GetMessage()})
    diagnostics.sort(key=lambda item: (item["severity"], item["identifier"], item["message"]))
    requirements = []
    metres = UsdGeom.GetStageMetersPerUnit(stage)
    if not stage.HasAuthoredMetadata("metersPerUnit") or not math.isfinite(metres) or abs(metres-1) > 1e-10:
        requirements.append("The project scene must explicitly author metres (metersPerUnit = 1).")
    if not stage.HasAuthoredMetadata("upAxis") or UsdGeom.GetStageUpAxis(stage) != "Y":
        requirements.append("The project scene must explicitly author Y-up coordinates.")
    failed = bool(requirements or counts["error"] or (strict_warnings and counts["warning"]))
    return {"status": "failed" if failed else "passed", "source": str(path),
            "openusdVersion": list(Usd.GetVersion()), "validatorCount": len(validators),
            "requiredValidators": sorted(required),
            "scope": "Composed stage with currently selected variants; no automatic repairs.",
            "strictWarnings": strict_warnings, "counts": counts,
            "projectRequirementErrors": requirements, "diagnostics": diagnostics,
            "separateGates": ["Geometry, topology, element IDs, world bounds and analytic areas",
                              "Physical-device and field-measurement acceptance"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("scene", type=Path)
    parser.add_argument("--strict-warnings", action="store_true", help="Also fail on validator warnings")
    parser.add_argument("--output", type=Path, help="Write the same JSON report to this file")
    args = parser.parse_args()
    path = args.scene.resolve()
    if args.output and (args.output.resolve() == path or
                        (args.output.exists() and path.exists() and args.output.samefile(path))):
        parser.error("The report must not overwrite the source model.")
    try:
        if not path.is_file():
            raise FileNotFoundError(path)
        report = inspect(path, args.strict_warnings)
        result = 0 if report["status"] == "passed" else 1
    except Exception as error:
        report = {"status": "unavailable", "source": str(path), "reason": str(error),
                  "scope": "Validation did not complete; no conformance pass is claimed."}
        result = 2
    encoded = json.dumps(report, indent=2, ensure_ascii=False)+"\n"
    if args.output:
        args.output.write_text(encoded)
    sys.stdout.write(encoded)
    return result


if __name__ == "__main__":
    raise SystemExit(main())
