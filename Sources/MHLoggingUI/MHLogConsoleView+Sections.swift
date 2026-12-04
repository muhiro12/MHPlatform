#if canImport(SwiftUI)
import MHLogging
import SwiftUI

extension MHLogConsoleView {
    @ViewBuilder var captureSection: some View {
        if let logging {
            let captureLevel = logging.captureLevel

            Section("Capture") {
                sessionScopePicker()
                if logging.usesDiagnosticMode == false {
                    captureLevelPicker(logging: logging)
                }
                captureSummaryText(captureLevel: captureLevel)
                previousSessionAvailabilityText(logging: logging)
            }
        }
    }

    var filterSection: some View {
        Section("Filters") {
            Picker(
                "Visible Minimum Level",
                selection: visibleMinimumLevelBinding
            ) {
                ForEach(MHLogLevel.allCases, id: \.self) { level in
                    Text(level.name.uppercased())
                        .tag(level)
                }
            }
            TextField("Category contains", text: categoryFilterBinding)
                .autocorrectionDisabled()
            TextField("Search text", text: searchTextBinding)
                .autocorrectionDisabled()
            Stepper(
                "Limit: \(eventLimit)",
                value: limitBinding,
                in: Constants.minimumLimit...Constants.maximumLimit,
                step: Constants.limitStep
            )
        }
    }

    var actionSection: some View {
        Section("Actions") {
            Button("Refresh") {
                Task {
                    await refreshEvents()
                }
            }
            #if os(iOS) || os(macOS)
            Button("Copy JSONL") {
                Task {
                    await copyJSONL()
                }
            }
            #endif
            #if !os(watchOS)
            Button("Export JSONL") {
                Task {
                    await exportJSONL()
                }
            }
            #endif
            Button("Clear", role: .destructive) {
                isClearConfirmationPresented = true
            }
            .accessibilityHint("Shows a confirmation before removing diagnostic log history.")
        }
    }

    var eventSection: some View {
        Section("Events") {
            if visibleEvents.isEmpty {
                Text(
                    selectedSessionScope == .previous
                        ? "No previous session events"
                        : "No events"
                )
                .foregroundStyle(.secondary)
                .accessibilityLabel(emptyEventsAccessibilityLabel)
            } else {
                ForEach(
                    Array(visibleEvents.enumerated()),
                    id: \.offset
                ) { _, event in
                    NavigationLink {
                        MHLogEventDetailView(event: event)
                    } label: {
                        eventRow(event)
                    }
                }
            }
        }
    }

    var statusSection: some View {
        Section("Status") {
            Text(consoleStatusMessage)
                .font(.caption.monospaced())
                .logConsoleTextSelectionIfSupported()
                .accessibilityLabel("Console status")
                .accessibilityValue(consoleStatusMessage)
        }
    }

    var emptyEventsAccessibilityLabel: String {
        selectedSessionScope == .previous
            ? "No previous session log events"
            : "No current session log events"
    }

    func eventRow(_ event: MHLogEvent) -> some View {
        VStack(
            alignment: .leading,
            spacing: Constants.rowSpacing
        ) {
            HStack(alignment: .firstTextBaseline) {
                Text(event.timestamp.ISO8601Format())
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                Spacer(minLength: Constants.rowSpacer)
                Text(event.level.name.uppercased())
                    .font(.caption2.monospaced())
                    .foregroundStyle(levelColor(event.level))
            }
            Text(event.message)
                .font(.body.monospaced())
                .multilineTextAlignment(.leading)
            Text("\(event.subsystem)/\(event.category)")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            if event.metadata.isEmpty == false {
                Text(event.metadataLine)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(Constants.metadataPreviewLineLimit)
            }
        }
        .padding(.vertical, Constants.verticalPadding)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(eventAccessibilityLabel(event))
        .accessibilityValue(eventAccessibilityValue(event))
        .accessibilityHint("Opens the full log event details.")
    }

    func eventAccessibilityLabel(_ event: MHLogEvent) -> String {
        "\(event.level.name.uppercased()) log event"
    }

    func eventAccessibilityValue(_ event: MHLogEvent) -> String {
        let metadataSummary = event.metadata.isEmpty
            ? "No metadata"
            : "\(event.metadata.count) metadata items"
        return [
            event.timestamp.ISO8601Format(),
            "\(event.subsystem)/\(event.category)",
            event.message,
            metadataSummary
        ].joined(separator: ", ")
    }

    func levelColor(_ level: MHLogLevel) -> Color {
        switch level {
        case .debug:
            return .secondary
        case .info, .notice:
            return .blue
        case .warning:
            return .orange
        case .error, .critical:
            return .red
        }
    }

    @ViewBuilder
    private func sessionScopePicker() -> some View {
        Picker(
            "Session",
            selection: selectedSessionScopeBinding
        ) {
            ForEach(availableSessionScopes, id: \.self) { scope in
                Text(scope.title)
                    .tag(scope)
            }
        }
    }

    @ViewBuilder
    private func captureLevelPicker(logging: MHLoggingBootstrap) -> some View {
        Picker(
            "Capture Level",
            selection: Binding(
                get: {
                    logging.captureLevel
                },
                set: { newValue in
                    logging.captureLevel = newValue
                    consoleStatusMessage = "Capture level set to \(newValue.name.uppercased())"
                }
            )
        ) {
            ForEach(MHLogLevel.allCases, id: \.self) { level in
                Text(level.name.uppercased())
                    .tag(level)
            }
        }
        .disabled(selectedSessionScope == .previous)
    }

    @ViewBuilder
    private func captureSummaryText(captureLevel: MHLogLevel) -> some View {
        if selectedSessionScope == .current {
            Text("Currently capturing \(captureLevel.name.uppercased()) and higher for new events.")
                .foregroundStyle(.secondary)
                .font(.caption)
        } else {
            Text("Previous session snapshots are read-only.")
                .foregroundStyle(.secondary)
                .font(.caption)
        }
    }

    @ViewBuilder
    private func previousSessionAvailabilityText(logging: MHLoggingBootstrap) -> some View {
        if logging.hasPreviousSession == false {
            Text("No previous session snapshot is available.")
                .foregroundStyle(.secondary)
                .font(.caption)
        }
    }
}
#endif
