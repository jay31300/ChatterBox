import Foundation
import ChatterBoxCore

/// The versioned list of models in `models/catalogue.json`.
public struct ModelCatalogue: Sendable, Codable, Equatable {
    public enum Purpose: String, Sendable, Codable { case speech, cleanup }
    public enum Status: String, Sendable, Codable { case `default`, alternate, candidate, disabled }

    public struct File: Sendable, Codable, Equatable {
        public var name: String
        public var size: Int64
        public var sha256: String
    }

    public struct Entry: Sendable, Codable, Equatable {
        public var id: String
        public var purpose: Purpose
        public var provider: String
        public var model: String
        /// A host name, or "in-app" for models run inside ChatterBox.
        public var host: String
        public var location: ProviderLocation
        public var licence: String
        public var sourceURL: String
        public var status: Status
        public var notes: String?
        /// Pinned repository commit that `files` were read from.
        public var revision: String?
        public var files: [File]?
    }

    public enum ValidationError: Error, Sendable, Equatable {
        case unsupportedVersion(Int)
        case emptyField(id: String, field: String)
        case duplicateID(String)
        case badSourceURL(id: String)
        case hostContradictsLocation(id: String)
        case missingDownload(id: String)
        case badFile(id: String, name: String)
        case severalDefaults(Purpose)
    }

    public static let supportedVersion = 1

    public var version: Int
    public var updated: String
    public var models: [Entry]

    public static func decode(_ data: Data) throws -> ModelCatalogue {
        let catalogue = try JSONDecoder().decode(ModelCatalogue.self, from: data)
        try catalogue.validate()
        return catalogue
    }

    public static func load(from url: URL) throws -> ModelCatalogue {
        try decode(Data(contentsOf: url))
    }

    public subscript(id: String) -> Entry? { models.first { $0.id == id } }

    /// There is at most one default for local work and one for cloud work per purpose.
    public func defaultEntry(for purpose: Purpose, cloud: Bool) -> Entry? {
        models.first { $0.purpose == purpose && $0.status == .default && $0.location.leavesMac == cloud }
    }

    public func validate() throws {
        guard version == Self.supportedVersion else { throw ValidationError.unsupportedVersion(version) }
        var ids = Set<String>()
        var defaults = Set<String>()
        for entry in models {
            for (field, value) in [("id", entry.id), ("provider", entry.provider), ("model", entry.model),
                                   ("host", entry.host), ("licence", entry.licence)]
            where value.trimmingCharacters(in: .whitespaces).isEmpty {
                throw ValidationError.emptyField(id: entry.id, field: field)
            }
            guard ids.insert(entry.id).inserted else { throw ValidationError.duplicateID(entry.id) }
            guard let source = URL(string: entry.sourceURL), source.scheme == "https", source.host != nil else {
                throw ValidationError.badSourceURL(id: entry.id)
            }
            try validateLocation(entry)
            try validateFiles(entry)
            if entry.status == .default,
               !defaults.insert("\(entry.purpose.rawValue)-\(entry.location.leavesMac)").inserted {
                throw ValidationError.severalDefaults(entry.purpose)
            }
        }
    }

    /// "Nothing leaves this Mac" trusts `location`, so a remote host must never be labelled local.
    private func validateLocation(_ entry: Entry) throws {
        let loopback = (try? LoopbackAddress("http://\(entry.host)")) != nil
        let consistent = switch entry.location {
        case .inApp: entry.host == "in-app"
        case .thisMac: loopback
        case .cloud: !loopback && entry.host != "in-app"
        }
        guard consistent else { throw ValidationError.hostContradictsLocation(id: entry.id) }
    }

    private func validateFiles(_ entry: Entry) throws {
        let files = entry.files ?? []
        if entry.location == .inApp {
            guard !files.isEmpty, let revision = entry.revision, isHex(revision, count: 40) else {
                throw ValidationError.missingDownload(id: entry.id)
            }
        }
        for file in files {
            let parts = file.name.split(separator: "/", omittingEmptySubsequences: false)
            // A name is used as a path under the model folder, so it must not climb out of it.
            guard parts.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }),
                  file.size > 0, isHex(file.sha256, count: 64) else {
                throw ValidationError.badFile(id: entry.id, name: file.name)
            }
        }
    }

    private func isHex(_ text: String, count: Int) -> Bool {
        text.utf8.count == count && text.allSatisfy { "0123456789abcdef".contains($0) }
    }
}
