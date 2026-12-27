import Foundation
import Testing

@testable import MHHouseAds

struct MHHouseAdCatalogTests {
    private let fixture = """
    {"schemaVersion":1,"defaultLanguage":"en","items":[
        {"name":"Reader","appStoreID":1,"systemImage":"book","platforms":["iOS","macOS"],
         "action":"open","localizations":{"en":"Read","ja":"読む","zh-Hans":"阅读"}},
        {"name":"Notes","appStoreID":2,"systemImage":"macbook","platforms":["iOS"],
         "action":"share","localizations":{"en":"Share"},
         "startsAt":"2026-01-01T00:00:00Z","endsAt":"2026-01-02T00:00:00Z"}
    ]}
    """

    @Test
    func includesOnlyOtherAppsAndOwnCrossPlatformOffers() throws {
        let feed = try MHHouseAdCatalog.decode(Data(fixture.utf8))
        let start = try #require(feed.boundaries.first)
        let end = try #require(feed.boundaries.last)
        func offers(_ app: Int, _ platform: MHHouseAdCatalog.Platform, _ date: Date) -> [MHHouseAd] {
            let configuration = MHHouseAdConfiguration(catalogURL: .temporaryDirectory, appStoreID: app)
            return configuration.offers(
                in: feed,
                platform: platform,
                at: date,
                locale: Locale(identifier: "ja_JP"),
                titles: ("Open", "Share")
            )
        }
        let visible = offers(2, .mobile, start)
        #expect(visible.map(\.name) == ["Reader", "Notes"])
        #expect(offers(1, .mobile, start).isEmpty)
        #expect(offers(2, .desktop, start).map(\.name) == ["Reader"])
        #expect(offers(2, .mobile, start.addingTimeInterval(-1)).count == 1)
        #expect(offers(2, .mobile, end).count == 1)
        let first = try #require(visible.first)
        let last = try #require(visible.last)
        #expect(String(localized: first.message) == "読む")
        #expect(String(localized: last.message) == "Share")
        guard case .open(let openURL) = first.action, case .share(let shareURL) = last.action else {
            Issue.record("Unexpected catalog actions")
            return
        }
        #expect(openURL.absoluteString == "https://apps.apple.com/app/id1")
        #expect(shareURL.absoluteString == "https://apps.apple.com/app/id2")
    }

    @Test
    func preservesLargeStoreIDsWhenSelectingWatchOffers() throws {
        let data = """
        {"schemaVersion":1,"defaultLanguage":"en","items":[
            {"name":"Reader","appStoreID":6000000001,"systemImage":"book","platforms":["watchOS"],
             "action":"open","localizations":{"en":"Read"}},
            {"name":"Notes","appStoreID":6000000002,"systemImage":"note","platforms":["watchOS"],
             "action":"share","localizations":{"en":"Share"}}
        ]}
        """
        let host: Int64 = 6_000_000_002
        let configuration = MHHouseAdConfiguration(catalogURL: .temporaryDirectory, appStoreID: host)
        let offers = configuration.offers(
            in: try MHHouseAdCatalog.decode(Data(data.utf8)),
            platform: .watch,
            at: .now,
            locale: .init(identifier: "en"),
            titles: ("Open", "Share")
        )
        guard case .open(let other) = offers.first?.action, case .share(let own) = offers.last?.action else {
            Issue.record("Expected both watch offers")
            return
        }
        #expect(other.absoluteString == "https://apps.apple.com/app/id6000000001")
        #expect(own.absoluteString == "https://apps.apple.com/app/id6000000002")
    }

    @Test(arguments: [UInt64.zero, UInt64.max])
    func rejectsInvalidHostBeforeReadingCatalog(_ host: UInt64) async {
        let configuration = MHHouseAdConfiguration(catalogURL: .temporaryDirectory, appStoreID: host)
        await #expect(throws: URLError.self) {
            _ = try await configuration.load(session: .shared)
        }
    }

    @Test
    func respectsScriptAndUsesDefaultLanguageForMissingTranslations() throws {
        let catalog = try MHHouseAdCatalog.decode(Data(fixture.utf8))
        let item = try #require(catalog.items.first)
        #expect(item.message(locale: .init(identifier: "zh_CN"), fallback: "en") == "阅读")
        #expect(item.message(locale: .init(identifier: "fr"), fallback: "en") == "Read")
    }

    @Test(arguments: [
        ("schemaVersion\":1", "schemaVersion\":2"),
        ("appStoreID\":1", "appStoreID\":0"),
        ("\"open\"", "\"other\""),
        ("\"iOS\"", "\"other\""),
        ("2026-01-02", "2025-12-31"),
        ("\"Read\"", "\"  \""),
        ("\"en\"", "\"\"")
    ])
    func rejectsInvalidCatalog(original: String, replacement: String) {
        let invalid = fixture.replacingOccurrences(of: original, with: replacement)
        #expect(throws: (any Error).self) {
            try MHHouseAdCatalog.decode(Data(invalid.utf8))
        }
    }

    @Test
    func readsLocalCatalogAndAcceptsEmptyReplacement() async throws {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try Data(fixture.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let config = MHHouseAdConfiguration(catalogURL: url, appStoreID: 1)
        let first = try await config.load(session: .shared)
        #expect(first.items.count == 2)
        try Data(#"{"schemaVersion":1,"defaultLanguage":"en","items":[]}"#.utf8).write(to: url)
        let next = try await config.load(session: .shared)
        #expect(next.items.isEmpty)
    }

    @Test
    func verifiesHTTPResponseBeforeDecoding() async throws {
        let options = URLSessionConfiguration.ephemeral
        options.protocolClasses = [CatalogURLProtocol.self]
        let session = URLSession(configuration: options)
        defer { session.invalidateAndCancel() }
        let url = try #require(URL(string: "https://example.invalid/catalog"))
        let catalog = try await MHHouseAdConfiguration(catalogURL: url, appStoreID: 1).load(session: session)
        #expect(catalog.items.isEmpty)
        let insecure = try #require(URL(string: "http://example.invalid/catalog"))
        await #expect(throws: URLError.self) {
            _ = try await MHHouseAdConfiguration(catalogURL: insecure, appStoreID: 1).load(session: session)
        }
        let missing = MHHouseAdConfiguration(catalogURL: url.appending(path: "missing"), appStoreID: 1)
        await #expect(throws: MHHouseAdConfiguration.Failure.httpStatus(404)) {
            _ = try await missing.load(session: session)
        }
    }
}
