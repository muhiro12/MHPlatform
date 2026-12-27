import Foundation
import MHLogging
import Testing

@testable import MHHouseAds

@MainActor
struct MHHouseAdStoreTests {
    private let empty = Data(#"{"schemaVersion":1,"defaultLanguage":"en","items":[]}"#.utf8)

    @Test
    func expiresVisibleOfferWithoutAnotherLoad() async {
        let store = MHHouseAdStore()
        let end = store.selectionDate.addingTimeInterval(0.05)
        let item = MHHouseAdCatalog.Item(
            name: "Reader",
            appStoreID: 1,
            systemImage: "book",
            platforms: [.mobile],
            action: .open,
            localizations: ["en": "Read"],
            startsAt: nil,
            endsAt: end
        )
        #expect(item.matches(appID: 2, platform: .mobile, date: store.selectionDate))
        await store.followSchedule([end])
        #expect(Date.now >= end)
        #expect(!item.matches(appID: 2, platform: .mobile, date: store.selectionDate))
    }

    @Test
    func invalidReplacementClearsCatalogAndLogsOnlyTheReason() async throws {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try empty.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let config = MHHouseAdConfiguration(catalogURL: url, appStoreID: 1)
        let logs = MHLoggerFactory()
        let logger = logs.logger(category: "HouseAds")
        let store = MHHouseAdStore(session: .shared)
        await store.refresh(config, failureLogger: logger)
        #expect(store.catalog(for: config)?.items.isEmpty == true)
        #expect(store.catalog(for: .init(catalogURL: url, appStoreID: 2)) == nil)
        try Data("invalid fixture".utf8).write(to: url)
        await store.refresh(config, failureLogger: logger)
        #expect(store.catalog(for: config) == nil)
        let events = await logs.store.events()
        #expect(events.map(\.message) == ["house_ads.catalog_failed"])
        #expect(events.first?.metadata == ["reason": "invalid_catalog"])
    }

    @Test
    func cancellationKeepsPriorCatalogAndMissingFixtureClearsItSilently() async throws {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try empty.write(to: url)
        let config = MHHouseAdConfiguration(catalogURL: url, appStoreID: 1)
        let logs = MHLoggerFactory()
        let logger = logs.logger()
        let store = MHHouseAdStore(session: .shared)
        await store.refresh(config, failureLogger: logger)
        try FileManager.default.removeItem(at: url)
        let request = Task {
            await store.refresh(config, failureLogger: logger)
        }
        request.cancel()
        await request.value
        #expect(store.catalog(for: config) != nil)
        await store.refresh(config, failureLogger: logger)
        #expect(store.catalog(for: config) == nil)
        #expect(await logs.store.events().isEmpty)
    }

    @Test
    func distinguishesTransportAndHTTPFailuresWithoutLoggingDestinations() async throws {
        let options = URLSessionConfiguration.ephemeral
        options.protocolClasses = [CatalogURLProtocol.self]
        let session = URLSession(configuration: options)
        defer { session.invalidateAndCancel() }
        let store = MHHouseAdStore(session: session)
        let logs = MHLoggerFactory()
        let url = try #require(URL(string: "https://example.invalid"))
        for path in ["missing", "offline"] {
            let config = MHHouseAdConfiguration(catalogURL: url.appending(path: path), appStoreID: 1)
            await store.refresh(config, failureLogger: logs.logger())
            #expect(store.catalog(for: config) == nil)
        }
        let events = await logs.store.events()
        #expect(events.map(\.metadata) == [
            ["reason": "http", "status": "404"],
            ["reason": "transport", "code": String(URLError.notConnectedToInternet.rawValue)]
        ])
    }
}
