import Darwin
import Foundation

extension MHFilePackage {
    /// Coordinates one read, letting the adopter validate the manifest/version before opening assets.
    /// Returned data owns its bytes; no URL or file handle escapes the security scope.
    @preconcurrency
    @concurrent
    public func read(
        at url: URL,
        references: @Sendable (Data) throws -> [Reference]
    ) async throws -> Snapshot {
        let (manifest, files) = try readPackage(at: url, references: references) { reader in
            let data = try reader.data()
            return (data, data.count)
        }
        return .init(manifest: manifest, files: files)
    }

    /// Streams declared assets to private temporary files. Keep the snapshot alive while using its URLs.
    @preconcurrency
    @concurrent
    public func stage(
        at url: URL,
        references: @Sendable (Data) throws -> [Reference]
    ) async throws -> StagedSnapshot {
        try Task.checkCancellation()
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700]
        )
        do {
            let (manifest, files) = try readPackage(at: url, references: references) { reader in
                let file = directory.appending(path: UUID().uuidString)
                return (file, try reader.copy(to: file))
            }
            return .init(manifest: manifest, files: files, directory: directory)
        } catch {
            try? FileManager.default.removeItem(at: directory)
            throw error
        }
    }

    private func readPackage<File>(
        at url: URL,
        references: (Data) throws -> [Reference],
        readAsset: (PackageFileReader) throws -> (File, Int)
    ) throws -> (Data, [String: File]) {
        try Task.checkCancellation()
        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        guard url.isFileURL, !url.path.utf8.contains(0),
              try url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true else {
            throw Failure.invalidPackage
        }
        var coordinationError: NSError?
        var result: Result<(Data, [String: File]), any Error>?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { coordinated in
            result = Result {
                try readCoordinated(at: coordinated, references: references, readAsset: readAsset)
            }
        }
        try Task.checkCancellation()
        if let coordinationError {
            throw coordinationError
        }
        guard let result else {
            throw Failure.invalidPackage
        }
        return try result.get()
    }

    private func readCoordinated<File>(
        at url: URL,
        references: (Data) throws -> [Reference],
        readAsset: (PackageFileReader) throws -> (File, Int)
    ) throws -> (Data, [String: File]) {
        try Task.checkCancellation()
        let directory = open(url.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard directory >= 0 else {
            throw POSIXError(.init(rawValue: errno) ?? .EIO)
        }
        defer { close(directory) }
        let manifest = try PackageFileReader(
            root: directory, path: [manifestName], limit: limits.manifestBytes, reference: nil
        ).data()
        let entries = try references(manifest)
        guard entries.count <= limits.fileCount else {
            throw Failure.limitExceeded
        }
        var files = [String: File]()
        var remaining = limits.totalFileBytes
        for entry in entries {
            try Task.checkCancellation()
            let path = try assetPath(entry.path)
            guard files[entry.path] == nil else {
                throw Failure.invalidPackage
            }
            let limit = min(limits.fileBytes, remaining)
            if let count = entry.byteCount, !(0...limit).contains(count) {
                throw Failure.limitExceeded
            }
            let (file, count) = try readAsset(.init(root: directory, path: path, limit: limit, reference: entry))
            remaining -= count
            files[entry.path] = file
        }
        return (manifest, files)
    }
}
