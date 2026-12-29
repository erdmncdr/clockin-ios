# Clockin for iPhone

A time tracker for people paid by the hour. Start the clock and the money
counts up with it, on the Lock Screen and in the Dynamic Island as well as in
the app, so the answer to "what have I earned today" never needs the app
reopened.

Written in SwiftUI for iOS 17 and later. Shipping on TestFlight as 0.2.

## What it does

- **A running clock that shows money.** Hourly rate schedules with start dates,
  USD with a Turkish lira equivalent, and a session that keeps counting across
  relaunches.
- **Widgets and a Live Activity.** Home screen and Lock Screen widgets, a Live
  Activity with pause and clock out controls, and Control Center controls.
  A small push service keeps the amount current while the app is closed.
- **History that reads like a timesheet.** Pageable by week, month or six
  months, grouped by day, with a chart, monthly goals and pace. Imports a
  timecard CSV or pasted timecard text and refuses to double a day.
- **Focus chimes and radio.** Eight synthesised chimes on an interval you pick,
  plus internet radio while you work.
- **A companion.** A pixel mascot that reacts to the work, levels up, earns
  focus coins, and has a wardrobe and a room you can arrange.
- **English and Turkish.** Follows the iPhone's language, or pick one in
  Settings; the widgets, Live Activity and notifications switch with the app.

## Requirements

Xcode with the iOS 18 SDK or later. The app targets iOS 17. Running on a real
iPhone needs a development team set in Xcode; the project does not define one.

## Build and run

```bash
xcodebuild -project Clockin.xcodeproj -scheme Clockin -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -derivedDataPath build/DerivedData build
xcrun simctl install booted build/DerivedData/Build/Products/Debug-iphonesimulator/Clockin.app
xcrun simctl launch booted com.erdmncdr.clockin
```

## Layout

```text
Clockin.xcodeproj   targets: Clockin, ClockinWidgets
Clockin/            the app: screens, Shortcuts provider, icon
Clockin/Audio/      bundled focus chimes, in-app playback, notifications and focus radio
Clockin/Companion/  companion nudges and their scheduling
Clockin/Celebrations/  level ups, badges and their motion
Shared/Core/        store, models and importers
Shared/Sync/        App Group storage, widget snapshot, Live Activity state
Shared/Mascot/      motion engine, drawn frames, wardrobe and room layout
Shared/Intents/     clock in, clock out, pause
ClockinWidgets/     widget and Live Activity
Tools/              scripts that generate the art and the chime sounds
Tests/manual/       dependency-free checks
docs/               implementation notes; docs/releases/ has a record for every TestFlight build
```

`docs/implementation-notes.md` covers the parts that are decided rather than
obvious: platform limits, the chime and radio, the companion's moods and
motion, and the wardrobe. `PERFORMANCE.md` covers the rendering and battery
work, and `PARITY.md` tracks what the desktop version has that this one does
not.

## Origin

Clockin began as a macOS app built with a collaborator. This iPhone version is
a separate application written for the phone: its screens, widgets, Live
Activity, companion and check suite are new here. `Shared/Core`, the store,
models and importers, started as a port of that macOS core and has grown apart
from it since. That macOS app is MIT licensed and its notice is kept in
`NOTICE.md`.

## License

[PolyForm Noncommercial 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0).
Read it, build it, change it, share it, for any purpose that is not commercial.
Commercial use needs permission. The full terms are in `LICENSE`.

## Checks

Each check prints `ok` lines and exits non-zero on the first failure. Run from this folder.
The skin and armour suites cover all fourteen HD skins across 66 frames and fixed poses;
wardrobe-art also checks their cached 80 px output.

