# Capture frame evidence v1

Master section 5 authorizes versioned backward-compatible evidence. Add optional frameEvidence to SurveyPhoto and TechnicalCaptureKeyframe, sharing one Foundation model. Preserve existing required fields, pose/calibration/depth and file layouts. No rewrite on legacy read; absence stays unknown. Older editors may drop optional metadata on resave; retain original packages for rollback.

Version 1 records the same ARFrame timestamp, optional capture-journal ID, native tracking state, capture purpose (deliberate survey or automatic reconstruction evidence), optional positive exposure duration, exposure offset and ambient light intensity. Capture-journal ID groups evidence only: it is NOT a shared-coordinate, relocalization or measurement-quality proof. No registration is invented. The retained pose and calibration remain authoritative for their own frame; metadata timestamps must match exactly. Unknown camera values stay nil rather than use guessed defaults.

The native adapter reads the existing ARFrame and never changes session configuration, delegates, camera settings or cadence. Metadata persists with existing photo transactions and budgets. Gallery conversion forwards it unchanged. No voice data, new uploads, ISO inference, sharpness inference, depth-confidence aggregation or accuracy certification. Raw depth/confidence remain in TechnicalDepthSnapshot.

Validation rejects unsupported versions, invalid timestamps/exposure/light, and mismatched parent timestamps. Tests cover legacy absence, strict bad metadata rejection, purpose round-trip, photo/package/gallery retention and no geometry modification. Device exposure/tracking accuracy and actual session/registration/quality/automatic-selection workflows remain open.
