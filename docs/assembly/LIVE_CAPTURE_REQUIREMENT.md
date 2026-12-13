# Active goal amendment — 8 December 2026

## Latest simplification — native scanner restored

The user's later physical review reports furniture missing and rejects the custom
scanner/extra guide workflow. Latest request: keep the previous native spreading
RoomPlan graphics and furniture/coaching, with orange/green and double-tap only.
Native RoomCaptureView and its delegate final processing are restored; the custom
ARView/Canvas/line renderer and custom corner target sequence are removed.
Public tintColor is set orange/green, but native outline recoloring is NOT proven
and is not claimed supported. Do not silently restore the rejected custom renderer
merely to guarantee color. Capture success/furniture/native visuals need device
acceptance. The compact bottom-left status remains.

The user explicitly defines double-tap as showing the detected rectangle/cube
area, length and height. This is a later explicit authorization for that limited
live inspection interaction, superseding the earlier requirement to wait for the
Phase 9.3 Inspect button. It is an ephemeral read-only live-snapshot inspection,
not tap re-measurement/alignment, persistent measurement evidence or a geometry
change. Detection dimensions are preliminary; unknown accuracy remains unknown.
Original capture/voice/photo/pin touch ownership must remain intact. Post-scan
measurement-session storage and other schema gates are unchanged.

## Superseding user amendment — 9 December 2026, Mac device review

The user explicitly selected **Change to loop-completed green** after being
asked whether to retain the earlier evidence-only readiness rule. This supersedes
the green-trigger and missing-edge-loop acceptance text below. Orange means the
room loop is in progress; green/text **Room loop complete** means a completed
viewing/walking loop over observed room geometry, not complete architectural
coverage, measurement accuracy or accepted geometry. Missing edges/surfaces remain
in the original coverage evidence and Adjust Plan review; never mark them observed
merely because the UI is green. Tracking loss or later geometric conflicts can
return the display to orange.

The user also requested the former lower-corner → upper-corner startup coaching
and spreading thin edge style, in orange/green, with the status/instruction card
at bottom left above the microphone. Capture and partial Finish remain available
throughout coaching. Public RoomCaptureView does not expose a native outline tint;
the custom presentation is not claimed identical to Apple's private animation.
Attic outlines retain observed multi-sided walls and slope/ceiling polygons;
missing roof geometry is not fabricated. Existing mesh opt-in/device gates remain.

The loop implementation recognizes a stable full viewing turn returning to its
starting heading, or a spatially closed walk with departure, path and enclosed
area checks. No elapsed-time completion. Thresholds are UI heuristics, not sensor
accuracy. Lower/upper guidance uses observed corner targets; it never pauses or
restarts capture. All of these changes remain physical-device acceptance pending.

## Historical evidence-only requirement (green trigger superseded above)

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

## 10 December — further user scope

Continue to completion without treating a tested subset or iPhone installation as
full-goal completion. Proactively improve reliability/readability within existing
architecture. Recognize pillars and beams from observed evidence, retaining
review for ambiguous pillar/shaft or beam/bulkhead cases. Support multi-sided
rooms and roof surfaces, irregular window/door/element outlines, German building
terminology and commercial-building room-use suggestions. Do not infer structural
load-bearing status, DIN compliance, missing roofs, frame/reveal depth, door swing
or verified commercial use from insufficient observations. Preserve source/native
geometry; inferred room-use/classification proposals require explicit review.