```bash
swiftc -swift-version 6 -strict-concurrency=complete -warnings-as-errors -module-cache-path /tmp/clockin-timerlog-cache Shared/Core/AppLanguage.swift Shared/Core/Models.swift Shared/Core/TimerStartLog.swift Shared/Core/ClockStore.swift Shared/Core/WardrobeBackup.swift Shared/Core/ImportComparison.swift Shared/Core/PastedTextImporter.swift Shared/Core/CSVImporter.swift Shared/Core/SessionOverlap.swift Tests/manual/timerlog/main.swift -o /tmp/clockin-timerlog-tests && /tmp/clockin-timerlog-tests
Tests/manual/fontchoice/run # theme-independent fonts, rolling resolution and backward-compatible widget/activity payloads
Tests/manual/rollingtext/run # Turkish/English glyph rendering, font designs, narrow proposals and iOS renderer typecheck
Tests/manual/sync/run # includes bounded-history algebra, recovery limits and five-year simulation
Tests/manual/sync/run persistence # buyuk pass, sessiz poll, kapanis ve hatali yazma sayilari
Tests/manual/sync/run capability # yedi yetkisiz acilis; container veya ag islemi yok
Tests/manual/crashaudit/run # bozuk veri, yinelenen kimlik, tarih/sayi sinirlari ve imza okuyucu
Tests/manual/crashaudit/platform-run # yerel font/ikon/uyari ve iOS SDK denetimi
python3 Tests/manual/crashaudit/typecheck.py # dort hedef; macOS 14/15 ve iOS 17, belgelenen macro ikameleri
Tests/manual/sync/run typecheck
Tests/manual/sync/run codec
Tests/manual/sync/run send # offline send policy, per-pass bounds and cancellable retry scheduling
Tests/manual/syncapp/run # real stores and coordinator with a fake transport; no CloudKit calls
Tests/manual/syncapp/run typecheck # macOS and iOS Simulator, Swift 6 strict concurrency / warnings as errors
Tests/manual/macliveactivitytip/run # Mac-only sync-arrival tip, local dismissal and Settings URL fallback
Tests/manual/iphonefollowsmac/run # remote-start notification detector and background Live Activity decisions
Tests/manual/iphonefollowsmac/run typecheck # same detector/store sources on iOS Simulator, Swift 6 strict concurrency

swiftc -swift-version 6 -strict-concurrency=complete -D WIDGET_EXTENSION -module-cache-path /tmp/clockin-wardrobe-cache Shared/Core/AppLanguage.swift Shared/Mascot/MascotMotion.swift Shared/Mascot/MascotFrames.swift Shared/Mascot/ArmorHD.swift Shared/Mascot/ArmorHDPixels.swift Shared/Mascot/ArmorHDParts.swift Shared/Mascot/ArmorHDCache.swift Shared/Mascot/WardrobeArt.swift Shared/Mascot/CompanionAccessory.swift Clockin/Celebrations/CelebrationRules.swift Shared/Core/Models.swift Shared/Core/WardrobeBackup.swift Shared/Mascot/Wardrobe.swift Shared/Mascot/WardrobePalette.swift Shared/Mascot/WardrobeSkins.swift Shared/Mascot/WardrobeCatalog.swift Clockin/Views/Goals/GoalProgress.swift Clockin/Views/Insights/InsightsSnapshot.swift Clockin/Views/Insights/InsightsBadges.swift Clockin/Views/Companion/WardrobeEarnings.swift Shared/Mascot/RoomArrangement.swift Shared/Mascot/RoomPlacement.swift Shared/Mascot/HomeSceneLayout.swift Shared/Mascot/HeritageArt.swift Tests/manual/wardrobe/main.swift -o /tmp/clockin-wardrobe-tests && /tmp/clockin-wardrobe-tests
swift -module-cache-path /tmp/clockin-art-module-cache Tests/manual/skins/run.swift
swift -module-cache-path /tmp/clockin-art-module-cache Tests/manual/armorhd/run.swift
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-radio-module-cache Shared/Core/AppLanguage.swift Clockin/Audio/RadioStation.swift Tests/manual/radio/main.swift -o /tmp/clockin-radio-tests && /tmp/clockin-radio-tests
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-celebrate-module-cache Shared/Core/AppLanguage.swift Shared/Mascot/CompanionAccessory.swift Clockin/Celebrations/CelebrationRules.swift Shared/Core/Models.swift Shared/Mascot/MascotMotion.swift Shared/Mascot/Wardrobe.swift Shared/Mascot/WardrobeCatalog.swift Shared/Mascot/RoomArrangement.swift Shared/Mascot/RoomPlacement.swift Shared/Mascot/HomeSceneLayout.swift Clockin/Views/Goals/GoalProgress.swift Clockin/Views/Insights/InsightsSnapshot.swift Clockin/Views/Insights/InsightsBadges.swift Clockin/Views/Companion/WardrobeEarnings.swift Clockin/Views/Companion/WardrobeStore.swift Clockin/Companion/NudgePlanner.swift Clockin/Companion/NudgeCopy.swift Clockin/Audio/FocusChimeSound.swift ClockinMac/MacLegacyMigration.swift Tests/manual/celebrations/main.swift -o /tmp/clockin-celebration-tests && /tmp/clockin-celebration-tests
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-rolling-module-cache Clockin/Views/Components/RollingNumber.swift Tests/manual/rolling/main.swift -o /tmp/clockin-rolling-tests && /tmp/clockin-rolling-tests
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-haptics-module-cache Shared/Theme/HapticEvent.swift Tests/manual/haptics/main.swift -o /tmp/clockin-haptics-tests && /tmp/clockin-haptics-tests
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-levelup-module-cache Clockin/Celebrations/LevelUpTiming.swift Tests/manual/levelup/main.swift -o /tmp/clockin-levelup-tests && /tmp/clockin-levelup-tests
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-levelprestige-module-cache Shared/Core/AppLanguage.swift Clockin/Celebrations/LevelPrestige.swift Tests/manual/levelprestige/main.swift -o /tmp/clockin-levelprestige-tests && /tmp/clockin-levelprestige-tests
swiftc -swift-version 6 -strict-concurrency=complete Shared/Core/AppLanguage.swift Shared/Theme/ClockinThemeChoice.swift Shared/Core/Models.swift Shared/Sync/ClockinSnapshot.swift Tests/manual/snapshot/main.swift -o /tmp/clockin-snapshot-tests && /tmp/clockin-snapshot-tests
swiftc -swift-version 6 Shared/Core/AppLanguage.swift Shared/Core/Models.swift Shared/Core/TimerStartLog.swift Shared/Core/ClockStore.swift Shared/Core/WardrobeBackup.swift Shared/Core/ImportComparison.swift Shared/Core/PastedTextImporter.swift Shared/Core/CSVImporter.swift Shared/Core/SessionOverlap.swift Tests/manual/import/main.swift -o /tmp/clockin-import-tests && /tmp/clockin-import-tests
swiftc -swift-version 6 Shared/Core/AppLanguage.swift Shared/Core/Models.swift Shared/Core/TimerStartLog.swift Shared/Core/ClockStore.swift Shared/Core/WardrobeBackup.swift Shared/Core/ImportComparison.swift Shared/Core/PastedTextImporter.swift Shared/Core/CSVImporter.swift Shared/Core/SessionOverlap.swift Tests/manual/backups/main.swift -o /tmp/clockin-backup-tests && /tmp/clockin-backup-tests
swiftc -swift-version 6 Shared/Core/AppLanguage.swift Shared/Core/Models.swift Shared/Core/SessionOverlap.swift Tests/manual/overlap/main.swift -o /tmp/clockin-overlap-tests && /tmp/clockin-overlap-tests
swiftc -swift-version 6 Shared/Core/AppLanguage.swift Shared/Core/ExchangeRates.swift Tests/manual/raterange/main.swift -o /tmp/clockin-ratedate-tests && TZ=Europe/Istanbul /tmp/clockin-ratedate-tests
swiftc -swift-version 6 Shared/Core/AppLanguage.swift Shared/Core/Models.swift Clockin/Views/Earnings/EarningsPeriod.swift Clockin/Views/Earnings/EarningsSnapshot.swift Clockin/Views/Earnings/MonthPerformance.swift Clockin/Views/Goals/GoalProgress.swift Clockin/Views/Insights/InsightsSnapshot.swift Clockin/Views/Insights/InsightsBadges.swift Clockin/Views/Insights/CalendarWeek.swift Tests/manual/earnings/main.swift -o /tmp/clockin-earnings-tests && /tmp/clockin-earnings-tests
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-historytry-module-cache Shared/Core/AppLanguage.swift Shared/Core/Models.swift Shared/Core/ExchangeRates.swift Clockin/Views/Earnings/EarningsPeriod.swift Clockin/Views/Earnings/EarningsSnapshot.swift Clockin/Views/Earnings/MonthPerformance.swift Clockin/Views/Goals/GoalProgress.swift ClockinWidgets/ReadyWidgetPlacement.swift Clockin/Views/Insights/CalendarWeek.swift Tests/manual/historytry/main.swift -o /tmp/clockin-historytry-tests && /tmp/clockin-historytry-tests
swiftc -swift-version 6 Shared/Core/AppLanguage.swift Shared/Core/Models.swift Clockin/Views/Goals/GoalProgress.swift Clockin/Views/Insights/InsightsSnapshot.swift Clockin/Views/Insights/InsightsBadges.swift Clockin/Views/Insights/InsightsPeriods.swift Clockin/Views/Insights/CalendarWeek.swift Tests/manual/insights/main.swift -o /tmp/clockin-insights-tests && /tmp/clockin-insights-tests
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-mascot-module-cache Shared/Core/AppLanguage.swift Shared/Core/Models.swift Shared/Theme/ClockinThemeChoice.swift Shared/Sync/AppGroup.swift Shared/Sync/ClockinSnapshot.swift Shared/Mascot/MascotMotion.swift Shared/Mascot/MascotState.swift Tests/manual/mascot/main.swift -o /tmp/clockin-mascot-tests && /tmp/clockin-mascot-tests
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-mascot2-module-cache Shared/Core/AppLanguage.swift Shared/Core/Models.swift Shared/Theme/ClockinThemeChoice.swift Shared/Sync/AppGroup.swift Shared/Sync/ClockinSnapshot.swift Shared/Mascot/MascotMotion.swift Shared/Mascot/MascotState.swift Shared/Mascot/CompanionAccessory.swift Clockin/Celebrations/CelebrationRules.swift Tests/manual/companion2/main.swift -o /tmp/clockin-companion2-tests && /tmp/clockin-companion2-tests
swiftc -swift-version 6 Shared/Core/AppLanguage.swift Clockin/Views/Mascot/CompanionMode.swift Tests/manual/companion/main.swift -o /tmp/clockin-companion-tests && /tmp/clockin-companion-tests
swiftc -swift-version 6 Clockin/Views/Momentum/MoneyMomentum.swift Tests/manual/momentum/main.swift -o /tmp/clockin-momentum-tests && /tmp/clockin-momentum-tests
swiftc -swift-version 6 Shared/Core/AppLanguage.swift Clockin/Views/Share/ShareStatsFields.swift Clockin/Views/Share/LevelShareLayout.swift Tests/manual/share/main.swift -o /tmp/clockin-share-tests && /tmp/clockin-share-tests
swiftc -swift-version 6 Shared/Core/AppLanguage.swift Shared/Theme/ClockinThemeChoice.swift Shared/Core/Models.swift Shared/Sync/AppGroup.swift Shared/Sync/ClockinSnapshot.swift Tests/manual/widgettheme/main.swift -o /tmp/clockin-widgettheme-tests && /tmp/clockin-widgettheme-tests
swiftc -swift-version 6 Clockin/Audio/ChimeSchedule.swift Tests/manual/chime/main.swift -o /tmp/clockin-chime-tests && /tmp/clockin-chime-tests
swiftc -swift-version 6 -strict-concurrency=complete Shared/Core/AppLanguage.swift Clockin/Audio/FocusChimeSound.swift Tests/manual/chimesound/main.swift -o /tmp/clockin-chimesound-tests && /tmp/clockin-chimesound-tests
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-controls-module-cache Shared/Core/AppLanguage.swift Shared/Theme/ClockinThemeChoice.swift Shared/Core/Models.swift Shared/Sync/AppGroup.swift Shared/Sync/ClockinSnapshot.swift ClockinWidgets/ClockinControlState.swift Tests/manual/controls/main.swift -o /tmp/clockin-controls-tests && /tmp/clockin-controls-tests
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-reminder-module-cache Shared/Core/AppLanguage.swift Shared/Core/Models.swift Clockin/Audio/LongSessionReminderSchedule.swift Tests/manual/reminder/main.swift -o /tmp/clockin-reminder-tests && /tmp/clockin-reminder-tests
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-nudges-module-cache Shared/Core/AppLanguage.swift Shared/Core/Models.swift Clockin/Companion/NudgePlanner.swift Clockin/Companion/NudgeCopy.swift Tests/manual/nudges/main.swift -o /tmp/clockin-nudges-tests && /tmp/clockin-nudges-tests
swiftc -swift-version 6 Clockin/Views/Goals/GoalProgress.swift Clockin/Views/Goals/DecimalEditing.swift Tests/manual/goals/main.swift -o /tmp/clockin-goals-tests && /tmp/clockin-goals-tests
swiftc -swift-version 6 Shared/Core/AppLanguage.swift Shared/Core/Models.swift Shared/Core/TimerStartLog.swift Shared/Core/ClockStore.swift Shared/Core/WardrobeBackup.swift Shared/Core/ImportComparison.swift Shared/Core/PastedTextImporter.swift Shared/Core/CSVImporter.swift Shared/Core/SessionOverlap.swift Tests/manual/sessions/main.swift -o /tmp/clockin-sessions-tests && /tmp/clockin-sessions-tests
swiftc -swift-version 6 Shared/Core/AppLanguage.swift Shared/Core/Models.swift Shared/Core/TimerStartLog.swift Shared/Core/ClockStore.swift Shared/Core/WardrobeBackup.swift Shared/Core/ImportComparison.swift Shared/Core/PastedTextImporter.swift Shared/Core/CSVImporter.swift Shared/Core/SessionOverlap.swift Tests/manual/maccompat/main.swift -o /tmp/clockin-maccompat-tests && /tmp/clockin-maccompat-tests
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-macmigration-cache Shared/Core/AppLanguage.swift Clockin/Audio/FocusChimeSound.swift ClockinMac/MacLegacyMigration.swift Tests/manual/macmigration/main.swift -o /tmp/clockin-macmigration-tests && /tmp/clockin-macmigration-tests
swiftc -swift-version 6 Shared/Core/Models.swift Shared/Core/AppLanguage.swift ClockinMac/MacDurationText.swift ClockinMac/MenuBarController.swift ClockinMac/MenuBarStatus.swift ClockinMac/MenuBarIcon.swift ClockinMac/MenuBarVisibility.swift ClockinMac/ApplicationMover.swift ClockinMac/MenuBarProbe.swift Tests/manual/macmenubar/main.swift -o /tmp/clockin-macmenubar && /tmp/clockin-macmenubar
swiftc -swift-version 6 Shared/Core/AppLanguage.swift ClockinMac/ApplicationMover.swift ClockinMac/MoveToApplications.swift Tests/manual/macmover/main.swift -o /tmp/clockin-macmover && /tmp/clockin-macmover
swiftc -swift-version 6 ClockinMac/ChromeExtensionInstaller.swift Tests/manual/chromeicons/main.swift -o /tmp/clockin-chromeicons && /tmp/clockin-chromeicons "$PWD/build/DerivedData/Build/Products/Debug/Clockin.app"
swiftc -swift-version 6 ClockinMac/PinnedWindowChrome.swift Tests/manual/pinnedwindow/main.swift -o /tmp/clockin-pinnedwindow && /tmp/clockin-pinnedwindow
bash Tests/manual/chromeextension/run # Chrome extension: picking buttons and clockin:// links, in headless Chrome (needs Chrome and Node)
swiftc -swift-version 6 Shared/Core/AppLanguage.swift Shared/Core/Models.swift Shared/Core/TimerStartLog.swift Shared/Core/ClockStore.swift Shared/Core/WardrobeBackup.swift Shared/Core/ImportComparison.swift Shared/Core/PastedTextImporter.swift Shared/Core/CSVImporter.swift Shared/Core/SessionOverlap.swift Shared/Theme/ClockinThemeChoice.swift Shared/Sync/ClockinSnapshot.swift Shared/Sync/ClockinSnapshot+Store.swift Tests/manual/rates/main.swift -o /tmp/clockin-rates-tests && /tmp/clockin-rates-tests
swiftc -swift-version 6 Shared/Core/AppLanguage.swift Shared/Core/Models.swift Shared/Core/TimerStartLog.swift Shared/Core/ClockStore.swift Shared/Core/WardrobeBackup.swift Shared/Core/ImportComparison.swift Shared/Core/PastedTextImporter.swift Shared/Core/CSVImporter.swift Shared/Core/SessionOverlap.swift Shared/Theme/ClockinThemeChoice.swift Shared/Sync/ClockinSnapshot.swift Shared/Sync/ClockinSnapshot+Store.swift Tests/manual/feedback/main.swift -o /tmp/clockin-feedback-tests && /tmp/clockin-feedback-tests
swiftc -swift-version 6 -strict-concurrency=complete Shared/Core/AppLanguage.swift Shared/Core/Models.swift Shared/Core/ImportComparison.swift Shared/Core/PastedTextImporter.swift Shared/Core/CSVImporter.swift Tests/manual/sessiondisplay/main.swift -o /tmp/clockin-sessiondisplay-tests && /tmp/clockin-sessiondisplay-tests
swiftc -swift-version 6 -strict-concurrency=complete -module-cache-path /tmp/clockin-registry-cache Shared/Sync/LiveActivityRegistry.swift Tests/manual/liveactivityregistry/main.swift -o /tmp/clockin-registry-tests && /tmp/clockin-registry-tests
```

