import Foundation

// `calendarRateDate` cihazin kendi saat dilimini kullanir, disaridan dilim
// verilemez. Bu yuzden ayni kontroller surecin TZ'si degistirilerek iki kez
// calistirilir: README'deki komut hem UTC+3 hem UTC-7 icin cagirir.
//
// Kontrol edilen sey su: yerel takvim gunu, kurun okundugu UTC anahtariyla ayni
// kalmali. Yerel gece yarisini duz cevirmek UTC'nin ilerisinde bir onceki gunun
// kurunu sorduruyordu.
@MainActor func key(for date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter.string(from: ExchangeRateStore.calendarRateDate(date))
}

var checks = 0
@MainActor func check(_ condition: Bool, _ name: String) { precondition(condition, name); checks += 1; print("ok: \(name)") }

@MainActor func local(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

let zone = TimeZone.current.identifier
print("timezone under test: \(zone)")

check(key(for: local(2026, 9, 12)) == "2026-09-12", "local midnight keeps its own calendar day")
check(key(for: local(2026, 9, 12, 23, 59)) == "2026-09-12", "the last minute of a local day stays on that day")
check(key(for: local(2026, 9, 12, 12)) == "2026-09-12", "local noon is unambiguous")
check(key(for: local(2026, 1, 1)) == "2026-01-01", "a new year's local midnight stays in the new year")
check(key(for: local(2025, 12, 31, 23, 59)) == "2025-12-31", "the last minute of a year stays in it")
check(key(for: local(2026, 3, 29)) == "2026-03-29", "a daylight saving transition day keeps its date")
check(key(for: local(2026, 2, 28)) == "2026-02-28", "end of February is unaffected")

// Ardisik gunler birbirine karismamali.
let days = (1...28).map { key(for: local(2026, 4, $0)) }
check(Set(days).count == 28, "28 consecutive local days map to 28 distinct rate keys")
check(days == days.sorted(), "rate keys stay in calendar order")

// Bir ay tek kurla cevrilir: 15'indeki kur. Ayin her gunu ayni anahtara gider.
@MainActor func monthKey(for date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter.string(from: ExchangeRateStore.monthRateDate(date))
}
check(monthKey(for: local(2026, 9, 1)) == "2026-09-15", "the first of a month uses the 15th")
check(monthKey(for: local(2026, 9, 15, 9)) == "2026-09-15", "the 15th uses itself")
check(monthKey(for: local(2026, 9, 30, 23, 59)) == "2026-09-15", "the last minute of a month stays in it")
check(monthKey(for: local(2026, 10, 1)) == "2026-10-15", "the next month's first minute moves on")
check(monthKey(for: local(2025, 12, 31, 23, 59)) == "2025-12-15", "the last minute of a year stays in December")
check(monthKey(for: local(2026, 2, 28)) == "2026-02-15", "February has a 15th")
check(Set((1...30).map { monthKey(for: local(2026, 4, $0)) }) == ["2026-04-15"], "every day of a month shares one rate key")

// Yalniz icinde is olan aylarin, gunu gecmis 15'leri istenir.
let keys = ExchangeRateStore.monthRateKeys(
    sessionDays: ["2026-09-03", "2026-09-28", "2026-10-15", "2026-12-02", "2026-12-20", "bad"], today: "2026-12-10")
check(keys == ["2026-09-15", "2026-10-15"], "one key per worked month, not for a 15th still ahead")
check(ExchangeRateStore.monthRateKeys(sessionDays: ["2026-12-02"], today: "2026-12-15").isEmpty, "the 15th itself waits for the day to end")
check(ExchangeRateStore.monthRateKeys(sessionDays: ["2026-12-02"], today: "2026-12-16") == ["2026-12-15"], "the 15th is asked for from the 16th")

// Gecmis'te gosterilen kur, 15'i bitene kadar "guncel kur" diye etiketlenir.
check(!ExchangeRateStore.monthRateIsSettled(local(2026, 12, 3), now: local(2026, 12, 10)), "a month is open before its 15th")
check(!ExchangeRateStore.monthRateIsSettled(local(2026, 12, 3), now: local(2026, 12, 15, 12)), "a month is open on its 15th")
check(ExchangeRateStore.monthRateIsSettled(local(2026, 12, 3), now: local(2026, 12, 16, 12)), "a month is settled from the 16th")
check(ExchangeRateStore.monthRateIsSettled(local(2026, 11, 30), now: local(2026, 12, 2)), "a past month is settled")

// 15'i gelmemis ayda en son bilinen kur gecerli; gecmis ay kendi kurunda kalir.
var monthLookup = HistoricalRateLookup(rates: ["2026-10-15": 40, "2026-11-13": 41, "2026-12-09": 43])
check(monthLookup.rate(on: "2026-10-15") == 40, "a past month reads its own 15th")
check(monthLookup.rate(on: "2026-11-15") == 41, "a weekend 15th reads the last rate before it")
check(monthLookup.rate(on: "2026-12-15") == 43, "before the 15th the running month reads the latest rate")

print("\(checks) rate-date checks passed in \(zone)")
