import Foundation

/// Every time is shown in the timezone where it happens, never the phone's own. Mirrors src/lib/time.ts.
enum TripTime {
    static func zone(_ id: String) -> TimeZone { TimeZone(identifier: id) ?? .gmt }

    static func format(_ date: Date, _ pattern: String, _ tz: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = tz
        f.dateFormat = pattern
        return f.string(from: date)
    }

    static func parse(_ text: String, _ pattern: String, _ tz: TimeZone) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = tz
        f.dateFormat = pattern
        return f.date(from: text)
    }

    /// "Tue 15 Sep"
    static func shortDate(_ date: Date, _ tz: String) -> String { format(date, "EEE d MMM", zone(tz)) }
    /// "14:35"
    static func clock(_ date: Date, _ tz: String) -> String { format(date, "HH:mm", zone(tz)) }

    /// "Los Angeles" for America/Los_Angeles.
    static func city(_ tz: String) -> String {
        (tz.split(separator: "/").last.map(String.init) ?? tz).replacingOccurrences(of: "_", with: " ")
    }

    static func clockWithCity(_ date: Date, _ tz: String, _ name: String?) -> String {
        "\(clock(date, tz)) \(name?.nonBlank ?? city(tz))"
    }

    /// "Tuesday, 15 September 2026"
    static func dayHeading(_ day: String) -> String {
        parse(day, "yyyy-MM-dd", .gmt).map { format($0, "EEEE, d MMMM yyyy", .gmt) } ?? "No date yet"
    }

    static func day(_ date: Date, _ tz: String) -> String { format(date, "yyyy-MM-dd", zone(tz)) }

    /// Calendar days between two YYYY-MM-DD days.
    static func days(from a: String, to b: String) -> Int {
        guard let x = parse(a, "yyyy-MM-dd", .gmt), let y = parse(b, "yyyy-MM-dd", .gmt) else { return 0 }
        return Int((y.timeIntervalSince(x) / 86400).rounded())
    }

    /// "in 4 days", "today", "3 days ago"
    static func relative(_ day: String, tz: String, now: Date = .now) -> String {
        switch days(from: self.day(now, tz), to: day) {
        case 0: "today"
        case 1: "tomorrow"
        case -1: "yesterday"
        case let n where n > 0: "in \(n) days"
        case let n: "\(-n) days ago"
        }
    }

    static func duration(_ start: Date, _ end: Date) -> String? {
        let minutes = Int((end.timeIntervalSince(start) / 60).rounded())
        guard minutes > 0 else { return nil }
        let (h, m) = (minutes / 60, minutes % 60)
        return h == 0 ? "\(m)m" : m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }
}

extension Segment {
    var endZone: String { endTz ?? startTz }

    /// False for a two-hour activity, which should show its end time and not a date.
    private var spansDays: Bool {
        guard let startAt, let endAt else { return false }
        return TripTime.day(startAt, startTz) != TripTime.day(endAt, endZone)
    }

    /// The one-line "when", worded to suit the kind of booking.
    func timing(_ kind: Kind) -> String {
        guard let startAt else { return "No date set" }
        let start = TripTime.clockWithCity(startAt, startTz, fromCity)
        guard let endAt else { return start }
        if kind.ranged, spansDays {
            let line = "\(start) → \(TripTime.shortDate(endAt, endZone))"
            return span(kind).map { "\(line) · \($0)" } ?? line
        }
        var end = TripTime.clockWithCity(endAt, endZone, toCity ?? fromCity)
        if TripTime.day(startAt, startTz) != TripTime.day(endAt, endZone) {
            end = "\(TripTime.shortDate(endAt, endZone)), \(end)"
        }
        return "\(start) → \(end)" + (span(kind).map { " · \($0)" } ?? "")
    }

    /// "5 nights", "3 days" or "11h 40m".
    func span(_ kind: Kind) -> String? {
        guard let startAt, let endAt else { return nil }
        guard kind.ranged, spansDays else { return TripTime.duration(startAt, endAt) }
        let n = TripTime.days(from: TripTime.day(startAt, startTz), to: TripTime.day(endAt, startTz))
        let unit = kind.id == "hotel" ? "night" : "day"
        return n > 0 ? "\(n) \(unit)\(n == 1 ? "" : "s")" : nil
    }

    /// Finished on an earlier calendar day. A stay in progress is not over.
    func isOver(now: Date = .now) -> Bool {
        guard let last = endAt ?? startAt else { return false }
        let tz = endAt == nil ? startTz : endZone
        return TripTime.day(last, tz) < TripTime.day(now, tz)
    }
}