The crash-audit SDK check uses the locally cached Sparkle framework (or
`SPARKLE_FRAMEWORK_DIR`) and makes no network requests. In this restricted host,
SwiftUI's macro plugin cannot start its nested sandbox. The harness therefore
uses an explicit palette `EnvironmentKey`, the public `SwiftUI.State` property
wrapper through a type alias, and a non-observing `LanguageSwitch` boundary copy.
These checks cover availability and Swift 6 isolation, not macro expansion,
signed launch or UI behavior on macOS 14/15. Production sources are not rewritten.

The rolling check covers right-indexed glyph diffs, length changes, timer carries,
increasing/decreasing semantic values, prefix/suffix currencies, Turkish formatting,
all combinations of the motion/power/thermal/visibility policy, and the UIKit renderer's
update lifecycle, interruption, restyling, detachment, intrinsic sizing and baseline
alignment. Device CPU and
visual checks for the rolling digits are described in `PERFORMANCE.md`.
The rollingtext check additionally paints native Mac glyphs for Turkish/English
strings across four designs and 9-120 pt sizes, checks narrow bounds and scale
floors, and exercises SwiftUI leading/trailing reservation sizing. Its hosting
fixture uses the same explicit State-wrapper alias as the SDK check, with test
theme/visibility boundaries. The iOS renderer is SDK-typechecked; this is not an
iPhone runtime or Dynamic Type screenshot test.

