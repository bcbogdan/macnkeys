import Carbon
import Foundation
import IOKit.hid
import IOKit.hidsystem

@MainActor
public protocol KeyMappingBackend: AnyObject {
    func keyboards() throws -> [KeyboardDevice]
    func mapping(for registryID: UInt64) throws -> [KeyMapping]
    /// Replaces the keyboard's whole `UserKeyMapping`. An empty list clears it.
    func setMapping(_ mappings: [KeyMapping], for registryID: UInt64) throws
}

public enum KeyMappingError: LocalizedError, Equatable, Sendable {
    case eventSystemUnavailable
    case keyboardNotFound
    case rejected
    case notStored
    case inputMonitoringRequired

    public var errorDescription: String? {
        switch self {
        case .eventSystemUnavailable:
            return "The macOS keyboard system could not be reached."
        case .keyboardNotFound:
            return "The keyboard is no longer connected."
        case .rejected:
            return "macOS rejected the key mapping."
        case .notStored:
            return "macOS did not keep the key mapping."
        case .inputMonitoringRequired:
            return "Input Monitoring permission is needed to remap character keys."
        }
    }
}

/// Uses the public HID event system client from TN2450. Mappings outlive this process.
@MainActor
public final class HIDKeyMappingBackend: KeyMappingBackend {
    public init() {}

    public func keyboards() throws -> [KeyboardDevice] {
        let keyboardTypes = Self.savedKeyboardTypes()
        return try services().compactMap { service in
            guard
                IOHIDServiceClientConformsTo(
                    service,
                    UInt32(kHIDPage_GenericDesktop),
                    UInt32(kHIDUsage_GD_Keyboard)
                ) != 0,
                let registryID = Self.registryID(of: service)
            else {
                return nil
            }

            let name = Self.property(kIOHIDProductKey, of: service) as? String ?? "Keyboard"
            guard !name.hasPrefix("Karabiner") else {
                return nil
            }

            let vendorID = Self.property(kIOHIDVendorIDKey, of: service) as? Int ?? 0
            let productID = Self.property(kIOHIDProductIDKey, of: service) as? Int ?? 0
            let functionKeyMap = Self.registryProperty("FnFunctionUsageMap", registryID: registryID) as? String
            return KeyboardDevice(
                registryID: registryID,
                vendorID: vendorID,
                productID: productID,
                name: name,
                isBuiltIn: Self.property(kIOHIDBuiltInKey, of: service) as? Bool ?? false,
                layout: Self.driverLayout(registryID: registryID)
                    ?? Self.savedLayout(vendorID: vendorID, productID: productID, types: keyboardTypes),
                functionKeyMap: functionKeyMap.map(KeyboardDevice.parseFunctionKeyMap) ?? [:]
            )
        }
    }

    public func mapping(for registryID: UInt64) throws -> [KeyMapping] {
        let value = Self.property(kIOHIDUserKeyUsageMapKey, of: try service(registryID))
        let entries = value as? [[String: Any]] ?? []
        return entries.compactMap { entry in
            guard
                let source = entry[kIOHIDKeyboardModifierMappingSrcKey] as? NSNumber,
                let destination = entry[kIOHIDKeyboardModifierMappingDstKey] as? NSNumber
            else {
                return nil
            }

            return KeyMapping(
                source: HIDUsage(mappingValue: source.uint64Value),
                destination: HIDUsage(mappingValue: destination.uint64Value)
            )
        }
    }

    public func setMapping(_ mappings: [KeyMapping], for registryID: UInt64) throws {
        let entries = mappings.map { mapping in
            [
                kIOHIDKeyboardModifierMappingSrcKey: NSNumber(value: mapping.source.mappingValue),
                kIOHIDKeyboardModifierMappingDstKey: NSNumber(value: mapping.destination.mappingValue)
            ]
        }

        guard IOHIDServiceClientSetProperty(
            try service(registryID),
            kIOHIDUserKeyUsageMapKey as CFString,
            entries as CFArray
        ) else {
            throw KeyMappingError.rejected
        }
    }

    private lazy var client = IOHIDEventSystemClientCreateSimpleClient(kCFAllocatorDefault)

    private func services() throws -> [IOHIDServiceClient] {
        guard let services = IOHIDEventSystemClientCopyServices(client) as? [IOHIDServiceClient] else {
            throw KeyMappingError.eventSystemUnavailable
        }

        return services
    }

    private func service(_ registryID: UInt64) throws -> IOHIDServiceClient {
        guard let service = try services().first(where: { Self.registryID(of: $0) == registryID }) else {
            throw KeyMappingError.keyboardNotFound
        }

        return service
    }

    private static func registryID(of service: IOHIDServiceClient) -> UInt64? {
        (IOHIDServiceClientGetRegistryID(service) as? NSNumber)?.uint64Value
    }

    private static func property(_ key: String, of service: IOHIDServiceClient) -> Any? {
        IOHIDServiceClientCopyProperty(service, key as CFString)
    }

    private static func registryProperty(_ key: String, registryID: UInt64) -> Any? {
        let entry = IOServiceGetMatchingService(kIOMainPortDefault, IORegistryEntryIDMatching(registryID))
        guard entry != IO_OBJECT_NULL else {
            return nil
        }

        defer { IOObjectRelease(entry) }
        return IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    private static func driverLayout(registryID: UInt64) -> KeyboardLayoutType? {
        switch registryProperty("StandardType", registryID: registryID) as? Int {
        case 0:
            return .ansi
        case 1:
            return .iso
        case 2:
            return .jis
        default:
            return nil
        }
    }

    /// Third-party keyboards have no driver layout; Keyboard Setup Assistant saves the user's answer here,
    /// keyed by `productID-vendorID-countryCode`.
    private static func savedKeyboardTypes() -> [String: Int] {
        let plist = NSDictionary(contentsOfFile: "/Library/Preferences/com.apple.keyboardtype.plist")
        return plist?["keyboardtype"] as? [String: Int] ?? [:]
    }

    private static func savedLayout(vendorID: Int, productID: Int, types: [String: Int]) -> KeyboardLayoutType? {
        guard let type = types.first(where: { $0.key.hasPrefix("\(productID)-\(vendorID)-") })?.value else {
            return nil
        }

        switch Int(KBGetLayoutType(Int16(truncatingIfNeeded: type))) {
        case kKeyboardANSI:
            return .ansi
        case kKeyboardISO:
            return .iso
        case kKeyboardJIS:
            return .jis
        default:
            return nil
        }
    }
}
