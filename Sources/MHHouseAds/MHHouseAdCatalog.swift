import Foundation

/// The publisher validator compiles this same Foundation-only decoder.
struct MHHouseAdCatalog: Decodable, Sendable {
    enum Platform: String, Decodable {
        case mobile = "iOS"
        case desktop = "macOS"
        case watch = "watchOS"
    }

    enum Action: String, Decodable {
        case open, share
    }

    struct Item: Decodable, Sendable {
        let name: String
        let appStoreID: Int64
        let systemImage: String
        let platforms: [Platform]
        let action: Action
        let localizations: [String: String]
        let startsAt: Date?
        let endsAt: Date?

        func matches(appID: Int64, platform: Platform, date: Date) -> Bool {
            let targetsHost = action == .share ? appStoreID == appID : appStoreID != appID
            return targetsHost && platforms.contains(platform)
                && (startsAt.map { $0 <= date } ?? true)
                && (endsAt.map { date < $0 } ?? true)
        }

        func message(locale: Locale, fallback: String) -> String? {
            let language = locale.language
            let code = language.languageCode?.identifier
            let script = language.script?.identifier
            let tags = [
                locale.identifier(.bcp47),
                code.flatMap { base in script.map { base + "-" + $0 } },
                code,
                fallback
            ]
            return tags.compactMap(\.self).compactMap { localizations[$0] }.first
        }

        func isValid(defaultLanguage: String) -> Bool {
            guard appStoreID > 0, !platforms.isEmpty,
                  localizations[defaultLanguage] != nil,
                  !([name, systemImage] + localizations.values).contains(where: { value in
                    value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                  }) else {
                return false
            }
            if let startsAt, let endsAt {
                return startsAt < endsAt
            }
            return true
        }
    }

    enum Failure: Error {
        case invalidCatalog
    }

    let schemaVersion: Int
    let defaultLanguage: String
    let items: [Item]

    var boundaries: [Date] {
        items.flatMap { [$0.startsAt, $0.endsAt].compactMap(\.self) }.sorted()
    }

    static func decode(_ data: Data) throws -> Self {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let catalog = try decoder.decode(Self.self, from: data)
        guard catalog.schemaVersion == 1, !catalog.defaultLanguage.isEmpty,
              catalog.items.allSatisfy({ $0.isValid(defaultLanguage: catalog.defaultLanguage) }) else {
            throw Failure.invalidCatalog
        }
        return catalog
    }
}
