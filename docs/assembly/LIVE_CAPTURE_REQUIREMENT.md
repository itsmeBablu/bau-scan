# Active goal amendment — 8 December 2026

This supersedes the earlier requirement for white live-scan outlines.

- Orange outlines and text “Scanning” throughout incomplete capture.
- Highlight the specific architectural edge needing another view with one short instruction.
- All outlines become green together with “Room ready for review” only when tracking is stable, boundaries are consistent, and observed architectural walls, corners, openings and ceilings have enough evidence for review.
- A walking loop, elapsed time or returning to the start is never sufficient.
- Small rooms may pass from few viewpoints. Automatically detected attic slopes require supported wall/slope junctions, ridge and roof-window edges. Furniture is excluded.
- Later conflicts return the whole room to orange and focus the affected feature.
- Partial Finish remains available and persists unresolved feature evidence into Adjust Plan.
- Acceptance: deliberately omit one visible attic roof-window edge; loop completion remains orange and requests that edge. Capturing it plus satisfying all remaining checks turns all outlines green together.
- Coverage readiness does not establish measurement accuracy.

Implementation must use public rendering APIs or an app-owned architectural overlay; do not claim RoomPlan's private outlines can be recolored through unsupported API.

## Current integration and outstanding device gate

The live checker consumes bounded classified AR mesh snapshots when the shared
RoomPlan session supplies them. Wall, floor, ceiling, window and door classes are
architectural evidence; table and seat classes are excluded. Window polygons on
inclined planes contribute individual roof-window edges. Observed slope edges
shared with another slope or wall receive ridge or wall-to-slope guidance.
Coverage identities hash surface identity plus edge index so adjacent faces cannot
share observations accidentally. Camera evidence refreshes between RoomPlan room
callbacks without restarting or reconfiguring RoomPlan's session.

Readiness remains conservative: truncated meshes, rejected polygon components,
open shells, missing classifications, unsupported edges, unstable tracking, or
conflicting geometry keep the scan orange. A one-second refresh cadence is only
scheduling; it is never evidence of coverage. Original capture and partial Finish
remain available.

Not yet verified: classified mesh availability during RoomPlan on the physical
phone, robust shared planar boundaries across AR mesh anchors, removal of native
white RoomPlan visualization, and the complete deliberate-missing-roof-window
physical acceptance scan. Synthetic evidence tests do not prove these device gates.

## Public rendering API finding — 9 December

Apple's RoomCaptureView reference explicitly describes isModelEnabled as the
miniature room rendering at the bottom of the view, not a switch for live white
architectural outlines. Disabling it is therefore not a solution to the native
outline overlap. Apple directs custom scan graphics to a RoomCaptureSession-based
custom presentation. The existing Finish-once capture lifecycle has not been
replaced merely to hide rendering; a custom camera presentation and physical
capture regression are still required before claiming orange/green-only visuals.

Sources inspected:
https://developer.apple.com/documentation/roomplan/roomcaptureview/ismodelenabled
https://developer.apple.com/documentation/roomplan/roomcaptureview

The app-owned Canvas now snapshots readiness once per drawing frame so every
architectural edge uses the same color and focused-feature decision. This avoids
recomputing enclosure/readiness for each line and makes the all-outlines-together
color invariant explicit. It does not remove RoomPlan's native overlays.
