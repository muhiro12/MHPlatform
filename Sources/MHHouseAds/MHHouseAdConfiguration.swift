import Foundation

/// A shared promotion catalog and the identity of the app displaying it.
public struct MHHouseAdConfiguration: Hashable, Sendable {
    enum Failure: Error, Equatable {
        case httpStatus(Int)
    }

    private static let success = 200
    private let catalogURL: URL
    private let appStoreID: Int64

    /// Pass a trusted HTTPS catalog endpoint or a local file for offline testing.
    /// Use a positive ID representable as an Int64. On watchOS, declare large IDs as Int64.
    public init(catalogURL: URL, appStoreID: some BinaryInteger) {
        self.catalogURL = catalogURL
        self.appStoreID = Int64(exactly: appStoreID) ?? 0
    }

    @concurrent
    func load(session: URLSession) async throws -> MHHouseAdCatalog {
        try Task.checkCancellation()
        guard appStoreID > 0 else {
            throw URLError(.badURL)
        }
        if catalogURL.isFileURL {
            return try MHHouseAdCatalog.decode(Data(contentsOf: catalogURL))
        }
        guard catalogURL.scheme == "https", catalogURL.host?.isEmpty == false else {
            throw URLError(.badURL)
        }
        let (data, response) = try await session.data(from: catalogURL)
        guard let http = response as? HTTPURLResponse, http.url?.scheme == "https" else {
            throw URLError(.badServerResponse)
        }
        guard http.statusCode == Self.success else {
            throw Failure.httpStatus(http.statusCode)
        }
        return try MHHouseAdCatalog.decode(data)
    }

    func offers(
        in catalog: MHHouseAdCatalog,
        platform: MHHouseAdCatalog.Platform,
        at date: Date,
        locale: Locale,
        titles: (open: LocalizedStringResource, share: LocalizedStringResource)
    ) -> [MHHouseAd] {
        catalog.items.compactMap { item in
            guard item.matches(appID: appStoreID, platform: platform, date: date),
                  let message = item.message(locale: locale, fallback: catalog.defaultLanguage),
                  let url = URL(string: "https://apps.apple.com/app/id\(item.appStoreID)") else {
                return nil
            }
            return MHHouseAd(
                name: item.name,
                systemImage: item.systemImage,
                message: "\(message)",
                actionTitle: item.action == .share ? titles.share : titles.open,
                action: item.action == .share ? .share(url) : .open(url)
            )
        }
    }
}
