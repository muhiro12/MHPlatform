import MHPlatform
import SwiftUI

struct LoggingDemoView: View {
    private enum Constants {
        static let subsystem = "MHPlatformExample"
        static let category = "LoggingDemo"
        static let batchCount = 5
        static let defaultSelection: MHUserDefaultsSelection = .standard
        static let snapshotStorageDescriptors = MHLogSnapshotStorageDescriptors(
            current: .init(
                storageKey: "mhplatform-example.logging.current-session",
                defaultSelection: defaultSelection
            ),
            previous: .init(
                storageKey: "mhplatform-example.logging.previous-session",
                defaultSelection: defaultSelection
            )
        )
    }

    @AppStorage(MHBoolPreferenceDescriptor.diagnosticMode)
    private var isDiagnosticModeEnabled

    @Environment(\.scenePhase)
    private var scenePhase

    @State private var logging = MHLoggingBootstrap(
        diagnosticModePreference: .diagnosticMode,
        subsystem: Constants.subsystem,
        snapshotStorageDescriptors: Constants.snapshotStorageDescriptors
    )
    @State private var status = "Open the diagnostics console or emit sample events."

    var body: some View {
        NavigationStack {
            List {
                diagnosticsSection()
                emitSection()
                statusSection()
            }
            .navigationTitle("MHLogging")
        }
        .onChange(of: isDiagnosticModeEnabled) {
            logging.refreshDiagnosticMode()
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                logging.refreshDiagnosticMode()
            }
        }
    }

    private func diagnosticsSection() -> some View {
        Section("Diagnostics") {
            Toggle("Diagnostic Mode", isOn: $isDiagnosticModeEnabled)
            LabeledContent(
                "Capture Level",
                value: logging.captureLevel.name.uppercased()
            )
            if isDiagnosticModeEnabled {
                LabeledContent("Log Subsystem", value: Constants.subsystem)
            }
            NavigationLink("Open Diagnostics Console") {
                MHLogConsoleView(logging: logging)
            }
        }
    }

    private func emitSection() -> some View {
        Section("Emit Sample Events") {
            Button("Emit Info") {
                Task {
                    await emitInfoEvent()
                }
            }
            .disabled(logging.captureLevel > .info)
            Button("Emit Warning") {
                Task {
                    await emitWarningEvent()
                }
            }
            Button("Emit Error") {
                Task {
                    await emitErrorEvent()
                }
            }
            Button("Emit Batch") {
                Task {
                    await emitBatchEvents()
                }
            }
            .disabled(logging.captureLevel > .notice)
        }
    }

    private func statusSection() -> some View {
        Section("Status") {
            Text(status)
                .font(.caption.monospaced())
                .textSelection(.enabled)
        }
    }

    private func emitInfoEvent() async {
        let logger = logging.logger(
            category: Constants.category,
            source: #fileID
        )
        logger.info("Demo info event")
        await MainActor.run {
            status = "Info event emitted"
        }
    }

    private func emitWarningEvent() async {
        let logger = logging.logger(
            category: Constants.category,
            source: #fileID
        )
        logger.warning(
            "Demo warning event",
            metadata: ["scope": "demo"]
        )
        await MainActor.run {
            status = "Warning event emitted"
        }
    }

    private func emitErrorEvent() async {
        let logger = logging.logger(
            category: Constants.category,
            source: #fileID
        )
        logger.error(
            "Demo error event",
            metadata: [
                "code": "E-DEMO-001",
                "hint": "open-console"
            ]
        )
        await MainActor.run {
            status = "Error event emitted"
        }
    }

    private func emitBatchEvents() async {
        let logger = logging.logger(
            category: Constants.category,
            source: #fileID
        )

        for index in 1...Constants.batchCount {
            await logger.logImmediately(
                .notice,
                "Batch event \(index)",
                metadata: ["batch": "\(index)"]
            )
        }

        await MainActor.run {
            status = "Batch events emitted"
        }
    }
}
