# App Review notes — draft for App Store Connect

App: dWalkScan 1.0.0, iPhone and iPad, iOS/iPadOS 18 or later.
Bundle: io.github.itsmebablu.dwalkscan.
Contact: Babu Reddy Kanala — kanala.babureddy@gmail.com.
No app account or Google sign-in is required for scanning, project organisation, Studio or exports. No paid unlocks or in-app purchases are included in this build.

Room and home capture require Apple RoomPlan support and compatible LiDAR hardware. Please test capture on a compatible LiDAR-equipped iPhone Pro or iPad Pro and grant Camera access. On other supported devices, saved scan review, Studio and exports remain available; capture displays the existing unsupported-device guidance. Microphone access is used only for recording voice notes.


Basic live-capture review flow:
1. Complete onboarding and create a project.
2. Add a House/Room scan on a compatible device. Follow camera guidance and finish/save the scan.
3. Open the saved plan in House, inspect 2D/3D and room measurements.
4. Open Studio, edit a design, go back, then reopen it to check retained work.
5. Open the project's Reports and exports; generate a PDF and share/save it.
6. Settings → Privacy policy and Contact support remain available without sign-in.
7. Whole-project sharing: open a named project's Project tab → header share icon →
   AirDrop / Share entire project. The receiving build must support `.dwalkproject`.
8. Project removal: Settings → Storage → expand a project → Move project to Bin.
   Settings → Storage → Bin offers restore for five days; cleanup runs when the app can execute.

Original scans are retained separately from Studio design edits. Measurements and recognition are estimates; the app does not claim verified construction or engineering accuracy. Offline detection remains available. Google/AI placeholders and developer service configuration are not presented in the App Store build.

Provide the generated synthetic review sample separately if requested. Do not attach real customer/private scans. Screenshots are actual app UI with synthetic demo data, not evidence of measured real-world accuracy.

Before copying these notes into App Store Connect: add an owner's reachable review telephone number, publish the privacy/support pages and verify the distribution-signed build on physical iPhone and iPad. The owner plans to enroll on 1 December 2026; membership activation and distribution signing are still unverified. No review submission has been made. Complete release-gates.json and runChecks.md, including interrupted-import journal recovery validation, before submitting these draft instructions.
