import Foundation
import MHPreferences
import Observation

/// App-owned logging bootstrap that shares runtime capture settings, live store, and optional last-session snapshots.
@preconcurrency
@MainActor
@Observable
public final class MHLoggingBootstrap {
    private static let defaultPolicy = MHLogPolicy(
        minimumLevel: .warning,
        maximumInMemoryEvents: MHLogPolicy.debugDefault.maximumInMemoryEvents
    )

    /// Current minimum level captured by the shared logging runtime.
    /// Manual changes apply only to bootstraps created without a Diagnostic Mode preference.
    public var captureLevel: MHLogLevel {
        get { appliedCaptureLevel }
        set {
            guard usesDiagnosticMode == false else {
                return
            }
            appliedCaptureLevel = newValue
        }
    }

    /// Shared in-memory store used by the diagnostics console and log queries.
    public let store: MHLogStore

    /// Returns whether a previous session snapshot is currently available.
    public private(set) var hasPreviousSession: Bool

    /// Whether the app has enabled Diagnostic Mode for this bootstrap.
    /// Manual logging always reports false, regardless of its capture level.
    public private(set) var isDiagnosticModeEnabled = false

    package var usesDiagnosticMode: Bool {
        diagnosticModePreference != nil
    }

    private var appliedCaptureLevel: MHLogLevel {
        didSet {
            runtimeState.captureMinimumLevel = appliedCaptureLevel
        }
    }

    private let diagnosticModePreference: MHBoolPreferenceDescriptor?
    private let preferenceStore: MHPreferenceStore
    private let loggerFactory: MHLoggerFactory
    private let runtimeState: MHLogRuntimeState

    @ObservationIgnored private let snapshotSink: MHLogSessionSnapshotSink?
    @ObservationIgnored private var previousSessionEvents: [MHLogEvent]

    /// Creates a logging bootstrap with optional last-session snapshot storage.
    public convenience init(
        captureLevel: MHLogLevel? = nil,
        policy: MHLogPolicy? = nil,
        subsystem: String? = nil,
        snapshotStorageDescriptors: MHLogSnapshotStorageDescriptors? = nil,
        additionalSinks: [any MHLogSink] = []
    ) {
        self.init(
            snapshotStore: .init(),
            captureLevel: captureLevel,
            policy: policy,
            subsystem: subsystem,
            snapshotStorageDescriptors: snapshotStorageDescriptors,
            additionalSinks: additionalSinks
        )
    }

    /// Creates a logging bootstrap with an explicitly injected snapshot store.
    public convenience init(
        snapshotStore: MHPreferenceStore,
        captureLevel: MHLogLevel? = nil,
        policy: MHLogPolicy? = nil,
        subsystem: String? = nil,
        snapshotStorageDescriptors: MHLogSnapshotStorageDescriptors? = nil,
        additionalSinks: [any MHLogSink] = []
    ) {
        self.init(
            captureLevel: captureLevel,
            policy: policy,
            subsystem: subsystem,
            snapshotStorageDescriptors: snapshotStorageDescriptors,
            snapshotStore: snapshotStore,
            additionalSinks: additionalSinks,
            sessionIdentifier: MHLogSessionSnapshotSink.processSessionIdentifier,
            diagnosticModePreference: nil
        )
    }

    /// Creates a bootstrap whose capture level follows a saved Diagnostic Mode preference.
    /// The normal threshold comes from `policy`. Diagnostic Mode includes debug events.
    public convenience init(
        diagnosticModePreference: MHBoolPreferenceDescriptor,
        preferenceStore: MHPreferenceStore = .init(),
        policy: MHLogPolicy? = nil,
        subsystem: String? = nil,
        snapshotStorageDescriptors: MHLogSnapshotStorageDescriptors? = nil,
        additionalSinks: [any MHLogSink] = []
    ) {
        self.init(
            captureLevel: nil,
            policy: policy,
            subsystem: subsystem,
            snapshotStorageDescriptors: snapshotStorageDescriptors,
            snapshotStore: preferenceStore,
            additionalSinks: additionalSinks,
            sessionIdentifier: MHLogSessionSnapshotSink.processSessionIdentifier,
            diagnosticModePreference: diagnosticModePreference
        )
    }

