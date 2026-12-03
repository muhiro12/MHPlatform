import Foundation
import MHRemoteUpdate
import Observation

/// Holds the last delivered announcement section in memory for an app or window.
@preconcurrency
@MainActor
@Observable
public final class MHAnnouncementStore {
    private let maximumAge: TimeInterval?
    private var latest: MHRemoteConfigResponse<MHAnnouncementFeed?>?

    /// Retained content can be empty or past the app's chosen maximum age.
    public var hasFeed: Bool {
        latest?.value != nil
    }

    /// Pass an exclusive age limit in seconds, or nil to retain the feed for this store's lifetime.
    public init(maximumAge: TimeInterval? = nil) {
        self.maximumAge = maximumAge
    }

    /// A missing or invalid section clears the previous feed. The original fetch time determines its age.
    public func receive(_ response: MHRemoteConfigResponse<MHRemoteConfigSection<MHAnnouncementFeed>>) {
        latest = response.map { section in
            try? section.get()
        }
    }

    /// Evaluates visibility at presentation time, preferring regional variants of the active app language.
    public func visibleAnnouncements(
        installedVersion: MHAppVersion?,
        at date: Date = .now,
        appLanguage: String? = nil,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> [MHAnnouncement] {
        guard let latest, let feed = latest.value else {
            return []
        }
        if let maximumAge {
            let age = date.timeIntervalSince(latest.fetchedAt)
            guard age >= 0, age < maximumAge else {
                return []
            }
        }
        var languages = preferredLanguages
        if let appLanguage {
            let active = Locale.Language(identifier: appLanguage)
            let matching = preferredLanguages.filter { identifier in
                let language = Locale.Language(identifier: identifier)
                return language.languageCode == active.languageCode && language.script == active.script
                    && (active.region == nil || language.region == active.region)
            }
            languages = matching + [appLanguage] + preferredLanguages
        }
        return feed.visibleAnnouncements(installedVersion: installedVersion, at: date, preferredLanguages: languages)
    }
}