USD accounts can select TRY in History to change all money values on that page.
The choice is saved as `Clockin.HistoryShowsTRY` (USD by default). Each session
uses its month's rate: the rate on the 15th of the month it started in (the last rate
before the 15th when that day has none, and the latest rate until the 15th of the
running month has passed). The pinned window's all-time total is summed the same way.
Totals, averages and projections sum those amounts. Missing rates
keep the affected rows, days, totals or projections in USD, with one
"Some rates are unavailable" note. TRY charts omit days without rates, or months containing such days; when no
day has a rate, the chart falls back to USD. A compact secondary line shows the other
currency where available. No stored earnings or app currency setting changes.

The historytry check uses synthetic sessions and rates to cover exact and missing
days, nearest-earlier fallback, no rates, mixed availability, rows/day/month sums,
active sessions, averages and projections, and the widget's collision clamp.
Page calculations and rate lookups are cached, including missing lookup results.
Currency selection reuses both cached amounts and animates totals once.

For the medium widget, compare Ready at 321 by 152 pt, normal and maximum honored
text size (xLarge), and a long amount. Its text shares the full-width button's
center unless the 80 pt companion plus 8 pt gap requires a minimal right shift.
The two-column Working and Paused layouts remain unchanged. Previews include
these states and the narrow Ready cases. Widget updates have no transitions.

