import SwiftUI

struct SegmentForm: View {
    let id: String
    @State var draft: SegmentDraft
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var original: SegmentDraft?
    @State private var problem: String?
    @State private var busy = false
    @State private var confirmDelete = false
    @State private var confirmDiscard = false

    var body: some View {
        NavigationStack {
            if let data = store.snapshot { form(data) }
        }
        .interactiveDismissDisabled(busy || (original != nil && draft != original))
        .onAppear { if original == nil { original = draft } }
    }

    private func form(_ data: Snapshot) -> some View {
        let kind = data.kind(draft.kind)
        return Form {
            Section {
                Picker("Type", selection: $draft.kind) {
                    ForEach(data.kinds) { Text("\($0.icon) \($0.label)").tag($0.id) }
                }
                TextField("Title", text: $draft.title, prompt: Text(kind.id == "flight" ? "Title, e.g. UA 888 SFO → PEK" : "Title"))
            }
            if kind.fromLabel != nil || hasRoute {
                Section("Route") {
                    TextField(kind.fromLabel ?? "From", text: $draft.fromLabel)
                    TextField("From city", text: $draft.fromCity)
                    TextField(kind.toLabel ?? "To", text: $draft.toLabel)
                    TextField("To city", text: $draft.toCity)
                }
            }
            Section {
                LocalTimeField(label: kind.id == "hotel" ? "Check in" : "Starts", value: $draft.startLocal, zone: draft.startTz)
                zonePicker("Timezone", $draft.startTz, data)
            }
            Section {
                LocalTimeField(label: kind.id == "hotel" ? "Check out" : "Ends", value: $draft.endLocal, zone: draft.endTz ?? draft.startTz, fallback: draft.startLocal)
                if draft.endLocal != nil {
                    Picker("Timezone", selection: $draft.endTz) {
                        Text("Same as start").tag(String?.none)
                        ForEach(zones(data), id: \.self) { Text(TripTime.city($0)).tag(String?.some($0)) }
                    }
                }
            } footer: { Text("Enter times as the local time of that place.") }
            Section("Who") {
                ForEach(data.everyone) { person in
                    Toggle(data.pets.contains(person) ? "🐕 \(person.name)" : person.name, isOn: included(person.id))
                }
            }
            Section("Details") {
                TextField("Address", text: $draft.address, axis: .vertical)
                TextField("Provider", text: $draft.vendor)
                TextField("Confirmation code", text: $draft.confirmation).autocorrectionDisabled()
                HStack {
                    TextField("Cost", text: $draft.costAmount).keyboardType(.decimalPad)
                    TextField("Currency", text: $draft.costCurrency)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled().frame(width: 90)
                }
                TextField("Link", text: $draft.link).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("Notes", text: $draft.notes, axis: .vertical)
            }
            Section {
                Picker("Part of trip", selection: $draft.leg) {
                    Text("Work it out from the date").tag("")
                    ForEach(data.trips.reversed()) { trip in
                        ForEach(trip.legIds.compactMap(data.leg)) { leg in
                            Text(leg.label == trip.name ? leg.label : "\(trip.name): \(leg.label)").tag(leg.id)
                        }
                    }
                }
                Picker("Status", selection: $draft.status) {
                    Text("Confirmed").tag("confirmed")
                    Text("Waiting in Review").tag("pending")
                    Text("Cancelled").tag("cancelled")
                }
            }
            if !draft.isNew {
                Button("Delete booking", role: .destructive) { confirmDelete = true }
                    .confirmationDialog("Delete this booking?", isPresented: $confirmDelete, titleVisibility: .visible) {
                        Button("Delete", role: .destructive) { run { try await store.delete(id) } }
                    } message: { Text("It will be removed for both of you.") }
            }
        }
        .pickerStyle(.menu)
        .scrollDismissesKeyboard(.interactively)
        .disabled(busy)
        .navigationTitle(draft.isNew ? "Add booking" : "Edit booking")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { if draft == original { dismiss() } else { confirmDiscard = true } }.disabled(busy)
                    .confirmationDialog("Discard your changes?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                        Button("Discard changes", role: .destructive) { dismiss() }
                    }
            }
            ToolbarItem(placement: .confirmationAction) {
                if busy { ProgressView() } else {
                    Button("Save") { run { try await store.save(draft, id: id) } }.disabled(draft.title.nonBlank == nil)
                }
            }
        }
        .problemAlert($problem)
    }

    private var hasRoute: Bool { !(draft.fromLabel + draft.toLabel + draft.fromCity + draft.toCity).isEmpty }

    private func run(_ work: @escaping () async throws -> Void) {
        busy = true
        Task {
            do { try await work(); dismiss() } catch { problem = Store.describe(error) }
            busy = false
        }
    }

    private func included(_ id: String) -> Binding<Bool> {
        Binding { draft.travelers.contains(id) } set: { on in
            draft.travelers.removeAll { $0 == id }
            if on { draft.travelers.append(id) }
        }
    }

    /// The usual zones, plus whatever this booking already uses (an email can name any zone).
    private func zones(_ data: Snapshot) -> [String] {
        data.timezones + Set([draft.startTz, draft.endTz ?? draft.startTz]).subtracting(data.timezones).sorted()
    }

    private func zonePicker(_ label: String, _ value: Binding<String>, _ data: Snapshot) -> some View {
        Picker(label, selection: value) { ForEach(zones(data), id: \.self) { Text(TripTime.city($0)).tag($0) } }
    }
}

/// Edits a wall-clock time. It is held as if in GMT so changing the timezone never shifts the digits.
private struct LocalTimeField: View {
    let label: String
    @Binding var value: String?
    /// Decides which day "today" is: it can already be tomorrow there.
    let zone: String
    var fallback: String?
    private static let pattern = "yyyy-MM-dd'T'HH:mm"

    var body: some View {
        if value != nil {
            DatePicker(label, selection: Binding {
                value.flatMap { TripTime.parse($0, Self.pattern, .gmt) } ?? .now
            } set: { value = TripTime.format($0, Self.pattern, .gmt) })
                .environment(\.timeZone, .gmt)
                .environment(\.locale, Locale(identifier: "en_GB"))
            Button("Clear time", role: .destructive) { value = nil }.font(.subheadline)
        } else {
            Button("Add \(label == "Starts" ? "start" : label == "Ends" ? "end" : label.lowercased()) time") {
                value = fallback ?? TripTime.format(.now, "yyyy-MM-dd'T'12:00", TripTime.zone(zone))
            }
        }
    }
}

extension View {
    func problemAlert(_ problem: Binding<String?>) -> some View {
        alert("That didn't work", isPresented: Binding { problem.wrappedValue != nil } set: { if !$0 { problem.wrappedValue = nil } }) {
            Button("OK") {}
        } message: { Text(problem.wrappedValue ?? "") }
    }
}
