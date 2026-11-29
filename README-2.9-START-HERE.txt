AnkiSync 2.9 / interface revision 15 — Review, tile order and image zoom

Changes: answer reveal (including cloze) records a device-local ungraded viewing timestamp; the footer distinguishes this from a graded review. It does not change due dates, counts or journal scheduling. Grading uses the canonical stored card and existing review intervals. Drag the handle beside a deck name onto another deck to swap positions; keyboard arrows also work. Order is saved locally per device. Tap/click a card image or its magnifier to open a read-only viewer, with +, −, Fit and pinch gestures. Rendered cloze masks remain visible.

No journal, archive publication, retention, or desktop bridge changes. The iOS source also retains the authorized folder security scope during the app session and renews stale bookmarks while authorized, with automatic retries and permission-denied re-resolution. Apple can still revoke access; no software can bypass required authorization.

Validation: JavaScript syntax; isolated Chromium tests of actual added functions and review/grade paths with simulated application/storage state; Swift parser; iOS signed HTML verified against pinned key; ZIP integrity. No live iCloud, WebKit touch, Xcode build or real-device permission tests.

Update your existing GitHub repository: replace AnkiSync/Info.plist, AnkiSync/Resources/AnkiSync.html and AnkiSync/Sources/AnkiSyncViewController.swift. Run the existing IPA workflow and sideload over the current app with the same bundle/signing identity. Do not uninstall. Back up your iCloud Anki folder and use the latest verified deck exports before installation. The bundled revision is 15; the signed revision 15 is identical.
