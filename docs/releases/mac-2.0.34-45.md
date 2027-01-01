# Mac 2.0.34 (45): themed sheets, month-rate rows, short-heatmap panel

Source: `erdmncdr/clockin-ios` main at `4ef10ae`. Published to `erdmncdr/clockin-macos`.
Notes: `docs/release-notes-mac-2.0.34.md`.

- Sheets on the Mac draw their own title and button strip in the theme
  (`ClockinMac/MacSheetBars.swift`, reached through `sheetBars` in
  `Clockin/Views/Components/PlatformModifiers.swift`; the iPhone branch keeps the
  navigation title and toolbar items). Sheets size to their content and a sheet that fits
  no longer scrolls (`MacChrome.swift` overflow measure). "Delete entry" sits at the left
  of the button strip; import and outfit-preview buttons share one strip; "End shift" in
  the end-time sheet is solid red; Escape also closes sheets with only a Done button.
- Month rates fill the row, keep uniform decimals, mark a month still on the latest rate
  and sit below the averages on the Mac. Week shows weekday labels, All shows the year.
- A heatmap of five weeks or fewer shows the selected day, range totals and the legend in
  a panel beside the grid. The Goals page lost its title on the Mac. The guide says where
  the month rates are listed.
- Debug only: a launch with review arguments (`--…` or `-Clockin.…`) never starts iCloud
  sync (`SyncCoordinator.isReviewLaunch`). Before this, fixture launches of the Debug app
  synced sample data to the CloudKit development environment; the production container
  was not written (Debug has no production entitlement).
- Built with Xcode 27.3 (27C47).

Verification: Mac and iOS Debug builds; maclayout 38, macpolish 33, crashaudit 206,
sync 354, syncapp 128, fontchoice 145, rollingtext, iphonefollowsmac 24, raterange 26
(Europe/Istanbul and America/Los_Angeles), earnings 287, historytry 87; build.sh 2.0.34 45;
notarize.sh (accepted, stapled); package.sh; publish.sh --yes; live appcast 2.0.34 (45);
website zip = release zip (18897330 bytes), dmg 19910860 bytes. Seen in the Debug app on
sample data, in Turkish: all 24 sheets on Carbon and eight on Daylight; History 6 months
and All with 14 months, Goals, Today on Synthwave, History Month on Daylight.

Not seen: the iPhone beyond its build (the shared sheet helper and month rates reach it);
real clicks, hover and the resize animation; the four-week heatmap panel on the merged
build (seen only in the branch's own captures); macOS 14 and 15 at run time; sheets in the
other six themes; a Sparkle update from an installed 2.0.33.
