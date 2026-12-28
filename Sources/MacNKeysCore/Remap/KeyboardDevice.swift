import Foundation

public enum KeyboardLayoutType: Equatable, Sendable {
    case ansi
    case iso
    case jis
}

public struct KeyboardDevice: Equatable, Identifiable, Sendable {
    public var id: UInt64 { registryID }
    public var registryID: UInt64
    public var vendorID: Int
    public var productID: Int
    public var name: String
    public var isBuiltIn: Bool
    public var layout: KeyboardLayoutType?
    /// The driver's F-key to media-key translation, which macOS applies before `UserKeyMapping`.
    public var functionKeyMap: [HIDUsage: HIDUsage]

    public init(
        registryID: UInt64,
        vendorID: Int,
        productID: Int,
        name: String,
        isBuiltIn: Bool,
        layout: KeyboardLayoutType? = nil,
        functionKeyMap: [HIDUsage: HIDUsage] = [:]
    ) {
        self.registryID = registryID
        self.vendorID = vendorID
        self.productID = productID
        self.name = name
        self.isBuiltIn = isBuiltIn
        self.layout = layout
        self.functionKeyMap = functionKeyMap
    }

    /// Parses the driver's flat `from,to,from,to` list, whose values pack a 16-bit page and a 16-bit usage.
    public static func parseFunctionKeyMap(_ string: String) -> [HIDUsage: HIDUsage] {
        let usages = string.split(separator: ",").compactMap { token -> HIDUsage? in
            let digits = token.trimmingCharacters(in: .whitespaces).dropFirst(2)
            return UInt32(digits, radix: 16).map { HIDUsage(page: $0 >> 16, usage: $0 & 0xFFFF) }
        }

        return stride(from: 0, to: usages.count - 1, by: 2).reduce(into: [:]) { map, index in
            map[usages[index]] = usages[index + 1]
        }
    }
}

public struct KeyMapping: Hashable, Codable, Sendable {
    public var source: HIDUsage
    public var destination: HIDUsage

    public init(source: HIDUsage, destination: HIDUsage) {
        self.source = source
        self.destination = destination
    }

    private enum CodingKeys: String, CodingKey {
        case source
        case destination
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        source = HIDUsage(mappingValue: try container.decode(UInt64.self, forKey: .source))
        destination = HIDUsage(mappingValue: try container.decode(UInt64.self, forKey: .destination))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(source.mappingValue, forKey: .source)
        try container.encode(destination.mappingValue, forKey: .destination)
    }

    /// Without Input Monitoring, macOS stores a mapping that touches character keys but silently ignores all of it.
    /// Apple does not publish the exact key list, so this errs towards asking for permission.
    public var requiresInputMonitoring: Bool {
        [source, destination].contains { usage in
            guard usage.page == 0x07 else {
                return false
            }

            switch usage.usage {
            case 0x39...0x45, 0x68...0x73, 0xE0...0xE7:
                return false
            default:
                return true
            }
        }
    }
}
