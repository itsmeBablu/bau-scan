# Whole-project transfer, Bin and install defaults

Implemented locally on 1 December 2026 after approval of the independent transfer,
Bin and receipt metadata. **Swift builds/tests, AirDrop and Apple UI rendering are
unverified on this Windows host.** No scanning, engineering accuracy or DIN claim
is made. Capture-derived evidence remains device validation pending.

## Share and receive

Open a named project, select the share icon in its Project header, then select
**AirDrop / Share entire project**. Alternatively, long-press a named project in
the Projects list and select **Share entire project**. Unsorted is a recovery
collection: assign its scans to a named project before sharing it. Mac has a
Projects toolbar button, with a share action inside each project.

The system share sheet supplies AirDrop on supported Apple devices. The sender
cannot query whether dWalkScan is installed on another device. Install a version
supporting this document type on the recipient; accept AirDrop and choose/open
with dWalkScan if the system asks. Successful import opens the project and adds
the **Received** badge. This routing needs verification on two physical devices.

### Independent transfer format, version 1

`<project name>.dwalkproject` is a directory document package, like `.roomscan`,
registered as `io.github.itsmebablu.dwalkscan.project` on both targets. It is not a
ZIP and does not replace any native scan format.

```
Renovation.dwalkproject/
  manifest.json                 # schemaVersion=1, transfer UUID, project index, files
  Payload/
    Rooms/<UUID>.roomscan/
    Houses/<UUID>.housescan/
    TechnicalRooms/<UUID>.technicalroom/
    SceneEdits/<source>-<UUID>.json
    Projects/<project UUID>/
      ARNotes/                  # per-room text, spatial evidence and audio
      Exports/                  # existing project deliverables
```

Only referenced assets and this project's owned notes/exports are copied. Native
packages include their photos, meshes and thumbnails. A Studio design also brings
its source scan. Missing/offline required assets fail the transfer instead of
producing a partial project. Settings, authentication material and other projects
are excluded. Source files are not modified.

`manifest.json.files` is a sorted array of `{path, bytes, sha256}` for all Payload
files. SHA-256 detects changed content; it is not sender authentication. Input is
bounded to 100,000 payload entries, 8 GiB and a 16 MiB manifest; individual native
readers retain their own limits. Symbolic links, path traversal and ambiguous
case-insensitive file names are rejected. The recipient checks the inventory and
native identities before publication, including note ownership/audio validation.

Project, scan, annotation and design IDs stay stable. Incoming library references
and staged note references become `local` on the recipient; spatial coordinates
are unchanged. Receipt metadata is a separate `Projects/<UUID>/received.json` with
transferID, projectID and receivedAt. Native formats and ProjectIndex v1 are not
extended. Reopening the exact same received transfer is idempotent and preserves
recipient edits. A different transfer colliding with an existing ID is refused;
this feature does not merge revisions or silently replace recipient data.

Publication uses a coordinated catalogue update, preflights every destination,
then writes `.import-recovery.json` inside `.project-import-*` under the same lock
before moving any files. Ordinary failures roll back moved files. Restart recovery
runs before project discovery/import and during foreground maintenance. It checks
every journalled asset against its recorded inventory before rolling back an
uncommitted import; a matching receipt/catalogue commit preserves recipient edits.
Edited assets, duplicate staged/published copies or unexpected staging files keep
the recovery data and produce an error for explicit review. Never delete originals
to bypass a collision. Multi-file publication itself is not a single filesystem
transaction: journal recovery still requires Mac fault tests and physical kill/
restart validation before release. AirDrop transport is also unverified here.

## Five-day project Bin

Settings → Storage → select a project → Move project to Bin. Settings → Storage →
Bin lists retained projects and Restore. Shared source scans needed by other
projects remain in place. Offline library references block removal.

Independent journals live in `Documents/ProjectBin/<UUID>.projectbin`. Their
version-1 metadata records a catalogue snapshot, original library-relative paths,
transaction ID, deletion/expiry dates and prepared/stored/restoring/purging state.
Data is renamed to hidden same-volume siblings, not copied between iCloud/local
volumes. Recovery checks interrupted moves/restores against the catalogue and
refuses ambiguous conflicts. Unavailable recovery data is retained for retry.

Restore is available for five elapsed days (432,000 seconds). Expired data is
purged on launch/foreground or opening/refreshing Bin when its library is
available. iOS does not guarantee execution at the exact expiry moment while the
app is closed. Files already sent to someone else are independent copies.
Individual scan deletion elsewhere retains its existing behavior.

## Defaults and branding

Fresh installations register Projects=list; House/Technik/Studio=fullWidth on
iPhone, grid on iPad/Mac; Appearance/Language=system; units=m with two decimals.
Explicit preferences from existing installations win. German system locale uses
`0,25 m`; English uses `0.25 m`. Technical fields explicitly defined in mm keep
their engineering units.

The supplied white logo supplies the universal iOS 1024px RGB app icon. About's
existing AppLogo image is unchanged. The transparent SVG animation is drawn
natively by DWalkLoadingView for actual app/workspace, Studio and export loading,
with a small centered mark and a static alternative for Reduce Motion. Native
launch screens and progress with meaningful numeric completion are not replaced
with artificial delays. The copied animation SVG has an escaped ampersand in a
CSS comment to make it valid XML; its geometry is unchanged.

## Files and verification

- Defaults: AppDefaults.swift, app registration, Measurements.swift and layout defaults.
- Branding/loading: iOS app icon, source SVGs, DWalkLoadingView.swift and loading call sites.
- Storage: ProjectPayload.swift, ProjectTransferPackage.swift, ProjectReceiptStore.swift,
  ProjectBinStore.swift. Existing native package writers/formats remain unchanged.
- UI: ProjectTransferViews.swift; project navigation, RootView/MacRootView, Settings,
  ProjectPrivacyView. project.yml registers the independent document type.
- Tests: AppDefaultsTests, ProjectTransferTests, ProjectBinTests (11 new XCTest methods).

Windows checks: Node repository tests, style/localization audits, icon dimensions
and source SVG/XML checks. Swift/XcodeGen/Apple SDKs are unavailable here. Run both
full Apple test schemes and the manual checklist in runChecks.md before release.
