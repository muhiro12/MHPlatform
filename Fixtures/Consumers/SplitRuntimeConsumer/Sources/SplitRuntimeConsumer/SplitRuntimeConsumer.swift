import MHAppRuntime
import MHAppRuntimeAds
import MHAppRuntimeDefaults
import MHAppRuntimeLicenses
import MHHouseAds
import SwiftUI

enum SplitRuntimeConsumer {
    private enum Constants {
        static let subscriptionProductID = "premium.monthly"
        static let startupTaskName = "splitRuntimeStartup"
    }

    @MainActor
    static func makeBootstrap() -> MHAppRuntimeBootstrap {
        let configuration = MHAppConfiguration(
            subscriptionProductIDs: [Constants.subscriptionProductID],
            showsLicenses: false
        )
        let defaultsBundle = MHAppRuntimeDefaultsBundle(
            configuration: configuration
        )
        let adsBundle = MHAppRuntimeAdsBundle(
            configuration: configuration
        )
        let licensesBundle = MHAppRuntimeLicensesBundle(
            configuration: configuration
        )
        let runtime = MHAppRuntime(
            configuration: configuration,
            preferenceStore: defaultsBundle.preferenceStore,
            startStore: defaultsBundle.startStore,
            subscriptionSectionFactory: defaultsBundle.subscriptionSectionFactory,
            startAds: adsBundle.startAds,
            nativeAdFactory: adsBundle.nativeAdFactory,
            licensesFactory: licensesBundle.licensesFactory
        )

        return .init(
            runtime: runtime,
            lifecyclePlan: .init(
                startupTasks: [
                    .init(name: Constants.startupTaskName) {
                        await Task.yield()
                    }
                ]
            )
        )
    }

    @MainActor
    static func placement(destination: URL, reportURL: URL) -> some View {
        MHHouseAdView(
            ads: [
                .init(
                    name: "Reader",
                    systemImage: "book",
                    message: "Keep your reading list handy.",
                    actionTitle: "Open",
                    action: .open(destination)
                )
            ],
            disclosure: "Ad",
            reportTitle: "Report this ad",
            reportURL: reportURL
        )
    }

    @MainActor
    static func catalogPlacement(catalogURL: URL, appStoreID: Int64, reportURL: URL) -> some View {
        MHHouseAdCatalogView(
            configuration: .init(catalogURL: catalogURL, appStoreID: appStoreID),
            openTitle: "View on the App Store",
            shareTitle: "Share App Store link",
            disclosure: "Ad",
            reportTitle: "Report this ad",
            reportURL: reportURL
        )
    }

    @MainActor
    static func rootView<Content: View>(
        bootstrap: MHAppRuntimeBootstrap,
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .mhAppRuntimeBootstrap(bootstrap)
    }
}
