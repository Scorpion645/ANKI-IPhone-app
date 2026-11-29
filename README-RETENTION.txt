AnkiSync 2.7 — Verified rolling archive retention and iOS interface protection

This update preserves the existing shared journal, publisher roles and original named .apkg behavior.
Independent archive publishing still works one deck at a time, with a 64 MiB limit.
When a device/deck reaches five active independent versions, the bridge prepares a byte-identical,
SHA-256-verified recovery copy of the oldest locally observed version before writing a new version.
Only after successful new-version readback does it recheck and remove that old file from the active
shared version folder. Older snapshots remain in the recovery folder, not permanently erased.
No journal, original named .apkg, or other device's version directory is removed by retention.
An interrupted retirement can temporarily leave more than five active versions. An unexpectedly
large inventory or failed backup verification stops further rollover safely. Local recovery storage
grows over time; back it up separately. This is not permanent pruning or a distributed lock.

Local testing: desktop retention exercised on the actual uploaded ILD archive and synthetic archive
fixtures; corruption and failed-write tests passed on Linux. Swift extracted helper tests and full
source syntax parsing passed on Linux, not a complete Xcode build or iOS filesystem test.
No changes to designated publisher authority. No unattended canonical archive takeover.

INSTALL — iOS v2.7.0 (build 12)
Replace AnkiSync/Info.plist, AnkiSync/Resources/AnkiSync.html and AnkiSync/Sources/AnkiSyncViewController.swift in your existing GitHub repository, retaining the same signing identity and bundle identifier. Build the IPA using your existing workflow. Back up first; sideload over the existing application; do not uninstall it. Test iPad first.
The native revision guard automatically promotes the newer bundled UI, preserves newer signed runtime releases, and rejects older/unversioned signed HTML. Same revision with different bytes is rejected. Explicit emergency Restore UI can still return to the bundled version. Future signed releases need a strictly increasing revision in the HTML.
Do not apply the previous signed HTML update. No new signed pair is required for this build.
Retired copies appear under Files > On My iPad/iPhone > AnkiSync > AnkiSync-RetiredVersions (local app Documents). Back them up separately before uninstalling the app or changing signing identity.
