# Mac 2.0.32 (43): sheets, menu bar panel, desk mode, badges and companion polish

Source: `erdmncdr/clockin-ios` main at `1246054`. Published to `erdmncdr/clockin-macos`.
Notes: `docs/release-notes-mac-2.0.32.md`.

- Three wording fixes (`2ba7584`): the Mac Notifications page asks for permission once
  (`Clockin/Audio/NotificationPermissionSection.swift`; the two sections take
  `showsPermissionRow: false`), the Data footer says the data is synced with iCloud when
  sync is on, and Turkish uses "Görsel" for pictures throughout.
- Sheets, menu bar panel, desk mode (subagent, Opus 5.6, branch `polish/sheets`, merged as
  `7c37989`): session summary, end time, new entry, edit entry and manual start fit their
  content; Delete in Edit entry is red; timecard import shows errors first, old and new
  times side by side and a single Done; the menu bar panel keeps one height in every state
  with the daily goal text above its bar; pinned timer layouts aligned; Desk Mode uses the
  app's button styles with a solid red clock out. `macSheetFrame` resets the page's
  scroll-bar margin that leaked into sheets. Fixtures `--open-sheet`, `--import-phase`,
  `--pinned-window`, `--desk-window`, `--panel-discard`.
- Progress, badges, companion (subagent, Fable 5.2, branch `polish/progress`, merged as
  `db5a155`): Level & XP and Companion as cards on Badges; room editor on the Mac puts the
  room beside a control column and localizes item names; Companion sheet rows in cards with
  the category picker on one row; in-card titles aligned (`SectionTitle.inCard()`, Mac
  only); rank gallery tile no longer overflows; Tone is disabled while nudges are off;
  heatmap's first week clears the edge fade. `macSheetScrollMargins()` keeps a leading
  margin only while a sheet scrolls. Fixtures `--badges-sheet`, `--badges-level`,
  `--badge-tier`, `--badge-detail`, `--companion-category`, `--companion-preview`,
  `--room-editor`, `--companion-bottom`.
- Reaches the iPhone at its next build: "No note" in Turkish, bold companion card label,
  disabled Tone picker, localized room item names, the Data footer and "Görsel" wording.
- Built with Xcode 27.3 (27C47).

Verification: on the merged tree, Mac and iOS Debug builds; maclayout 38, macpolish 33,
crashaudit 206, rollingtext 136 with its iOS renderer check, fontchoice 145,
iphonefollowsmac 24; string catalog parses. build.sh 2.0.32 43; notarize.sh (accepted,
stapled; the first attempts failed with "No Keychain password item found" because the
Mac's screen was locked, and passed unchanged once it was unlocked); package.sh;
publish.sh --yes; live appcast 2.0.32 (43); website zip = release zip (18765342 bytes),
dmg 19758825 bytes. Seen in the Debug app on sample data, in Turkish on Carbon: Badges,
Companion sheet, room editor, session summary, Notifications and Data settings, both share
sheets; from the subagents' captures: edit entry, import review, menu bar panel, Desk Mode
and the six other themes.

Not seen: anything on an iPhone beyond its build; hover, press and click states; the real
menu bar popover and full-screen Desk Mode; macOS 14 and 15 at run time; a Sparkle update
from an installed 2.0.31.

Left open: sheet title and button strips stay system grey; a four-week heatmap leaves
empty space on its right; Goals has a page title while Reports and Badges do not.
