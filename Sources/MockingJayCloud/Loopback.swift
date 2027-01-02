import Foundation

public enum LoopbackError: Error, Sendable, Equatable {
    case notLoopback
}

/// An address that is proven to stay on this Mac. It is rebuilt from validated parts, so
/// nothing else in the original string can influence where a request goes.
public struct LoopbackAddress: Sendable, Equatable {
    public let url: URL

    public init(_ string: String) throws {
        guard let parts = URLComponents(string: string),
              parts.scheme?.lowercased() == "http",
              parts.user == nil, parts.password == nil,
              parts.query == nil, parts.fragment == nil,
              parts.path.isEmpty || parts.path == "/",
              var host = parts.host?.lowercased() else { throw LoopbackError.notLoopback }
        if host.hasPrefix("[") && host.hasSuffix("]") { host = String(host.dropFirst().dropLast()) }
        // The name is replaced so that a changed hosts file cannot point it elsewhere.
        if host == "localhost" { host = "127.0.0.1" }
        guard host == "::1" || Self.isLoopbackIPv4(host) else { throw LoopbackError.notLoopback }
        let port = parts.port ?? 11434
        guard (1...65535).contains(port),
              let url = URL(string: "http://\(host == "::1" ? "[::1]" : host):\(port)") else {
            throw LoopbackError.notLoopback
        }
        self.url = url
    }

    private static func isLoopbackIPv4(_ host: String) -> Bool {
        let octets = host.split(separator: ".", omittingEmptySubsequences: false)
        guard octets.count == 4, octets.first == "127" else { return false }
        // Only plain decimal: forms such as 0x7f or 0177 are read differently by different parsers.
        return octets.allSatisfy { octet in
            guard let value = Int(octet), (0...255).contains(value) else { return false }
            return String(value) == octet
        }
    }
}
