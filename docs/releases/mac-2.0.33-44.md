# Mac 2.0.33 (44): month rates shown in History

Source: `erdmncdr/clockin-ios` main at `c824fea`. Published to `erdmncdr/clockin-macos`.
Notes: `docs/release-notes-mac-2.0.33.md`.

- The owner could not see which rate a past month was converted at. History converted
  each month at its rate on the 15th since 2.0.31 but never showed that rate, and the note
  under the chart still described the old per-day conversion.
- `Clockin/Views/Earnings/MonthRatesView.swift` replaces that note while TRY is selected.
  One month on the page: the rate and its day, or "Latest rate" while the month's 15th is
  not over (`ExchangeRateStore.monthRateIsSettled`). Several months: one chip per month,
  the latest six with a button for the rest. `EarningsMonthBar.rate` carries the month's
  rate; rates show two to four decimals so the multiplication can be redone by hand.
- Shared view, so the iPhone gets it at its next build.
- Built with Xcode 27.3 (27C47).

Verification: raterange 26 (Europe/Istanbul and America/Los_Angeles, four new checks for
the settled rule), earnings 287, historytry 87, maclayout 38, macpolish 33, crashaudit 206;
Mac and iOS Debug builds; build.sh 2.0.33 44; notarize.sh (accepted, stapled); package.sh;
publish.sh --yes; live appcast 2.0.33 (44); website zip = release zip (18781550 bytes),
dmg 19775632 bytes. Seen in the Debug app on sample data, in Turkish on Carbon: Month
("1 USD = 51,241 TRY", 15 December; 3,383.33 USD shown as ₺173,365.38), 6 months and All
(October 49,406, November 50,34, December 51,241).

Not seen: the iPhone layout beyond its build; a page with more than six months and its
button; a month still before its 15th; a month without a rate; other themes; a Sparkle
update from an installed 2.0.32.
