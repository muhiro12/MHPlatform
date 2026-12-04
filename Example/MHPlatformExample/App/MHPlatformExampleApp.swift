import MHPlatform
import SwiftUI

@main
struct MHPlatformExampleApp: App {
    private let logging = MHLoggingBootstrap(
        diagnosticModePreference: .diagnosticMode,
        subsystem: "MHPlatformExample",
        snapshotStorageDescriptors: .init(
            current: .init(storageKey: "mhplatform-example.logging.current-session", defaultSelection: .standard),
            previous: .init(storageKey: "mhplatform-example.logging.previous-session", defaultSelection: .standard)
        )
    )

    @State private var bootstrap = MHAppRuntimeBootstrap(
        configuration: .init(
            subscriptionProductIDs: [
                "com.example.mhplatform.premium.monthly"
            ],
            nativeAdUnitID: MHPlatformExampleAdMobConfiguration.nativeAdUnitID,
            showsLicenses: true,
            adsConsent: MHPlatformExampleAdMobConfiguration.adsConsent
        )
    )

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(logging)
                .mhAppRuntimeBootstrap(bootstrap)
        }
    }
}
