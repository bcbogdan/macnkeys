import Foundation

public struct KeyRemap: Equatable, Identifiable, Sendable {
    public var id: String
    public var enabled: Bool
    public var from: RemapTrigger
    public var to: RemapKey
    public var device: RemapDeviceSelector
    public var layer: FunctionKeyLayer

    public init(
        id: String,
        enabled: Bool = true,
        from: RemapTrigger,
        to: RemapKey,
        device: RemapDeviceSelector = .all,
        layer: FunctionKeyLayer = .standard
    ) {
        self.id = id
        self.enabled = enabled
        self.from = from
        self.to = to
        self.device = device
        self.layer = layer
    }

    /// Combo rules need an event tap; everything else is handled by `UserKeyMapping`.
    public var isCombo: Bool {
        !from.modifiers.isEmpty
    }
}

extension KeyRemap: Codable {
    private enum CodingKeys: String, CodingKey {
        case id
        case enabled
        case from
        case to
        case device
        case layer
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        from = try container.decode(RemapTrigger.self, forKey: .from)
        to = try container.decode(RemapKey.self, forKey: .to)
        device = try container.decodeIfPresent(RemapDeviceSelector.self, forKey: .device) ?? .all
        layer = try container.decodeIfPresent(FunctionKeyLayer.self, forKey: .layer) ?? .standard
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(enabled, forKey: .enabled)
        try container.encode(from, forKey: .from)
        try container.encode(to, forKey: .to)
        try container.encode(device, forKey: .device)

        if layer != .standard {
            try container.encode(layer, forKey: .layer)
        }
    }
}

/// Which meaning of an F-key a remap replaces.
public enum FunctionKeyLayer: String, Codable, Equatable, Sendable {
    /// The key when it acts as plain F1, F2, and so on.
    case standard
    /// The key when macOS treats the function row as media keys.
    case media
}

/// `capsLock`, or modifiers held with a key such as `cmd+escape`.
public struct RemapTrigger: Hashable, Sendable {
    public var key: RemapKey
    public var modifiers: Set<KeyModifier>

    public init(key: RemapKey, modifiers: Set<KeyModifier> = []) {
        self.key = key
        self.modifiers = modifiers
    }

    public init(rawValue: String) {
        let tokens = rawValue
            .split(separator: "+", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let modifiers = tokens.dropLast().compactMap(KeyModifier.init(rawValue:))

        guard let key = tokens.last, Set(modifiers).count == tokens.count - 1 else {
            self.init(key: RemapKey(rawValue: rawValue))
            return
        }

        self.init(key: RemapKey(rawValue: key), modifiers: Set(modifiers))
    }

    public var rawValue: String {
        (KeyModifier.canonicalOrder.filter { modifiers.contains($0) }.map(\.rawValue) + [key.rawValue])
            .joined(separator: "+")
    }
}

extension RemapTrigger: Codable {
    public init(from decoder: Decoder) throws {
        self.init(rawValue: try decoder.singleValueContainer().decode(String.self))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

public enum RemapDeviceSelector: Hashable, Sendable {
    case all
    /// Matches the hardware flag, because recent Macs report vendor and product ID 0 for their own keyboard.
    case builtIn
    case device(vendorID: Int, productID: Int, name: String?)

    public static func == (lhs: RemapDeviceSelector, rhs: RemapDeviceSelector) -> Bool {
        switch (lhs, rhs) {
        case (.all, .all), (.builtIn, .builtIn):
            return true
        case (.device(let lhsVendor, let lhsProduct, _), .device(let rhsVendor, let rhsProduct, _)):
            return lhsVendor == rhsVendor && lhsProduct == rhsProduct
        default:
            return false
        }
    }

    public func hash(into hasher: inout Hasher) {
        switch self {
        case .all:
            hasher.combine(0)
        case .builtIn:
            hasher.combine(1)
        case .device(let vendorID, let productID, _):
            hasher.combine(vendorID)
            hasher.combine(productID)
        }
    }

    public var displayName: String {
        switch self {
        case .all:
            return "All keyboards"
        case .builtIn:
            return "Built-in keyboard"
        case .device(let vendorID, let productID, let name):
            return name ?? "Keyboard \(vendorID):\(productID)"
        }
    }
}

extension RemapDeviceSelector: Codable {
    private enum CodingKeys: String, CodingKey {
        case type
        case vendorId
        case productId
        case name
    }

    private enum SelectorType: String, Codable {
        case all
        case builtIn
        case device
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        switch try container.decode(SelectorType.self, forKey: .type) {
        case .all:
            self = .all
        case .builtIn:
            self = .builtIn
        case .device:
            self = .device(
                vendorID: try container.decode(Int.self, forKey: .vendorId),
                productID: try container.decode(Int.self, forKey: .productId),
                name: try container.decodeIfPresent(String.self, forKey: .name)
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case .all:
            try container.encode(SelectorType.all, forKey: .type)
        case .builtIn:
            try container.encode(SelectorType.builtIn, forKey: .type)
        case .device(let vendorID, let productID, let name):
            try container.encode(SelectorType.device, forKey: .type)
            try container.encode(vendorID, forKey: .vendorId)
            try container.encode(productID, forKey: .productId)
            try container.encodeIfPresent(name, forKey: .name)
        }
    }
}
