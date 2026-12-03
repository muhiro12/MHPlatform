import Foundation
import MHPreferences

/// UserDefaults-backed pending deep-link storage.
public final class MHDeepLinkStore: @unchecked Sendable {
    // Defaults observers may call back into the store synchronously.
    private let lock = NSRecursiveLock()
    private let userDefaults: UserDefaults
    private let key: String

    /// Creates a persistent deep-link store.
    public init(
        userDefaults: UserDefaults,
        key: String
    ) {
        self.userDefaults = userDefaults
        self.key = key
    }

    /// Creates a persistent deep-link store in an explicitly selected defaults domain.
    ///
    /// Uses the same validation as `MHUserDefaultsSelection.resolveUserDefaults()`.
    public convenience init(
        selection: MHUserDefaultsSelection,
        key: String
    ) {
        self.init(
            userDefaults: selection.resolveUserDefaults(),
            key: key
        )
    }

    /// Creates a persistent deep-link store backed by the descriptor's default selection.
    public convenience init(
        key: MHRawStorageDescriptor
    ) {
        self.init(
            selection: key.defaultSelection,
            key: key.storageKey
        )
    }

    /// Persists a pending URL.
    public func ingest(_ url: URL) {
        replacePendingURL(url)
    }

    /// Consumes and clears the latest pending URL.
    public func consumeLatest() -> URL? {
        lock.withLock {
            guard userDefaults.object(forKey: key) != nil else {
                return nil
            }
            let stored = userDefaults.string(forKey: key)
            userDefaults.removeObject(forKey: key)
            return stored.flatMap(URL.init(string:))
        }
    }

    /// Clears any pending URL without consuming it.
    public func clear() {
        replacePendingURL(nil)
    }

    /// Replaces the pending URL, or clears it when `nil` is provided.
    public func replacePendingURL(_ url: URL?) {
        lock.withLock {
            if let url {
                userDefaults.set(url.absoluteString, forKey: key)
            } else {
                userDefaults.removeObject(forKey: key)
            }
        }
    }

    /// Stores a pending URL, or clears the store when `nil` is provided.
    public func setPendingURL(_ url: URL?) async {
        await Task.yield()
        replacePendingURL(url)
    }
}

extension MHDeepLinkStore: MHDeepLinkURLSource {
    /// Consumes and clears the latest pending URL.
    public func consumeLatestURL() async -> URL? {
        await Task.yield()
        return consumeLatest()
    }
}

extension MHDeepLinkStore: MHDeepLinkURLDestination {}

public extension MHDeepLinkStore {
    /// Builds a URL for the route, stores it, and returns the stored URL.
    @discardableResult
    func ingest<Route: MHDeepLinkRoute>(
        _ route: Route,
        using codec: MHDeepLinkCodec<Route>,
        transport: MHDeepLinkTransport? = nil
    ) -> URL? {
        guard let url = codec.handoffURL(for: route, transport: transport) else {
            return nil
        }

        ingest(url)
        return url
    }

    /// Consumes the latest pending URL and parses it into an app-owned route.
    func consumeLatest<Route: MHDeepLinkRoute>(
        using codec: MHDeepLinkCodec<Route>
    ) -> Route? {
        guard let url = consumeLatest() else {
            return nil
        }
        return codec.parse(url)
    }
}
