# iOS 0.2 (61): the shared code of Mac 2.0.34

Repository: `erdmncdr/clockin-ios`. Source: main at `dfc60a9`, the same source as Mac
2.0.34 (45), `docs/releases/mac-2.0.34-45.md`.

- Builds 59 and 60 have no record here. Their archives say: 0.2 (59) archived and uploaded
  on 2026-11-10 13:00 (+03), two minutes after `8703632` (the Mac 2.0.30 notes); 0.2 (60)
  archived and uploaded on 2026-12-30 01:42 (+03), after `a73d3e6` (Mac 2.0.33). Build 60
  holds the month-rate strings of `c824fea` and none of the later ones, which fits that
  commit. On App Store Connect on 2027-01-02: 59 is in Clockin Internal only
  (IN_BETA_TESTING, never submitted for beta review); 60 was processed but never added
  to a group; 58 is the build the public beta has (beta review APPROVED, expires
  2027-01-28).
- New for the iPhone since 60: month-rate rows fill the width, keep uniform decimals and
  mark a month still on the latest rate; the guide says where the month rates are listed;
  sheets reach their title and toolbar buttons through `sheetBars`
  (`Clockin/Views/Components/PlatformModifiers.swift`), which on iOS sets the navigation
  title and the cancel and confirm toolbar items as before.
- New since 58 (in 59 or 60 already, going by their dates): lira at each month's rate on
  the 15th and the rates under the History chart, weeks from Monday to Sunday, manual
  entries told from timer sessions, stats share pages in the level-up look.
- Built with Xcode 27.3 (27C47). The project defines no team; the archive was made with
  `CURRENT_PROJECT_VERSION=61 DEVELOPMENT_TEAM=LU36PKDPT3 -allowProvisioningUpdates`.

Archive `build/ios-release/Clockin-0.2-61.xcarchive`, team LU36PKDPT3; app and widget
extension both 0.2 (61) with privacy manifests; strict deep codesign verification passed.
Uploaded with `Tools/ios-release/ExportOptions.plist` on 2027-01-02 12:14 (+03):
"Upload succeeded", "EXPORT SUCCEEDED".

Processed (VALID) by 12:20; build id `21be17fc-361a-42c7-a8a5-1889222b1564`; expires
2027-04-02. What to Test in English and Turkish; added to Clockin Internal (internal
state IN_BETA_TESTING). Not added to Clockin Public Beta and not submitted for beta
review (external state READY_FOR_BETA_SUBMISSION): the owner looks at it on a phone first.
Done through the App Store Connect API with `Tools/ios-release/asc.py` (key in
`~/.appstoreconnect/private_keys`, issuer in `~/.appstoreconnect/issuer_id`), so no
browser sign-in is needed.

Verification: iOS build of the merged tree and the checks listed in the Mac 2.0.34
record; build and group states read back from the API. Not verified: anything on an
iPhone screen (the iOS Simulator does not work on this Mac).
