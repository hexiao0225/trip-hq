import SwiftUI
import UIKit

/// One booking, laid out for reading at a check-in desk.
struct SegmentScreen: View {
    let id: String
    @Environment(Store.self) private var store
    @State private var editing = false
    @State private var copied = false

    var body: some View {
        ScrollView {
            if let data = store.snapshot, let s = data.segment(id) {
                content(s, data)
            } else {
                ContentUnavailableView("This booking was deleted", systemImage: "trash")
            }
        }
        .background(Color.page)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if store.snapshot?.segment(id) != nil { Button("Edit") { editing = true } }
        }
        .sheet(isPresented: $editing) {
            if let s = store.snapshot?.segment(id) { SegmentForm(id: id, draft: SegmentDraft(s)) }
        }
    }

    private func content(_ s: Segment, _ data: Snapshot) -> some View {
        let kind = data.kind(s.kind), tint = Tint.of(s.kind)
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("\(kind.icon) \(kind.label)").font(.subheadline).foregroundStyle(Color.muted)
                    ForEach(data.everyone.filter { s.travelers.contains($0.id) }) { Badge(companion: $0) }
                }
                Text(s.title).font(.title2.bold())
                if let route = s.route { Text(route).foregroundStyle(Color.muted) }
                if s.status != "confirmed" {
                    Text(s.status.capitalized).font(.subheadline.weight(.semibold)).foregroundStyle(s.cancelled ? .red : .orange)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                if let start = s.startAt {
                    moment(kind.id == "hotel" ? "Check in" : "Starts", start, s.startTz, s.fromCity)
                    if let end = s.endAt {
                        Divider()
                        moment(kind.id == "hotel" ? "Check out" : "Ends", end, s.endZone, s.toCity ?? s.fromCity)
                    }
                    if let span = s.span(kind) { Text(span).font(.subheadline).foregroundStyle(Color.muted) }
                } else {
                    Text("No date set").foregroundStyle(Color.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(16).card(fill: tint.fill, border: tint.border)

            if let code = s.confirmation?.nonBlank {
                Button {
                    UIPasteboard.general.string = code
                    copied = true
                    Task { try? await Task.sleep(for: .seconds(2)); copied = false }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Eyebrow("Confirmation")
                            Text(code).font(.title3.monospaced().weight(.semibold))
                        }
                        Spacer()
                        Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .font(.subheadline).foregroundStyle(Color.muted)
                    }.padding(16).card()
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.success, trigger: copied) { _, now in now }
            }

            if let url = s.mapsURL {
                Link(destination: url) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            if let address = s.address?.nonBlank { Text(address).multilineTextAlignment(.leading) }
                            Text("Open in Maps").font(.subheadline).foregroundStyle(Color.muted)
                        }
                        Spacer()
                        Image(systemName: "mappin.and.ellipse")
                    }.padding(16).card()
                }
            }

            let facts = facts(s)
            if !facts.isEmpty {
                VStack(spacing: 12) {
                    ForEach(facts, id: \.0) { label, value in
                        LabeledContent { Text(value).foregroundStyle(Color.ink).textSelection(.enabled) } label: { Text(label).foregroundStyle(Color.muted) }
                    }
                }.padding(16).card()
            }
            if let notes = s.notes?.nonBlank {
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow("Notes")
                    Text(notes).textSelection(.enabled)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(16).card()
            }
            if let url = s.webURL {
                Link(destination: url) {
                    Label(url.host() ?? "Open link", systemImage: "link").frame(maxWidth: .infinity, alignment: .leading).padding(16).card()
                }
            }
        }
        .padding(16)
    }

    private func facts(_ s: Segment) -> [(String, String)] {
        var rows: [(String, String)] = []
        if let vendor = s.vendor?.nonBlank { rows.append(("Provider", vendor)) }
        if let cost = s.costAmount?.nonBlank { rows.append(("Cost", "\(cost) \(s.costCurrency ?? "")")) }
        return rows + s.details.sorted { $0.key < $1.key }.filter { $0.key != "Provider" && $0.key != "Cost" }.map { ($0.key, $0.value) }
    }

    private func moment(_ label: String, _ date: Date, _ tz: String, _ city: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Eyebrow(label)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(TripTime.clock(date, tz)).font(.title.weight(.semibold).monospacedDigit())
                Text(city?.nonBlank ?? TripTime.city(tz)).foregroundStyle(Color.muted)
            }
            Text(TripTime.dayHeading(TripTime.day(date, tz))).font(.subheadline)
        }
    }
}
