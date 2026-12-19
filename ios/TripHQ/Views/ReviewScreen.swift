import SwiftUI

struct ReviewScreen: View {
    @Environment(Store.self) private var store
    @State private var busyID: String?
    @State private var discarding: Segment?
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    SyncNotice()
                    if let data = store.snapshot {
                        if data.pending.isEmpty {
                            ContentUnavailableView("Nothing waiting", systemImage: "tray",
                                                   description: Text("Forward a confirmation email to your trip address and it will show up here."))
                        }
                        ForEach(data.pending) { pending($0, data) }
                        if !data.emails.isEmpty {
                            Text("Recent emails").font(.headline).padding(.top, 20)
                            ForEach(data.emails) { email in
                                NavigationLink(value: email) { row(email) }.buttonStyle(.plain)
                            }
                        }
                    }
                }.padding(16)
            }
            .background(Color.page)
            .refreshable { await store.refresh() }
            .navigationTitle("Review")
            .navigationDestination(for: Segment.self) { SegmentScreen(id: $0.id) }
            .navigationDestination(for: Email.self) { EmailScreen(email: $0) }
            .confirmationDialog("Discard this booking?", isPresented: Binding { discarding != nil } set: { if !$0 { discarding = nil } },
                                titleVisibility: .visible, presenting: discarding) { s in
                Button("Discard", role: .destructive) { run(s.id) { try await store.delete(s.id) } }
            } message: { Text($0.title) }
            .problemAlert($problem)
        }
    }

    private func pending(_ s: Segment, _ data: Snapshot) -> some View {
        VStack(spacing: 10) {
            NavigationLink(value: s) { SegmentCard(segment: s, data: data) }.buttonStyle(.plain)
            HStack(spacing: 10) {
                Button { run(s.id) { try await store.accept(s.id) } } label: {
                    Text("Add to trip").fontWeight(.semibold).frame(maxWidth: .infinity, minHeight: 46)
                        .foregroundStyle(.white).background(Color.ink, in: .rect(cornerRadius: 12))
                }
                Button { discarding = s } label: {
                    Text("Discard").frame(maxWidth: .infinity, minHeight: 46).foregroundStyle(Color(hex: 0xB91C1C)).card()
                }
            }
            .buttonStyle(.plain)
            .opacity(busyID == s.id ? 0.4 : 1)
            .disabled(busyID != nil)
        }
        .padding(8)
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color(hex: 0xD6D3D1), style: StrokeStyle(dash: [5])))
    }

    private func row(_ email: Email) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(email.subject?.nonBlank ?? "(no subject)").lineLimit(2)
            Text("\(email.statusLabel) · \(email.receivedAt.formatted(date: .abbreviated, time: .omitted))")
                .font(.footnote).foregroundStyle(email.parseStatus == "failed" ? .red : Color.muted)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading).padding(14).card().contentShape(.rect)
    }

    private func run(_ id: String, _ work: @escaping () async throws -> Void) {
        busyID = id
        Task {
            do { try await work() } catch { problem = Store.describe(error) }
            busyID = nil
        }
    }
}

extension Email {
    var statusLabel: String {
        switch parseStatus {
        case "parsed": "Read"
        case "pending": "Being read"
        case "failed": "Couldn't be read"
        case "ignored": "No booking found"
        default: parseStatus.capitalized
        }
    }
}

struct EmailScreen: View {
    let email: Email
    @Environment(Store.self) private var store
    @State private var text: String?
    @State private var busy = false
    @State private var problem: String?

    var body: some View {
        let live = store.snapshot?.emails.first { $0.id == email.id } ?? email
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(live.subject?.nonBlank ?? "(no subject)").font(.title3.bold())
                Text("\(live.statusLabel) · \(live.fromAddress ?? "unknown sender")").font(.subheadline).foregroundStyle(Color.muted)
                if let note = live.parseError?.nonBlank { Text(note).font(.subheadline) }
                Button {
                    busy = true
                    Task {
                        do { try await store.reparse(email.id) } catch { problem = Store.describe(error) }
                        busy = false
                    }
                } label: {
                    Group { if busy { ProgressView() } else { Text("Read it again") } }.frame(maxWidth: .infinity, minHeight: 46).card()
                }.buttonStyle(.plain).disabled(busy)
                Text("Reading it again replaces any bookings that came from this email, including your edits to them.")
                    .font(.footnote).foregroundStyle(Color.muted)
                Divider()
                if let text { Text(text).font(.footnote).textSelection(.enabled) } else { ProgressView().frame(maxWidth: .infinity) }
            }.padding(16)
        }
        .background(Color.page)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            do { text = try await store.emailBody(email.id) } catch { text = "The original email needs a connection. \(Store.describe(error))" }
        }
        .problemAlert($problem)
    }
}
