# Mac 2.0.31 (42): month rate, stats share pictures, Mac polish

Source: `erdmncdr/clockin-ios` main at `b47a1c1`. Published to `erdmncdr/clockin-macos`.
Notes: `docs/release-notes-mac-2.0.31.md`. 2.0.30 (41) was prepared from `8703632` but never
published; its two changes (calendar weeks, manual entries) first reach users here.

- Lira conversion (`Shared/Core/ExchangeRates.swift`): `rate(onCalendarDay:)` returns the
  rate of the day's month, read on the 15th (`monthRateDate`). The lookup's nearest-earlier
  rule covers a 15th without a rate and, for the running month, gives the latest rate until
  the 15th has passed. `refresh` asks for one key per worked month, only once its 15th is
  over (`monthRateKeys`), instead of one per worked day. The pinned window's all-time total
  sums month by month (`ConvertedTotalCache`) instead of multiplying by the latest rate.
  Today, the timer, the menu bar and Desk Mode keep the latest rate. Guide, Reports note and
  README reworded. The owner asked for the 15th with no setting.
- Stats share (`Clockin/Views/Share/ShareStatsView.swift`): pages drawn with the level-up
  backdrop, rule and panel in the rank's colours, 360×640 at 3x, one file per page; the Mac
  sheet puts the picture beside the choices. "Best weekday" in Turkish no longer repeats
  "En iyi gün". Fixtures `--stats-share-render DIR`, `--stats-share-sheet`.
- Main window polish (subagent, Opus 5.6, branch `polish/screens`): shared capsule action
  buttons that keep their colour in an inactive window, History in cards with the period
  arrows beside the range picker, aligned header buttons, tab bar fade and clearance,
  Progress header share button, badge grid, thin focus outline. Clock out stays solid red
  at the owner's request. Fixtures in `ClockinMac/MacReviewFixture.swift`.
- Settings and sheets (subagent, Fable 5.2, branch `polish/settings`): `macSheetFrame` asks
  for a fitted sheet on macOS 15 and later, because the system form size ignored the ideal
  size; `macPreferredSheetSize` lets a screen state its own. Settings regrouped
  (Appearance, Companion, Backups, Troubleshooting), chevron rows for screens, accent-tint
  sidebar selection, rate change prompt as a dialog, grouped lists in sheets. Fixtures
  `--settings-category`, `--settings-sheet`, `--settings-push`, `--settings-app-sheet`.
- Built with Xcode 27.3 (27C47).

Verification: earnings 287, insights 148, sessiondisplay 66, share 32, historytry 87,
goals 42, momentum 17, macmenubar 17, macmover 15, raterange 22 (Europe/Istanbul and
America/Los_Angeles), maclayout 38, macpolish 33, crashaudit 206 and its typecheck
(macOS 14 and 15, iOS 17); Mac and iOS Debug builds; build.sh 2.0.31 42; notarize.sh
(accepted, stapled); package.sh; publish.sh --yes; live appcast 2.0.31 (42); website zip =
release zip (18693764 bytes), dmg 19704806 bytes. Seen in the Debug app on sample data, in
Turkish on Carbon: History with December at the 15 December rate (3,550.83 USD shown as
₺181,948.25 at 51.241), Today with a running timer, Settings General and Pay, both share
sheets. The rate service answered for 15 November (a Sunday), 15 December and 15 August.

Not verified: anything on iPhone beyond the build; hover, press and click behaviour (test
processes get no mouse input); themes other than Carbon and Daylight; macOS 14 and 15 at
run time; the session summary, reminder end, edit entry, badge detail, rank gallery and
desk-mode summary sheets at their new sizes; the pinned window's Total layout on real data;
an update from an installed 2.0.29 through Sparkle.

Left for the owner, from the subagents' reports: the Data footer says data is stored only
on this Mac while iCloud sync can be on; "Allow notifications" appears twice on the
Notifications page; the share sheets say both "Görseli paylaş" and "Resmi kopyala".
