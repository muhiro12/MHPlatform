import Foundation
import MHAppRuntime
import Testing

@testable import MHHouseAds

@MainActor
struct MHHouseAdTests {
    @Test(arguments: MHPremiumStatus.allCases, [true, false])
    func showsOnlyForConfirmedFreeSessions(status: MHPremiumStatus, saved: Bool) {
        let result = MHHouseAdView.selection(
            from: [offer("A")], draw: .max, status: status, hasSavedSubscription: saved
        )
        #expect((result != nil) == (status == .inactive && !saved))
    }

    @Test
    func selectionUsesCurrentOffersAndRetainsTheDraw() {
        let ads = [offer("A"), offer("B"), offer("C")]
        func selected(_ offers: [MHHouseAd], draw: UInt) -> String? {
            MHHouseAdView.selection(
                from: offers, draw: draw, status: .inactive, hasSavedSubscription: false
            )?.name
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