    init(
        captureLevel: MHLogLevel?,
        policy: MHLogPolicy?,
        subsystem: String?,
        snapshotStorageDescriptors: MHLogSnapshotStorageDescriptors?,
        snapshotStore: MHPreferenceStore,
        additionalSinks: [any MHLogSink],
        sessionIdentifier: UUID,
        diagnosticModePreference: MHBoolPreferenceDescriptor?
    ) {
        let resolvedPolicy = policy ?? Self.defaultPolicy
        let resolvedCaptureLevel = captureLevel ?? resolvedPolicy.minimumLevel
        let resolvedRuntimeState = Self.makeRuntimeState(
            captureLevel: resolvedCaptureLevel,
            policy: resolvedPolicy
        )
        let snapshotSeed = Self.makeSnapshotSeed(
            snapshotStorageDescriptors: snapshotStorageDescriptors,
            snapshotStore: snapshotStore,
            sessionIdentifier: sessionIdentifier
        )
        let resolvedSnapshotSink = Self.makeSnapshotSink(
            snapshotSeed: snapshotSeed,
            snapshotStore: snapshotStore,
            sessionIdentifier: sessionIdentifier
        )
        let resolvedSinks = Self.makeSinks(
            snapshotSink: resolvedSnapshotSink,
            additionalSinks: additionalSinks
        )
        let resolvedStore = MHLogStore(
            policy: resolvedPolicy,
            runtimeState: resolvedRuntimeState,
            sinks: resolvedSinks,
            initialEvents: snapshotSeed?.currentEvents ?? []
        )

        self.diagnosticModePreference = diagnosticModePreference
        self.preferenceStore = snapshotStore
        self.runtimeState = resolvedRuntimeState
        self.appliedCaptureLevel = resolvedCaptureLevel
        self.previousSessionEvents = snapshotSeed?.previousEvents.sorted { lhs, rhs in
            lhs.timestamp < rhs.timestamp
        } ?? []
        self.hasPreviousSession = previousSessionEvents.isEmpty == false
        self.snapshotSink = resolvedSnapshotSink
        self.store = resolvedStore
        self.loggerFactory = MHLoggerFactory(
            store: resolvedStore,
            policy: resolvedPolicy,
            subsystem: subsystem,
            runtimeState: resolvedRuntimeState
        )
        applySavedDiagnosticMode()
    }

    /// Updates the configured preference and its capture level together.
    /// Manual logging has no Diagnostic Mode preference to write.
    public func setDiagnosticModeEnabled(_ isEnabled: Bool) {
        guard let diagnosticModePreference else {
            return
        }
        preferenceStore.set(isEnabled, for: diagnosticModePreference)
        applySavedDiagnosticMode()
    }

    /// Returns a logger bound to the shared runtime state and store.
    public func logger(
        category: String? = nil,
        source: String = #fileID
    ) -> MHLogger {
        loggerFactory.logger(
            category: category,
            source: source
        )
    }

    /// Returns events for the selected session scope filtered by `query`.
    public func events(
        in scope: MHLogSessionScope,
        matching query: MHLogQuery = .init()
    ) async -> [MHLogEvent] {
        switch scope {
        case .current:
            return await store.events(matching: query)
        case .previous:
            return MHLogEventCollection.filteredEvents(
                in: previousSessionEvents,
                matching: query
            )
        }
    }

    /// Exports the selected session scope as JSON Lines text.
    public func exportJSONLines(
        in scope: MHLogSessionScope,
        matching query: MHLogQuery = .init()
    ) async -> String {
        switch scope {
        case .current:
            return await store.exportJSONLines(matching: query)
        case .previous:
            return MHLogEventCollection.exportJSONLines(
                from: previousSessionEvents,
                matching: query
            )
        }
    }

    /// Clears the in-memory store and any configured last-session snapshots.
    public func clear() async {
        await store.clear()
        previousSessionEvents.removeAll(keepingCapacity: true)
        hasPreviousSession = false

        if let snapshotSink {
            await snapshotSink.clear()
        }
    }
}

private extension MHLoggingBootstrap {
    static func makeRuntimeState(
        captureLevel: MHLogLevel,
        policy: MHLogPolicy
    ) -> MHLogRuntimeState {
        .init(
            captureMinimumLevel: captureLevel,
            standardMinimumLevel: policy.minimumLevel,
            debugMinimumLevel: .debug
        )
    }

    static func makeSnapshotSeed(
        snapshotStorageDescriptors: MHLogSnapshotStorageDescriptors?,
        snapshotStore: MHPreferenceStore,
        sessionIdentifier: UUID
    ) -> MHLogSessionSnapshotSink.Seed? {
        guard let snapshotStorageDescriptors else {
            return nil
        }

        return MHLogSessionSnapshotSink.makeSeed(
            snapshotStorageDescriptors: snapshotStorageDescriptors,
            snapshotStore: snapshotStore,
            sessionIdentifier: sessionIdentifier
        )
    }

    static func makeSnapshotSink(
        snapshotSeed: MHLogSessionSnapshotSink.Seed?,
        snapshotStore: MHPreferenceStore,
        sessionIdentifier: UUID
    ) -> MHLogSessionSnapshotSink? {
        guard let snapshotSeed else {
            return nil
        }

        return MHLogSessionSnapshotSink(
            seed: snapshotSeed,
            snapshotStore: snapshotStore,
            sessionIdentifier: sessionIdentifier
        )
    }

    static func makeSinks(
        snapshotSink: MHLogSessionSnapshotSink?,
        additionalSinks: [any MHLogSink]
    ) -> [any MHLogSink] {
        var sinks: [any MHLogSink] = [MHOSLogSink()]
        if let snapshotSink {
            sinks.append(snapshotSink)
        }
        sinks.append(contentsOf: additionalSinks)
        return sinks
    }

    func applySavedDiagnosticMode() {
        guard let diagnosticModePreference else {
            return
        }
        let isEnabled = preferenceStore.bool(for: diagnosticModePreference)
        isDiagnosticModeEnabled = isEnabled
        appliedCaptureLevel = isEnabled
            ? runtimeState.debugMinimumLevel
            : runtimeState.standardMinimumLevel
    }
}
