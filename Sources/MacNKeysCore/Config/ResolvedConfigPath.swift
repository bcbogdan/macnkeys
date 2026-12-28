import Foundation

/// Where a config path really leads once every symlink on the way is followed.
struct ResolvedConfigPath: Equatable {
    /// The file behind all symlinks. It may not exist.
    let target: URL
    /// Directories whose entries decide what the path leads to: the parent of every symlink on the
    /// way, and the parent of the target or of the first missing component.
    let decidingDirectories: Set<String>

    private static let maximumSymlinks = 32

    init(_ url: URL) throws {
        var pending = Self.components(of: url.absoluteURL.path)
        var current = "/"
        var directories = Set<String>()
        var followedSymlinks = 0

        while !pending.isEmpty {
            let component = pending.removeFirst()
            if component == ".." {
                current = (current as NSString).deletingLastPathComponent
                continue
            }

            let next = (current as NSString).appendingPathComponent(component)
            var status = stat()
            guard lstat(next, &status) == 0 else {
                directories.insert(current)
                current = pending.reduce(next) { ($0 as NSString).appendingPathComponent($1) }
                target = URL(fileURLWithPath: current)
                decidingDirectories = directories
                return
            }

            guard status.st_mode & S_IFMT == S_IFLNK else {
                current = next
                continue
            }

            followedSymlinks += 1
            guard followedSymlinks <= Self.maximumSymlinks else {
                throw ConfigError.symlinkLoop(url.path)
            }

            directories.insert(current)
            let destination = try FileManager.default.destinationOfSymbolicLink(atPath: next)
            if destination.hasPrefix("/") {
                current = "/"
            }
            pending = Self.components(of: destination) + pending
        }

        directories.insert((current as NSString).deletingLastPathComponent)
        target = URL(fileURLWithPath: current)
        decidingDirectories = directories
    }

    private static func components(of path: String) -> [String] {
        path.split(separator: "/").map(String.init).filter { $0 != "." }
    }
}
