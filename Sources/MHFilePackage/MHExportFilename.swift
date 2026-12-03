import Foundation

/// Suggested filenames for user-initiated data exports.
public enum MHExportFilename {
    /// Returns an extensionless stem using a stable, filename-safe app name and the export instant.
    public static func stem(appName: String, exportedAt: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ssZ"
        return "\(appName)-Export-\(formatter.string(from: exportedAt))"
    }
}
