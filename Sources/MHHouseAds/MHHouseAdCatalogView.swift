import MHAppRuntime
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
    @State private var loaded: (configuration: MHHouseAdConfiguration, catalog: MHHouseAdCatalog)?

    private let configuration: MHHouseAdConfiguration
    private let hasSavedSubscription: Bool
    private let openTitle: LocalizedStringResource
    private let shareTitle: LocalizedStringResource
    private let disclosure: LocalizedStringResource
    private let reportTitle: LocalizedStringResource
    private let reportURL: URL

    /// Loads on appearance and foreground entry. The system HTTP cache handles freshness.
    public var body: some View {
        if MHHouseAdView.isEligible(status: runtime.premiumStatus, hasSavedSubscription: hasSavedSubscription) {
            ZStack {
                if let loaded, loaded.configuration == configuration {
                    TimelineView(.explicit([Date.now] + loaded.catalog.boundaries.filter { $0 > .now })) { context in
                        placement(loaded.catalog, at: context.date)
                    }
                }
            }
            .task(id: scenePhase == .active ? configuration : nil) {
                guard scenePhase == .active else {
                    return
                }
                let catalog = try? await configuration.load(session: .shared)
                guard !Task.isCancelled else {
                    return
                }
                loaded = catalog.map { (configuration, $0) }
            }
        }
    }

    /// Localize the controls in the host. Only product names, messages and symbols come from the catalog.
    public init(
        configuration: MHHouseAdConfiguration,
        hasSavedSubscription: Bool,
        openTitle: LocalizedStringResource,
        shareTitle: LocalizedStringResource,
        disclosure: LocalizedStringResource,
        reportTitle: LocalizedStringResource,
        reportURL: URL
    ) {
        self.configuration = configuration
        self.hasSavedSubscription = hasSavedSubscription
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
            hasSavedSubscription: hasSavedSubscription,
            disclosure: disclosure,
            reportTitle: reportTitle,
            reportURL: reportURL
        )
    }
}
