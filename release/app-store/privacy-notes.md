# Privacy answers and policy publication

The production configuration does not include local OAuth/backend configuration and rejects Google sign-in configuration at runtime. Initial-store AI and Google upload controls are not presented. Camera/scan geometry, selected photos, voice recordings and project information are retained in the selected device/iCloud library; sharing/export is user initiated. No advertising or tracking integration is enabled. App privacy manifest and SDK privacy manifests are bundled and checked in the archive.

Do not automatically select “Data Not Collected” merely from the app manifest. Before saving App Store privacy answers, inspect Xcode's aggregate privacy report and confirm actual behaviour of the final signed archive, SDKs and any backend. Apple distinguishes data processed only on device from data transmitted off-device that the developer or partners can access. Confirm support-email handling and any diagnostics visible to the developer. The current package must not enable the future Google service without a fresh privacy review.

The two HTML files in legal/ are staged public policy/support pages. They are not hosted and no public privacy-policy or support-page URL has been invented. The owner supplied kanala.babureddy@gmail.com. Review the policy's factual statements and support retention/deletion handling before publication, host both pages at HTTPS URLs, then fill supportURL and privacyPolicyURL in submission.json and App Store Connect. The app also includes an offline policy and support email.

1 December update: project removal now uses the independent five-day Bin. The
in-app policy and staged HTML explain restore and cleanup timing. Whole-project
AirDrop copies include notes, audio, photos and exports; receiving devices retain
independent copies and a local Received receipt. No new backend, analytics or
automatic upload is introduced. Device behavior and the final privacy report still
need verification; this document does not approve App Store privacy answers.

Required reason APIs currently declared: UserDefaults CA92.1, file timestamps C617.1, disk space E174.1. Existing reasons were preserved, not replaced by a blanket claim of compliance. Current linked SDKs, their notices and privacy resources are included; Sparkle is absent from the iOS archive. GoogleSignIn's own manifest declares categories including name, email, phone number, coarse location, identifiers and usage/other data. Sign-in is disabled in this store configuration, but these SDK declarations must still be reconciled with the final runtime and Apple privacy report rather than ignored.

Sources checked 28 November 2026:
- https://developer.apple.com/documentation/technotes/tn3183-adding-required-reason-api-entries-to-your-privacy-manifest
- https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api
- https://developer.apple.com/app-store/app-privacy-details/
- https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/
