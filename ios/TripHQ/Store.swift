import Foundation
import Observation

/// The app's state: the latest snapshot, also saved on the phone so the trip opens with no signal.
@MainActor @Observable
final class Store {
    private(set) var snapshot: Snapshot?
    private(set) var updatedAt: Date?
    private(set) var signedIn: Bool
    private(set) var syncing = false
    /// Why the last refresh failed, or nil when what's on screen is current.
    private(set) var syncProblem: String?

    private var token: String? { didSet { if token != oldValue { Keychain.token = token } } }
    /// Counts applied changes, so a slow refresh can't overwrite a newer save.
    private var revision = 0
    private let file = URL.applicationSupportDirectory.appending(path: "trip.json")

    init() {
        let saved = Keychain.token
        signedIn = saved != nil
        token = saved
        guard signedIn, let data = try? Data(contentsOf: file),
              let saved = try? API.decoder.decode(Snapshot.self, from: data) else { return }
        snapshot = saved
        updatedAt = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }

    func signIn(answer: String) async throws {
        let data = try await API.send("POST", "login", body: ["answer": answer])
        token = try JSONDecoder().decode(TokenOnly.self, from: data).token
        signedIn = true
        await refresh()
    }

    func signOut() {
        revision += 1
        token = nil
        signedIn = false
        snapshot = nil
        updatedAt = nil
        syncProblem = nil
        try? FileManager.default.removeItem(at: file)
    }

    func refresh() async {
        guard signedIn, !syncing else { return }
        syncing = true
        defer { syncing = false }
        let started = revision
        do {
            let data = try await call("GET", "sync")
            if revision == started { try apply(data) }
        } catch {
            if !Self.isCancellation(error) { syncProblem = Self.describe(error) }
        }
    }

    func save(_ draft: SegmentDraft, id: String) async throws { try await change("PUT", "segments/\(id)", body: draft) }
    func accept(_ id: String) async throws { try await change("POST", "segments/\(id)") }
    func delete(_ id: String) async throws { try await change("DELETE", "segments/\(id)") }
    func reparse(_ emailID: String) async throws { try await change("POST", "emails/\(emailID)") }

    func emailBody(_ id: String) async throws -> String {
        struct Body: Decodable { let body: String }
        return try JSONDecoder().decode(Body.self, from: await call("GET", "emails/\(id)")).body
    }

    // MARK: -

    private struct TokenOnly: Decodable { let token: String }

    private func change(_ method: String, _ path: String, body: (any Encodable)? = nil) async throws {
        do {
            let data = try await call(method, path, body: body)
            guard signedIn else { return }
            revision += 1
            try apply(data)
        } catch {
            throw APIError(message: Self.describe(error))
        }
    }

    private func call(_ method: String, _ path: String, body: (any Encodable)? = nil) async throws -> Data {
        do {
            return try await API.send(method, path, token: token, body: body)
        } catch let error as APIError where error.status == 401 {
            // The saved trip stays on the phone; signing in again picks it back up.
            token = nil
            signedIn = false
            throw error
        }
    }

    private func apply(_ data: Data) throws {
        snapshot = try API.decoder.decode(Snapshot.self, from: data)
        token = try JSONDecoder().decode(TokenOnly.self, from: data).token
        updatedAt = .now
        syncProblem = nil
        persist(data)
    }

    private func persist(_ data: Data) {
        // Drop the token: it belongs in the Keychain only.
        guard var object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        object["token"] = nil
        guard let clean = try? JSONSerialization.data(withJSONObject: object) else { return }
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? clean.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled
    }

    static func describe(_ error: Error) -> String {
        switch error {
        case let error as APIError: error.message
        case let error as URLError where error.code == .notConnectedToInternet: "You're offline."
        case is URLError: "Can't reach Trip HQ right now."
        case is DecodingError: "Trip HQ has changed. Update the app in TestFlight."
        default: "Something went wrong. Try again."
        }
    }
}
