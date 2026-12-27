import MHAppRuntime
import MHLogging
import SwiftUI

/// Displays one eligible offer from a shared catalog in a confirmed free session.
/// The app supplies its runtime, catalog location, labels and reporting destination.
public struct MHHouseAdCatalogView: View {
    @Environment(MHAppRuntime.self)
    private var runtime
    @Environment(\.locale)
    private var locale
    @Environment(\.scenePhase)
    private var scenePhase
    @State private var store = MHHouseAdStore()

    private let configuration: MHHouseAdConfiguration
    private let failureLogger: MHLogger?
    private let openTitle: LocalizedStringResource
    private let shareTitle: LocalizedStringResource
    private let disclosure: LocalizedStringResource
    private let reportTitle: LocalizedStringResource
    private let reportURL: URL

    /// Loads on appearance and foreground entry. The system HTTP cache handles freshness.
    public var body: some View {
        if runtime.premiumStatus == .inactive {
            let catalog = store.catalog(for: configuration)
            let boundaries = scenePhase == .background ? nil : catalog?.boundaries
            ZStack {
                if let catalog {
                    placement(catalog, at: store.selectionDate)
                }
            }
            .task(id: boundaries) {
                if let boundaries {
                    await store.followSchedule(boundaries)
                }
            }
            .task(id: scenePhase == .active ? configuration : nil) {
                guard scenePhase == .active else {
                    return
                }
                await store.refresh(configuration, failureLogger: failureLogger)
            }
        }
    }

    /// Localize the controls in the host. Only product names, messages and symbols come from the catalog.
    /// The optional logger receives only failure categories and numeric codes.
    public init(
        configuration: MHHouseAdConfiguration,
        openTitle: LocalizedStringResource,
        shareTitle: LocalizedStringResource,
        disclosure: LocalizedStringResource,
        reportTitle: LocalizedStringResource,
        reportURL: URL,
        failureLogger: MHLogger? = nil
    ) {
        self.configuration = configuration
        self.failureLogger = failureLogger
        self.openTitle = openTitle
        self.shareTitle = shareTitle
        self.disclosure = disclosure
        self.reportTitle = reportTitle
        self.reportURL = reportURL
    }

    private func placement(_ catalog: MHHouseAdCatalog, at date: Date) -> some View {
        #if os(macOS)
        let platform = MHHouseAdCatalog.Platform.desktop
        #elseif os(watchOS)
        let platform = MHHouseAdCatalog.Platform.watch
        #else
        let platform = MHHouseAdCatalog.Platform.mobile
        #endif
        return MHHouseAdView(
            ads: configuration.offers(
                in: catalog,
                platform: platform,
                at: date,
                locale: locale,
                titles: (openTitle, shareTitle)
            ),
            disclosure: disclosure,
            reportTitle: reportTitle,
            reportURL: reportURL
        )
    }
}
