import Foundation

/// The lines that `update-mac.sh` leaves in its log for the app. The rest is build output.
enum UpdateLog {
    static func step(in log: String) -> String? { last("== ", in: log) }
    static func failure(in log: String) -> String? { last("!! ", in: log) }

    private static func last(_ mark: String, in log: String) -> String? {
        log.split(whereSeparator: \.isNewline).last { $0.hasPrefix(mark) }.map { String($0.dropFirst(mark.count)) }
    }

    /// The build number is the minute it was built, as `make-app.sh` writes it.
    static func date(build: String) -> Date? {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyyMMddHHmm"
        return format.date(from: build)
    }
}
