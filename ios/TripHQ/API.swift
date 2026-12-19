import Foundation

struct APIError: LocalizedError {
    var message: String
    var status: Int?
    var errorDescription: String? { message }
}

struct API {
    static let base: URL = {
        #if DEBUG
        if let override = ProcessInfo.processInfo.environment["TRIPHQ_BASE_URL"], let url = URL(string: override) { return url }
        #endif
        return URL(string: "https://trip-hq-mu.vercel.app")!
    }()

    /// Ephemeral: bookings are only ever stored in the app's own protected file.
    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 60
        return URLSession(configuration: c)
    }()

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            let style = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
            if let date = (try? style.parse(text)) ?? (try? Date.ISO8601FormatStyle().parse(text)) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad date \(text)"))
        }
        return d
    }()

    static func send(_ method: String, _ path: String, token: String? = nil, body: (any Encodable)? = nil) async throws -> Data {
        var request = URLRequest(url: base.appending(path: "api/app/\(path)"))
        request.httpMethod = method
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let message = (try? JSONDecoder().decode([String: String].self, from: data))?["error"]
            throw APIError(message: message ?? "The server had a problem. Try again in a moment.", status: status)
        }
        return data
    }
}
