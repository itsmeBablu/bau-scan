# Native USD export conformance — 11 December 2026

The production writer now uses public USDKit on iOS/macOS 27 and newer to add
missing MaterialBindingAPI declarations to its generated scene. It exports genuine
binary USDC or a native USDZ package. It does not convert geometry through OBJ,
rescale coordinates, edit source scans, or change the project's accepted revision.
No external library or package dependency was added.

SceneKit still builds the named architectural hierarchy and metre/Y-up geometry.
On supported systems the writer saves this generated scene to a private temporary
USDC, opens it with USDStage, applies the missing schema to bound prims and exports
the destination. USDC flattening is safe for this generated single-layer scene:
makeScene authors no references, variants or payloads. USDZ uses exportPackage.
Failure is propagated, rather than silently publishing the older uncorrected scene.

Older systems retain the existing writer and explicit usdMaterials limitation in
the manifest. Older-runtime material conformance is NOT proven. USDKit is guarded
at runtime and imported conditionally; the Mac binary's load command was verified
as LC_LOAD_WEAK_DYLIB. The iPhone arm64 build succeeded with the same weak load
command, and all 27 iOS export/hierarchy checks passed. Physical reader/scan
acceptance remains separate.

Public Apple references:

- [USDStage native package export](https://developer.apple.com/documentation/usdkit/usdstage/exportpackage(to:options:)-6s2wk)
- [USDStage flattened USD export](https://developer.apple.com/documentation/usdkit/usdstage/exportflattened(to:)-98kpc)
- [Material-binding requirements](https://developer.apple.com/documentation/usd/creating-usd-files-for-apple-devices)

## Independent gates

Use an existing OpenUSD Python reader environment; these tools do not install a
runtime or alter the delivered scene. Run BOTH gates on each emitted USDC/USDZ:

```sh
/path/to/openusd/python Scripts/check_project_usd_schema.py scene.usdc --strict-warnings --output scene-schema.json
/path/to/openusd/python Scripts/inspect_project_usd.py scene.usdc accepted-layout.json --expected expected.json
```

The schema checker requires material-binding, shader SDR and stage-metadata
validators to be loaded. Missing validators, unreadable scenes and unsupported
reader APIs report unavailable and exit 2. Validator/project errors exit 1.
Only completed checks with no errors (and no warnings in strict mode) exit 0.
It checks the composed stage with the currently selected variants, not every
possible variant selection. It refuses to overwrite the input model, including
through a hard-linked report path. Geometry/IDs/bounds and physical measurements
are explicitly separate gates.

Run the five checker regressions with the same reader environment:

```sh
/path/to/openusd/python Scripts/test_check_project_usd_schema.py
```

Checks cover valid authored metre/Y-up data, missing binding API, an explicitly
repaired disposable synthetic control, absent/nonfinite metre metadata, unreadable
files and source/report alias preservation. Without OpenUSD these tests skip;
a skip is not reader acceptance.

## Current evidence and rejected alternatives

The real production exporter regenerated direct multi-floor, attic/window-cut and
multi-pitch/irregular-window fixtures. All six USDC/USDZ outputs passed the 30
available OpenUSD validators with strict warnings enabled, and separately passed
exact hierarchy/element IDs, triangles, world bounds, analytic cut areas, window
boundaries and metre/Y-up checks. Fixture/report root:
`/tmp/dwalk-20261211-usdkit-production`. Mac export subset: 25 tests passed before
the additional direct schema assertion; use the current Mac continuation for the
latest Mac/iOS results. These are synthetic acceptance fixtures, not field scans.

Earlier SceneKit-only production fixture files remain unchanged and fail the new
schema gate: 16 missing-binding errors in each retained combined building file;
the older four-room fixture has 22. This provides a real negative control.

Two native conversions were investigated and rejected before production changes:

- Model I/O USDC re-export adds the binding API but drops authored metre metadata
  and adds 66 shader-property type errors in the trial. A clean binding count
  alone does not qualify as conformance.
- Entity.write produced a compiled RealityKit asset bundle under the trial USDC
  and USDZ names. OpenUSD rejected those files. Filename extensions are not proof
  of USD content; the production writer continues to verify native headers.

The successful alternative is USDKit schema authoring, whose availability was
confirmed in the installed public SDK and on this Mac. The last device inventory
reports iOS 27.2.1, but the phone is currently unavailable. No installation or push
was performed. Older-runtime fallback, native house replay, Revit/Quick Look,
AirDrop and physical measurement acceptance still require their own evidence.
