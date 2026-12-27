import Foundation
import MHLogging
import Observation

/// Retains one placement's catalog independently of SwiftUI and the system HTTP cache.
@MainActor
@Observable
final class MHHouseAdStore {
    private let session: URLSession
    private var loaded: (configuration: MHHouseAdConfiguration, catalog: MHHouseAdCatalog)?
    private(set) var selectionDate = Date.now

    convenience init() {
        self.init(session: .shared)
    }

    init(session: URLSession) {
        self.session = session
    }

    func catalog(for configuration: MHHouseAdConfiguration) -> MHHouseAdCatalog? {
        guard let loaded, loaded.configuration == configuration else {
            return nil
        }
        return loaded.catalog
    }

    // A timeline can defer rendering even when an expired link is still on screen.
    func followSchedule(_ boundaries: [Date]) async {
        selectionDate = .now
        do {
            for boundary in boundaries {
                while boundary > selectionDate {
                    try await Task.sleep(for: .seconds(boundary.timeIntervalSinceNow))
                    try Task.checkCancellation()
                    selectionDate = .now
                }
            }
        } catch {
            return
        }
    }

    func refresh(_ configuration: MHHouseAdConfiguration, failureLogger: MHLogger?) async {
        do {
            let catalog = try await configuration.load(session: session)
            try Task.checkCancellation()
            selectionDate = .now
            loaded = (configuration, catalog)
        } catch {
            guard !Task.isCancelled, !(error is CancellationError), (error as? URLError)?.code != .cancelled else {
                return
            }
            loaded = nil
            // An absent local fixture is the normal opt-out for development builds.
            guard let failureLogger, (error as? CocoaError)?.code != .fileReadNoSuchFile else {
                return
            }
            await failureLogger.logImmediately(.warning, "house_ads.catalog_failed", metadata: failureMetadata(error))
        }
    }

    private func failureMetadata(_ error: any Error) -> [String: String] {
        switch error {
        case let MHHouseAdConfiguration.Failure.httpStatus(code):
            ["reason": "http", "status": String(code)]
        case is DecodingError, is MHHouseAdCatalog.Failure:
            ["reason": "invalid_catalog"]
        case let error as URLError:
            ["reason": "transport", "code": String(error.errorCode)]
        default:
            ["reason": "read_failed"]
        }
    }
}
