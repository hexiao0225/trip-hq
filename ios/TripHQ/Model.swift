import Foundation

/// One response from the server: everything the app shows. Also what is kept on the phone for offline use.
struct Snapshot: Codable {
    var trips: [Trip]
    var legs: [Leg]
    var travelers: [Companion]
    var pets: [Companion]
    var kinds: [Kind]
    var timezones: [String]
    var segments: [Segment]
    var pending: [Segment]
    var emails: [Email]

    var currentTrip: Trip? { trips.last }
    var everyone: [Companion] { travelers + pets }
    func kind(_ id: String) -> Kind { kinds.first { $0.id == id } ?? Kind.note }
    func trip(_ id: String?) -> Trip? { trips.first { $0.id == id } ?? currentTrip }
    func leg(_ id: String) -> Leg? { legs.first { $0.id == id } }
    func segment(_ id: String) -> Segment? { (segments + pending).first { $0.id == id } }
}

struct Trip: Codable, Identifiable, Hashable {
    let id, name, summary, timezone, currency: String
    let milestones: [Milestone]
    let legIds: [String]
}

struct Milestone: Codable, Hashable {
    let label, date, timezone: String
}

struct Leg: Codable, Identifiable, Hashable {
    let id, label, place: String
}

struct Companion: Codable, Identifiable, Hashable {
    let id, name, initial: String
}

struct Kind: Codable, Identifiable, Hashable {
    let id, label, icon: String
    /// Spans days (a stay) instead of hours (a flight).
    let ranged: Bool
    let fromLabel, toLabel: String?

    static let note = Kind(id: "note", label: "Note", icon: "📝", ranged: false, fromLabel: nil, toLabel: nil)
}

struct Email: Codable, Identifiable, Hashable {
    let id: String
    let subject, fromAddress: String?
    let receivedAt: Date
    let parseStatus: String
    let parseError: String?
}

struct Segment: Codable, Identifiable, Hashable {
    let id, kind, title: String
    let vendor, confirmation: String?
    let startAt: Date?
    let startTz: String
    let startLocal: String?
    let endAt: Date?
    let endTz, endLocal: String?
    let fromLabel, toLabel, fromCity, toCity, address: String?
    let travelers: [String]
    let leg: String?
    let status: String
    let costAmount, costCurrency, notes, link: String?
    let source: String
    let details: [String: String]
    /// Worked out by the server, so the app and the website always group alike.
    let tripId, legId: String
    /// YYYY-MM-DD in the booking's own timezone; nil when undated.
    let day: String?

    var cancelled: Bool { status == "cancelled" }

    /// "San Francisco (SFO) → Beijing (PEK)", or whichever end is known.
    var route: String? {
        let ends = [Self.endpoint(fromCity, fromLabel), Self.endpoint(toCity, toLabel)].compactMap { $0 }
        return ends.isEmpty ? nil : ends.joined(separator: " → ")
    }

    private static func endpoint(_ city: String?, _ label: String?) -> String? {
        guard let city = city?.nonBlank else { return label?.nonBlank }
        guard let label = label?.nonBlank else { return city }
        return label.localizedCaseInsensitiveContains(city) ? label : "\(city) (\(label))"
    }

    /// A street address, else the destination, else the origin.
    private var mapsQuery: String? {
        func place(_ parts: String?...) -> String? { parts.compactMap { $0?.nonBlank }.joined(separator: ", ").nonBlank }
        return address?.nonBlank ?? place(toLabel, toCity) ?? place(fromLabel, fromCity)
    }

    /// Apple Maps, because Google Maps doesn't load in mainland China.
    var mapsURL: URL? {
        guard let query = mapsQuery else { return nil }
        var parts = URLComponents(string: "https://maps.apple.com/")!
        parts.queryItems = [URLQueryItem(name: "q", value: query)]
        return parts.url
    }

    var webURL: URL? {
        guard let link, let url = URL(string: link), ["http", "https"].contains(url.scheme?.lowercased()) else { return nil }
        return url
    }
}

extension String {
    var nonBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// What the add/edit form sends.
struct SegmentDraft: Encodable, Equatable {
    var isNew = true
    var kind = "flight"
    var title = ""
    var vendor = "", confirmation = ""
    var startLocal: String?
    var startTz = "UTC"
    var endLocal: String?
    var endTz: String?
    var fromLabel = "", toLabel = "", fromCity = "", toCity = "", address = ""
    var travelers: [String] = []
    var leg = ""
    var status = "confirmed"
    var costAmount = "", costCurrency = ""
    var notes = "", link = ""

    init(trip: Trip?, travelers: [String]) {
        startTz = trip?.timezone ?? "UTC"
        costCurrency = trip?.currency ?? ""
        self.travelers = travelers
    }

    init(_ s: Segment) {
        isNew = false
        kind = s.kind; title = s.title
        vendor = s.vendor ?? ""; confirmation = s.confirmation ?? ""
        startLocal = s.startLocal; startTz = s.startTz
        endLocal = s.endLocal; endTz = s.endTz
        fromLabel = s.fromLabel ?? ""; toLabel = s.toLabel ?? ""
        fromCity = s.fromCity ?? ""; toCity = s.toCity ?? ""
        address = s.address ?? ""
        travelers = s.travelers; leg = s.leg ?? ""; status = s.status
        costAmount = s.costAmount ?? ""; costCurrency = s.costCurrency ?? ""
        notes = s.notes ?? ""; link = s.link ?? ""
    }
}
