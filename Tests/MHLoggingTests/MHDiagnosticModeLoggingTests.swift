import Foundation
@testable import MHLogging
import MHPreferences
import Testing

@MainActor
struct MHDiagnosticModeLoggingTests {
    @Test
    func diagnosticModeReadsTheSavedSettingAndUpdatesExistingLoggers() async throws {
        let suite = "MHLoggingTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = MHPreferenceStore(userDefaults: defaults)
        let preference = MHBoolPreferenceDescriptor.diagnosticMode
        #expect(preference.defaultSelection == .standard)
        #expect(preferences.bool(for: preference) == false)
        defaults.set(true, forKey: "diagnostics.enabled")

        let logging = MHLoggingBootstrap(
            diagnosticModePreference: preference,
            preferenceStore: preferences,
            policy: .init(minimumLevel: .notice, maximumInMemoryEvents: 10)
        )
        let logger = logging.logger()
        #expect(logging.isDiagnosticModeEnabled)
        logging.captureLevel = .critical
        #expect(logging.captureLevel == .debug)
        await logger.logImmediately(.debug, "startup")

        logging.setDiagnosticModeEnabled(false)
        #expect(preferences.bool(for: preference) == false)
        #expect(logging.isDiagnosticModeEnabled == false)
        #expect(logging.usesDiagnosticMode)
        logging.captureLevel = .debug
        #expect(logging.captureLevel == .notice)
        await logger.logImmediately(.debug, "omitted")
        await logger.logImmediately(.notice, "normal")

        logging.setDiagnosticModeEnabled(true)
        #expect(preferences.bool(for: preference))
        #expect(logging.isDiagnosticModeEnabled)
        await logger.logImmediately(.debug, "resumed")
        logging.setDiagnosticModeEnabled(false)
        let jsonLines = await logging.exportJSONLines(in: .current)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let events = try jsonLines.split(whereSeparator: \.isNewline).map { line in
            try decoder.decode(MHLogEvent.self, from: Data(line.utf8))
        }
        #expect(events.map(\.message) == ["startup", "normal", "resumed"])
    }

    @Test
    func loggingOnlyIgnoresAnEnabledDiagnosticPreference() async throws {
        let suite = "MHLoggingTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = MHPreferenceStore(userDefaults: defaults)
        preferences.set(true, for: .diagnosticMode)

        let logging = MHLoggingBootstrap(snapshotStore: preferences, captureLevel: .notice)
        logging.setDiagnosticModeEnabled(false)
        #expect(preferences.bool(for: .diagnosticMode))
        #expect(logging.isDiagnosticModeEnabled == false)
        #expect(logging.usesDiagnosticMode == false)
        let logger = logging.logger()
        await logger.logImmediately(.debug, "omitted")
        await logger.logImmediately(.notice, "normal")

        logging.captureLevel = .info
        await logger.logImmediately(.info, "manual")
        let messages = await logging.events(in: .current).map(\.message)
        #expect(messages == ["normal", "manual"])
    }
}
