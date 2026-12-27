import Foundation
import MHAppRuntime
import SwiftUI

/// One promotion. The app owns its copy, artwork and destination.
public struct MHHouseAd {
    /// Open a destination on this device or share its URL with another device.
    public enum Action {
        /// Follow a link chosen by the host app.
        case open(URL)
        /// Present the system share sheet for the supplied URL.
        case share(URL)
    }

    let name: String
    let symbol: String
    let message: LocalizedStringResource
    let actionTitle: LocalizedStringResource
    let action: Action

    /// Creates a promotion with a verbatim product name and a decorative SF Symbol.
    public init(
        name: String,
        systemImage: String,
        message: LocalizedStringResource,
        actionTitle: LocalizedStringResource,
        action: Action
    ) {
        self.name = name
        symbol = systemImage
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    static func selection(from ads: [Self], draw: UInt, status: MHPremiumStatus) -> Self? {
        guard status == .inactive, !ads.isEmpty else {
            return nil
        }
        return ads[Int(draw % UInt(ads.count))]
    }
}
