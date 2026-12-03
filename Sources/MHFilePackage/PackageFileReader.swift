import CryptoKit
import Darwin
import Foundation

struct PackageFileReader {
    let root: Int32
    let path: [String]
    let limit: Int
    let reference: MHFilePackage.Reference?

    func data() throws -> Data {
        var bytes = Data()
        _ = try read { bytes.append($0) }
        return bytes
    }

    func copy(to file: URL) throws -> Int {
        let descriptor = open(file.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, mode_t(0o600))
        guard descriptor >= 0 else {
            throw POSIXError(.init(rawValue: errno) ?? .EIO)
        }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        let count = try read { try handle.write(contentsOf: $0) }
        try handle.close()
        return count
    }

    // Resolve each component relative to an open directory. A rename cannot redirect
    // a later open through a previously checked symlink.
    private func read(_ consume: (Data) throws -> Void) throws -> Int {
        var descriptor = dup(root)
        guard descriptor >= 0 else {
            throw POSIXError(.init(rawValue: errno) ?? .EIO)
        }
        defer { close(descriptor) }
        for (index, name) in path.enumerated() {
            let flags = O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK
            let child = openat(descriptor, name, index == path.count - 1 ? flags : flags | O_DIRECTORY)
            guard child >= 0 else {
                throw POSIXError(.init(rawValue: errno) ?? .EIO)
            }
            close(descriptor)
            descriptor = child
        }
        var metadata = stat()
        guard fstat(descriptor, &metadata) == 0, metadata.st_mode & S_IFMT == S_IFREG else {
            throw MHFilePackage.Failure.invalidPackage
        }
        guard metadata.st_size <= limit else {
            throw MHFilePackage.Failure.limitExceeded
        }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: false)
        return try readChunks(from: handle, consume: consume)
    }

    private func readChunks(from handle: FileHandle, consume: (Data) throws -> Void) throws -> Int {
        let chunkSize = 65_536
        var count = 0
        var digest = reference?.sha256 == nil ? nil : SHA256()
        while true {
            try Task.checkCancellation()
            let remaining = limit - count
            let size = remaining >= chunkSize ? chunkSize : remaining + 1
            let received = try autoreleasepool {
                guard let chunk = try handle.read(upToCount: size), !chunk.isEmpty else {
                    return 0
                }
                guard chunk.count <= remaining else {
                    throw MHFilePackage.Failure.limitExceeded
                }
                try consume(chunk)
                digest?.update(data: chunk)
                return chunk.count
            }
            if received == 0 {
                break
            }
            count += received
        }
        if let expected = reference?.byteCount, expected != count {
            throw MHFilePackage.Failure.integrityMismatch
        }
        if let expected = reference?.sha256, let digest, Data(digest.finalize()) != expected {
            throw MHFilePackage.Failure.integrityMismatch
        }
        return count
    }
}