History opens on the current calendar month by default. The last range is saved,
but its page is not. Week uses the calendar's first weekday; Month starts on the 1st.
6 months uses six-month blocks ending in the current month, with one bar per month;
previous pages cover the preceding six months. All is not pageable. Range changes
keep the selected page's anchor date. Totals and the session list follow the page.

The earnings check also covers calendar boundaries, DST, paging, range anchoring,
monthly totals, worked-day averages, the shared Insights pace, shorter-month
comparisons, cumulative/target series, gesture thresholds and goal prompt rules.
The projection adds the completed-work average of the last 7 days for each day
after today. Prior months show final totals, compared with the current goal.

On a simulator, verify History's horizontal swipe and chevrons, its forward limit,
vertical scrolling started over the chart, day taps, empty pages, range switching,
USD/TRY, large text, VoiceOver and Reduce Motion. Verify that Set goals opens
Insights with Edit goals expanded and Daily focused, including when Insights was
previously scrolled down. With no completed sessions, check both idle and running
states; the reminder should appear only after the first completed session.

Build 7 feedback checks: on a fresh History launch, compare the first swipe,
the next swipe, and both chevrons with populated and empty pages in Week, Month and
6 months. Bars cross-fade for 0.22 seconds; the period header and totals keep their
numeric transitions. Repeat after selecting a bar, changing range, and enabling
Reduce Motion. A minute refresh must not trigger the page transition.

