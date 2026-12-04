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
        await logger.logImmediately(.debug, "startup")

        defaults.set(false, forKey: "diagnostics.enabled")
        logging.refreshDiagnosticMode()
        #expect(logging.isDiagnosticModeEnabled == false)
        #expect(logging.usesDiagnosticMode)
        await logger.logImmediately(.debug, "omitted")
        await logger.logImmediately(.notice, "normal")

        logging.setDiagnosticModeEnabled(true)
        #expect(preferences.bool(for: preference))
        #expect(logging.isDiagnosticModeEnabled)
        await logger.logImmediately(.debug, "resumed")
        let messages = await logging.events(in: .current).map(\.message)
        #expect(messages == ["startup", "normal", "resumed"])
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
        logging.refreshDiagnosticMode()
        let logger = logging.logger()
        await logger.logImmediately(.debug, "omitted")
        await logger.logImmediately(.notice, "normal")

        logging.captureLevel = .info
        logging.refreshDiagnosticMode()
        await logger.logImmediately(.info, "manual")
        let messages = await logging.events(in: .current).map(\.message)
        #expect(messages == ["normal", "manual"])
    }
}
