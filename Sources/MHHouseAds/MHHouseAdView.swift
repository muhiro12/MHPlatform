import MHAppRuntime
import MHDesign
import SwiftUI

/// A single local promotion for confirmed free sessions. Inject the host's runtime in the environment.
public struct MHHouseAdView: View {
    @Environment(MHAppRuntime.self)
    private var runtime
    @Environment(\.mhDesignMetrics)
    private var metrics
    @State private var draw = UInt.random(in: .min ... .max)

    private let ads: [MHHouseAd]
    private let hasSavedSubscription: Bool
    private let disclosure: LocalizedStringResource
    private let reportTitle: LocalizedStringResource
    private let reportURL: URL

    /// Renders no content for unknown or subscribed users, or when there are no offers.
    public var body: some View {
        if let offer = Self.selection(
            from: ads, draw: draw, status: runtime.premiumStatus, hasSavedSubscription: hasSavedSubscription
        ) {
            VStack(alignment: .leading, spacing: metrics.spacing.inline) {
                HStack(spacing: metrics.spacing.inline) {
                    Label {
                        Text(verbatim: offer.name)
                    } icon: {
                        Image(systemName: offer.symbol)
                    }
                    .font(.headline)
                    Spacer(minLength: .zero)
                    Text(disclosure)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(offer.message)
                    .font(.subheadline)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: metrics.spacing.control) {
                        actions(for: offer)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: .zero) {
                        actions(for: offer)
                    }
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .buttonStyle(.borderless)
            .tint(.primary)
            .padding(metrics.spacing.control)
            .background(.quaternary, in: .rect(cornerRadius: metrics.cornerRadius.surface))
        }
    }

    /// Supply the eligible offers, last saved entitlement and localized labels from the app.
    /// The selection is stable for this view identity while the ordered offers stay the same.
    public init(
        ads: [MHHouseAd],
        hasSavedSubscription: Bool,
        disclosure: LocalizedStringResource,
        reportTitle: LocalizedStringResource,
        reportURL: URL
    ) {
        self.ads = ads
        self.hasSavedSubscription = hasSavedSubscription
        self.disclosure = disclosure
        self.reportTitle = reportTitle
        self.reportURL = reportURL
    }

    static func isEligible(status: MHPremiumStatus, hasSavedSubscription: Bool) -> Bool {
        status == .inactive && !hasSavedSubscription
    }

    static func selection(
        from ads: [MHHouseAd],
        draw: UInt,
        status: MHPremiumStatus,
        hasSavedSubscription: Bool
    ) -> MHHouseAd? {
        guard isEligible(status: status, hasSavedSubscription: hasSavedSubscription), !ads.isEmpty else {
            return nil
        }
        return ads[Int(draw % UInt(ads.count))]
    }

    @ViewBuilder
    private func actions(for offer: MHHouseAd) -> some View {
        let height = metrics.layout.control.minimumTouchTarget
        switch offer.action {
        case .open(let url):
            Link(destination: url) {
                Label(offer.actionTitle, systemImage: "arrow.up.right")
                    .frame(minHeight: height)
            }
        case .share(let url):
            ShareLink(item: url) {
                Label(offer.actionTitle, systemImage: "square.and.arrow.up")
                    .frame(minHeight: height)
            }
        }
        Link(destination: reportURL) {
            Text(reportTitle)
                .font(.footnote)
                .underline()
                .frame(minHeight: height)
        }
    }
}
