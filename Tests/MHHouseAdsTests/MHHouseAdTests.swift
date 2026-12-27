import Foundation
import MHAppRuntime
import SwiftUI
import Testing

@testable import MHHouseAds

@MainActor
struct MHHouseAdTests {
    @Test(arguments: MHPremiumStatus.allCases)
    func showsOnlyForConfirmedFreeSessions(status: MHPremiumStatus) {
        let result = MHHouseAd.selection(from: [offer("A")], draw: .max, status: status)
        #expect((result != nil) == (status == .inactive))
    }

    @Test
    func selectionFollowsVerifiedPurchaseChangesWithoutPersistedState() throws {
        let product = "premium.monthly"
        var receive: (@MainActor (Set<String>) -> Void)?
        let runtime = MHAppRuntime(
            configuration: .init(subscriptionProductIDs: [product]),
            preferenceStore: .init(),
            startStore: { receive = $0 },
            subscriptionSectionFactory: .init { EmptyView() },
            startAds: nil,
            nativeAdFactory: nil
        )
        func isVisible() -> Bool {
            MHHouseAd.selection(from: [offer("A")], draw: 0, status: runtime.premiumStatus) != nil
        }
        runtime.startIfNeeded()
        let update = try #require(receive)
        #expect(!isVisible())
        update([])
        #expect(isVisible())
        update([product])
        #expect(!isVisible())
        update([])
        #expect(isVisible())
    }

    @Test
    func selectionUsesCurrentOffersAndRetainsTheDraw() {
        let ads = [offer("A"), offer("B"), offer("C")]
        func selected(_ offers: [MHHouseAd], draw: UInt) -> String? {
            MHHouseAd.selection(from: offers, draw: draw, status: .inactive)?.name
        }
        #expect(selected([], draw: 1) == nil)
        #expect(selected(ads, draw: 1) == "B")
        #expect(selected([ads[0]], draw: 1) == "A")
        #expect(selected(ads, draw: 1) == "B")
        #expect(selected(ads, draw: 2) == "C")
    }

    private func offer(_ name: String) -> MHHouseAd {
        .init(
            name: name,
            systemImage: "book",
            message: "Read",
            actionTitle: "Share",
            action: .share(URL(fileURLWithPath: "/"))
        )
    }
}
