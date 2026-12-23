import Foundation

/// A request to the local endpoint agents and the `difform` command use.
public struct HTTPRequest {
    public var method: String
    public var path: String
    public var headers: [String: String]
    public var body: Data

    /// Parses a complete request, or returns nil while more bytes are needed.
    public init?(_ data: Data) {
        guard let range = data.range(of: Data("\r\n\r\n".utf8)) else { return nil }
        guard let head = String(data: data[data.startIndex..<range.lowerBound], encoding: .utf8) else { return nil }
        var lines = head.components(separatedBy: "\r\n")
        let first = lines.removeFirst().split(separator: " ")
        guard first.count >= 2 else { return nil }
        method = String(first[0])
        path = String(first[1])
        var headers: [String: String] = [:]
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else { continue }
            headers[line[..<colon].lowercased()] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
        self.headers = headers
        // A length below zero, which only a broken client sends, is a request with no body.
        let length = max(0, Int(headers["content-length"] ?? "0") ?? 0)
        let bodyStart = range.upperBound
        guard data.count - (bodyStart - data.startIndex) >= length else { return nil }
        body = data[bodyStart..<(bodyStart + length)]
    }
}