History roll regression: use synthetic sessions on two adjacent pages with
different totals and different day-section counts, followed by an empty page.
On a fresh launch, check populated to populated, populated to empty, empty to
populated and the return to the initial page, using swipes and both chevrons.
The title, earnings, duration and completed count must roll together; monthly
summary metrics also roll. Charts cross-fade without sliding, and session rows
update without moving into place. Repeat in Week, Month and 6 months, after a chart selection,
and with Reduce Motion. Verify Edit and Delete swipe actions after paging.
The earnings check covers this populated/empty round trip's titles, page IDs,
session counts and totals; it does not verify SwiftUI animation frames.

In Insights, edit each goal, tap between cards, tap a heatmap cell or picker,
and drag the keyboard down. Controls must still respond, and each edit must
commit once. Done stays below the focused field; opening the keyboard scrolls
that row into view. Also try switching fields, collapsing Edit goals, leaving
the tab, large text, and the Today > Set goals shortcut while scrolled down.
Repeat outside taps on Settings > Pay's two rates and the rate period sheet.
The goals check covers focus hit regions and the single-commit guard. The
session display check uses synthetic sources and verifies neutral labels,
notes, corrections, and unchanged source metadata after a Codable round trip.

`PARITY.md` compares the two apps: what is shared, what only one of them has,
and what differs on purpose.
