import Foundation

public struct ConfigFileStore {
    public let configURL: URL
    private let fileManager: FileManager
    private let validator: ConfigValidator
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(
        configURL: URL,
        fileManager: FileManager = .default,
        validator: ConfigValidator = ConfigValidator()
    ) {
        self.configURL = configURL
        self.fileManager = fileManager
        self.validator = validator

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        self.encoder = encoder
        self.decoder = JSONDecoder()
    }

    public init(
        pathResolver: ConfigPathResolver = ConfigPathResolver(),
        fileManager: FileManager = .default,
        validator: ConfigValidator = ConfigValidator()
    ) throws {
        try self.init(
            configURL: pathResolver.resolveConfigURL(),
            fileManager: fileManager,
            validator: validator
        )
    }

    /// Loads the config, creating an empty one if there is no file yet.
    public func load() throws -> MacNKeysConfig {
        try createDefaultConfigIfMissing()
        return try loadSnapshot().config
    }

    /// Loads an existing config with the revision needed to save over it safely.
    public func loadSnapshot() throws -> ConfigSnapshot {
        guard fileManager.fileExists(atPath: configURL.path) else {
            throw missingFileError()
        }

        let data = try Data(contentsOf: configURL)
        let config: MacNKeysConfig

        do {
            config = try decoder.decode(MacNKeysConfig.self, from: data)
        } catch let error as DecodingError {
            throw ConfigError.invalidJSON(error)
        }

        try validator.validate(config)
        return ConfigSnapshot(config: config, revision: ConfigRevision(contents: data))
    }

    public func save(_ config: MacNKeysConfig) throws {
        try write(encoded(config))
    }

    /// Saves only if the file still has the contents of `revision`. Fields MacNKeys does not know are kept.
    public func save(_ config: MacNKeysConfig, replacing revision: ConfigRevision) throws -> ConfigRevision {
        let data = keepingUnknownFields(of: revision.contents, in: try encoded(config), config: config)
        guard let contents = try? Data(contentsOf: configURL), contents == revision.contents else {
            throw ConfigError.changedOnDisk
        }

        try write(data)
        return ConfigRevision(contents: data)
    }

    public func createDefaultConfigIfMissing() throws {
        guard !fileManager.fileExists(atPath: configURL.path) else {
            return
        }

        guard !isSymlink else {
            throw missingFileError()
        }

        try fileManager.createDirectory(
            at: configURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        // Not atomic, because an atomic write would replace a file that appeared since the check.
        try encoded(.defaultConfig).write(to: ResolvedConfigPath(configURL).target, options: .withoutOverwriting)
    }

    private func keepingUnknownFields(of original: Data, in updated: Data, config: MacNKeysConfig) -> Data {
        guard
            let known = try? encoder.encode(decoder.decode(MacNKeysConfig.self, from: original)),
            let merged = UnknownConfigFields.carried(from: original, known: known, into: updated),
            (try? decoder.decode(MacNKeysConfig.self, from: merged)) == config
        else {
            return updated
        }

        return merged
    }

    private var isSymlink: Bool {
        (try? fileManager.destinationOfSymbolicLink(atPath: configURL.path)) != nil
    }

    private func missingFileError() -> ConfigError {
        isSymlink ? .brokenSymlink(configURL.path) : .missingFile(configURL.path)
    }

    private func encoded(_ config: MacNKeysConfig) throws -> Data {
        try validator.validate(config)
        return try encoder.encode(config)
    }

    /// An atomic write renames over its destination, so it has to target the file behind any symlink.
    private func write(_ data: Data) throws {
        try data.write(to: ResolvedConfigPath(configURL).target, options: .atomic)
    }
}

public struct ConfigSnapshot: Equatable, Sendable {
    public let config: MacNKeysConfig
    public let revision: ConfigRevision
}

/// Identifies the exact file contents a config was loaded from or saved as.
public struct ConfigRevision: Equatable, Sendable {
    fileprivate let contents: Data
}
