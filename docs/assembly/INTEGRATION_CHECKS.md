# Integrated regression checks — 9 December 2026

The first broad macOS regression pass ran 723 tests with one skip and two
failures. One assertion still expected an unverified inter-room gap to be called
measured; it now expects the explicit assumption label. The other failure
reproduced in isolation while renaming a room in an ordinary house package.
Foundation canonicalized an existing temporary root to /var but left its
nonexistent layout-journal descendant under /private/var. The layout containment
check now resolves the nearest existing ancestor and appends the missing suffix.
Existing symlink rejection remains in place; no containment bypass was added.

Adjust Plan now receives the selected house story index, previews that story,
and merges its accepted repair back into the full house without changing the
unshown storeys. A regression checks preservation of the other story and rejects
merging an adjustment from a different house identity.

A broad green suite is regression evidence, not proof of the complete goal.
Physical live-scan readiness, original saved-scan replay, room/floor assembly
acceptance, native DWG support, explicit USD units, semantic attic IFC,
cross-anchor attic/dormer fitting and other documented requirements remain open.
The final iPhone installation is deferred until the full goal is ready, as asked.

Latest broad rerun: Executed 724 tests, with 1 test skipped and 0 failures (0 unexpected) in 95.438 (95.732) seconds
Result: TEST SUCCEEDED.
