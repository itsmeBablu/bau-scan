# Reference dependency audit — 12 December 2026

Initial official repository/license discovery, **not integration approval or platform verification**. No new dependency or reference assets installed. Exact commit, transitive licenses, binary size, build/performance and App Store distribution remain gates before use.

- [WesBos source license](https://github.com/wesbos/3d-model-anything/blob/main/LICENSE): MIT source; retain notices if adapting. [Separate assets terms](https://github.com/wesbos/3d-model-anything/blob/main/ASSETS-LICENSE.md) exclude demo data and promotional imagery from MIT. Do not copy office photos/data/textures. Capture/coverage/quality/reconstruction implementation audit outstanding.
- [Clipper2](https://github.com/AngusJohnson/Clipper2): BSL-1.0; C++/C#/Delphi implementation. Evaluate small native C++ bridge, controlled integer scale/overflow and polygon fixtures before adoption. No dependency added.
- [OCCT](https://github.com/Open-Cascade-SAS/OCCT): LGPL-2.1 with OCCT exception, commercial alternative. Mac prototype first; exact linking/distribution obligations and iOS feasibility unresolved.
- [IfcOpenShell](https://github.com/IfcOpenShell/IfcOpenShell): repository lists LGPL-3.0 and GPL-3.0 components. Audit exact selected library/tool boundaries; do not infer every component has one permissive license. Mac tool/service approach under investigation; no embedded engine.
- [Open3D](https://github.com/isl-org/Open3D/blob/main/LICENSE): official license source identified; detailed transitive/selected-build and macOS resource audit outstanding. Prefer optional local reconstruction worker; no capture-path integration.
- [Three.js](https://github.com/mrdoob/three.js): MIT; planned offline viewer, no automatic hosting. Browser packaging/security/performance audit outstanding.
- [ezdxf](https://github.com/mozman/ezdxf): MIT Python interface; candidate offline DXF validator/import worker, not an iOS runtime dependency. Verify exact supported DXF entities and units independently.
- [FreeCAD](https://github.com/FreeCAD/FreeCAD): LGPL-2.1 repository marker; reference architecture, not wholesale app embedding. Per-component/add-on licenses and interoperability tests outstanding.
- [SolveSpace](https://github.com/solvespace/solvespace): GPLv3-or-later. Reference only pending distribution/legal compatibility; no linking or copied solver code authorized by a permissive-license assumption.

The repository already uses local GeometryKit/PlanCleanup plus GoogleSignIn and Mac Sparkle; audit existing notices separately. Licenses above are discovery results from official sources, not legal clearance or proof of Apple platform support.
