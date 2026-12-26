# Mac App Store build: requirements

Pawn Shop 2.0 is listed on the Mac App Store beside its notarized disk image (tabletop-kit#26). The packaging steps
are tabletop-kit's `scripts/package-appstore.sh` (its `appstore-build` spec).

## R1 The build
- R1.1 `CHANNEL=appstore scripts/build-app.sh` (or `make appstore`) builds `build/appstore/Pawn Shop.pkg` from the
  same sources as the disk image.
- R1.2 No build has an updater (pawn-shop R6.3, retired 12-19): the App Store and TestFlight update the app
  (guideline 2.4.5(vii)).
- R1.3 No build asks for the Downloads folder, which only the updater used. The network client entitlement stays
  for tagging with the user's own Ollama.
- R1.4 The build number (`BUILD_NUMBER`) is apart from the version: it is the number of commits on main
  (scripts/version.sh), so it increases with every merge and every upload. The version is the one in the `VERSION`
  file, which names the release being worked toward. The bundle declares `ITSAppUsesNonExemptEncryption` as false, a
  copyright line and the real version.

## R2 Privacy
- R2.1 A privacy manifest ships in the bundle: no tracking, no data collected, user defaults and file attributes.
- R2.2 `PRIVACY.md` is the privacy policy, linked from the Help menu and from About.

## R3 Review
- R3.1 `APP-STORE-REVIEW.md` holds the review notes, with a use named for every entitlement. The file is kept out of the
  repository (`.git/info/exclude`).
