import SwiftUI

struct TimelineScreen: View {
    @Environment(Store.self) private var store
    @State private var tripID: String?
    /// A traveler id, "pets", or nil for everyone.
    @State private var who: String?
    @State private var showEarlier = false
    @State private var adding = false
    @State private var confirmSignOut = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    SyncNotice()
                    if let data = store.snapshot { content(data) } else if store.syncing {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color.page)
            .refreshable { await store.refresh() }
            .navigationTitle("Trip HQ")
            .navigationDestination(for: Segment.self) { SegmentScreen(id: $0.id) }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button("Sign out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) { confirmSignOut = true }
                    } label: { Label("More", systemImage: "ellipsis") }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Add booking", systemImage: "plus") { adding = true }.disabled(store.snapshot == nil)
                }
            }
            .sheet(isPresented: $adding) {
                if let data = store.snapshot {
                    SegmentForm(id: UUID().uuidString.lowercased(),
                                draft: SegmentDraft(trip: data.trip(tripID), travelers: data.travelers.map(\.id)))
                }
            }
            .confirmationDialog("Sign out?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Sign out", role: .destructive) { store.signOut() }
            } message: { Text("This also removes the offline copy from this phone.") }
        }
    }

    @ViewBuilder private func content(_ data: Snapshot) -> some View {
        if let trip = data.trip(tripID) {
            let rows = data.segments.filter { $0.tripId == trip.id && matches($0, data) }
            let earlier = rows.filter { $0.isOver() }
            // Only fold past bookings away while the trip still has something ahead.
            let fold = !earlier.isEmpty && rows.contains { $0.day != nil && !$0.isOver() }

            tripPicker(data, trip)
            ForEach(trip.milestones, id: \.self) { m in
                Headline(eyebrow: m.label, title: TripTime.dayHeading(m.date), detail: TripTime.relative(m.date, tz: m.timezone))
            }
            if let next = rows.first(where: { !$0.cancelled && ($0.startAt ?? .distantPast) >= .now }), let day = next.day {
                NavigationLink(value: next) {
                    Headline(eyebrow: "Up next", title: next.title, detail: TripTime.relative(day, tz: next.startTz))
                }.buttonStyle(.plain)
            }
            whoPicker(data)

            if rows.isEmpty {
                ContentUnavailableView("Nothing booked for \(trip.name) yet", systemImage: "suitcase",
                                       description: Text("Tap + to add something, or forward a confirmation email and it will appear in Review."))
                    .padding(.top, 30)
            }
            if fold {
                Button { withAnimation { showEarlier.toggle() } } label: {
                    Label(showEarlier ? "Hide earlier" : "Show \(earlier.count) earlier", systemImage: showEarlier ? "chevron.up" : "chevron.down")
                        .font(.subheadline.weight(.medium)).foregroundStyle(Color.muted).frame(minHeight: 44)
                }
            }
            ForEach(sections(fold && !showEarlier ? rows.filter { !$0.isOver() } : rows)) { section in
                if let leg = section.newLeg.flatMap(data.leg) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(leg.label.uppercased()).font(.subheadline.bold()).tracking(0.5)
                        if leg.place != leg.label { Text(leg.place).font(.caption).foregroundStyle(Color.muted) }
                    }.padding(.top, 16)
                }
                HStack {
                    Text(section.day.map(TripTime.dayHeading) ?? "No date yet")
                    if section.isToday { Text("Today").fontWeight(.semibold).foregroundStyle(Color(hex: 0xC2410C)) }
                }
                .font(.subheadline.weight(.medium)).foregroundStyle(Color.muted).padding(.top, 8)
                ForEach(section.rows) { row in
                    NavigationLink(value: row) { SegmentCard(segment: row, data: data) }.buttonStyle(.plain)
                }
            }
        }
    }

    private func matches(_ s: Segment, _ data: Snapshot) -> Bool {
        switch who {
        case nil: true
        case "pets": s.travelers.contains { id in data.pets.contains { $0.id == id } }
        case let id?: s.travelers.isEmpty || s.travelers.contains(id)
        }
    }

    private struct DaySection: Identifiable {
        var id: String { day ?? "none" }
        let day: String?
        var rows: [Segment]
        /// Set only when the trip moves on to a different leg.
        var newLeg: String?
        var isToday: Bool { rows.first.map { $0.day == TripTime.day(.now, $0.startTz) } ?? false }
    }

    private func sections(_ rows: [Segment]) -> [DaySection] {
        let groups = Dictionary(grouping: rows, by: \.day)
        let days = groups.keys.sorted { ($0 ?? "~") < ($1 ?? "~") }
        var previous: String?
        return days.map { day in
            let rows = groups[day]!
            let leg = rows[0].legId
            defer { previous = leg }
            return DaySection(day: day, rows: rows, newLeg: leg != previous && leg != "unscheduled" ? leg : nil)
        }
    }

    private func tripPicker(_ data: Snapshot, _ active: Trip) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(data.trips.reversed()) { trip in
                    Button { tripID = trip.id; showEarlier = false } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(trip.name).font(.subheadline.weight(.semibold))
                            Text(trip.id == data.currentTrip?.id ? "Current trip" : trip.summary)
                                .font(.caption).foregroundStyle(Color.muted)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .card(fill: trip.id == active.id ? .white : .clear, border: trip.id == active.id ? .ink : .edge)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(trip.id == active.id ? .isSelected : [])
                }
            }.padding(.horizontal, 16)
        }.padding(.horizontal, -16)
    }

    private func whoPicker(_ data: Snapshot) -> some View {
        let options: [(id: String?, label: String)] = [(nil, "Everyone")] + data.travelers.map { ($0.id, $0.name) } + [("pets", "🐕 Pets")]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options, id: \.label) { option in
                    let on = option.id == who
                    Button { who = option.id } label: {
                        Text(option.label).font(.subheadline)
                            .padding(.horizontal, 14).frame(minHeight: 44)
                            .foregroundStyle(on ? .white : Color.muted)
                            .background(on ? Color.ink : .white, in: .capsule)
                            .overlay(Capsule().strokeBorder(on ? Color.ink : .edge))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }.padding(.horizontal, 16)
        }.padding(.horizontal, -16).padding(.top, 6)
    }
}

private struct Headline: View {
    let eyebrow, title, detail: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Eyebrow(eyebrow)
            Text(title).fontWeight(.medium)
            Text(detail).font(.subheadline).foregroundStyle(Color.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(14).card()
    }
}

/// Says when the screen is showing the saved copy instead of live data.
struct SyncNotice: View {
    @Environment(Store.self) private var store
    var body: some View {
        if let problem = store.syncProblem {
            VStack(alignment: .leading, spacing: 4) {
                Label(problem, systemImage: "wifi.slash").fontWeight(.medium)
                if let date = store.updatedAt {
                    Text("Showing the copy saved \(date.formatted(.relative(presentation: .named))).")
                } else {
                    Text("Pull down to try again.")
                }
            }
            .font(.subheadline)
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
            .card(fill: Color(hex: 0xFFFBEB), border: Color(hex: 0xFDE68A))
        }
    }
}
