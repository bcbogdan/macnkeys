import Foundation
@testable import MacNKeysCore

@MainActor
final class FakeKeyMappingBackend: KeyMappingBackend {
    var devices: [KeyboardDevice] = []
    var stored: [UInt64: [KeyMapping]] = [:]
    var rejectedIDs: Set<UInt64> = []
    var listError: Error?
    private(set) var writes: [(id: UInt64, mappings: [KeyMapping])] = []
    var onWrite: (() -> Void)?

    func keyboards() throws -> [KeyboardDevice] {
        if let listError { throw listError }
        return devices
    }

    func mapping(for registryID: UInt64) throws -> [KeyMapping] {
        guard devices.contains(where: { $0.registryID == registryID }) else {
            throw KeyMappingError.keyboardNotFound
        }
        return stored[registryID] ?? []
    }

    func setMapping(_ mappings: [KeyMapping], for registryID: UInt64) throws {
        onWrite?()
        guard !rejectedIDs.contains(registryID) else {
            throw KeyMappingError.rejected
        }
        writes.append((registryID, mappings))
        stored[registryID] = mappings
    }
}

final class InMemorySnapshotStore: KeyMappingSnapshotStore {
    var snapshot: KeyMappingSnapshot?
    var saveError: Error?

    func load() throws -> KeyMappingSnapshot? {
        snapshot
    }

    func save(_ snapshot: KeyMappingSnapshot?) throws {
        if let saveError { throw saveError }
        self.snapshot = snapshot
    }
}

@MainActor
final class FakeComboBackend: ComboRemapBackend {
    private(set) var isRunning = false
    private(set) var startedRules: [[ComboRule]] = []
    private(set) var releaseCount = 0
    var startError: Error?

    func start(rules: [ComboRule]) throws {
        if let startError { throw startError }
        isRunning = true
        startedRules.append(rules)
    }

    func stop() {
        isRunning = false
    }

    func releaseHeldModifiers() {
        releaseCount += 1
    }
}

@MainActor
final class FakeKeyboardMonitor: KeyboardChangeMonitoring {
    var onChange: (() -> Void)?
    var onInterruption: (() -> Void)?
    var onAccessibilityChange: (() -> Void)?
    private(set) var isRunning = false

    func start() { isRunning = true }
    func stop() { isRunning = false }
}

@MainActor
final class FakeRemapEnvironment: RemapEnvironment {
    var isAccessibilityGranted = true
    var canRemapCharacters = true
    var usesStandardFunctionKeys = false
    var isKarabinerRunning = false
    var hasBrokenKeyMapping = false

    func requestAccessibility() {}
    func requestInputMonitoring() {}
}

enum RemapFixtures {
    static let f7Usage = HIDUsage(page: 0x07, usage: 0x40)
    static let rewindUsage = HIDUsage(page: 0x0C, usage: 0xB4)

    static func builtIn(layout: KeyboardLayoutType = .iso) -> KeyboardDevice {
        KeyboardDevice(
            registryID: 1,
            vendorID: 0,
            productID: 0,
            name: "Apple Internal Keyboard / Trackpad",
            isBuiltIn: true,
            layout: layout,
            functionKeyMap: [f7Usage: rewindUsage]
        )
    }

    static let logitech = KeyboardDevice(
        registryID: 2, vendorID: 1133, productID: 45929, name: "Logitech", isBuiltIn: false, layout: .ansi
    )

    static let olderMac = KeyboardDevice(
        registryID: 3, vendorID: 1452, productID: 834, name: "Older Mac", isBuiltIn: true, layout: .ansi
    )

    static func remap(
        _ from: String,
        _ to: String,
        device: RemapDeviceSelector = .all,
        layer: FunctionKeyLayer = .standard,
        id: String? = nil
    ) -> KeyRemap {
        KeyRemap(
            id: id ?? "\(from)-\(to)",
            from: RemapTrigger(rawValue: from),
            to: RemapKey(rawValue: to),
            device: device,
            layer: layer
        )
    }

    static func mapping(_ from: String, _ to: String) -> KeyMapping {
        KeyMapping(source: RemapKey(rawValue: from).usage!, destination: RemapKey(rawValue: to).usage!)
    }

    static let karabinerJSON = Data(#"""
    {
      "profiles": [
        { "name": "Unused", "simple_modifications": [
          { "from": { "key_code": "a" }, "to": [{ "key_code": "b" }] }
        ] },
        {
          "name": "Default profile",
          "selected": true,
          "complex_modifications": { "rules": [ {
            "description": "Change Cmd+Esc to Ctrl",
            "manipulators": [ {
              "from": { "key_code": "escape", "modifiers": { "mandatory": ["command"] } },
              "to": [{ "key_code": "left_control" }],
              "type": "basic"
            } ]
          } ] },
          "devices": [
            {
              "identifiers": { "is_keyboard": true, "product_id": 834, "vendor_id": 1452 },
              "simple_modifications": [
                { "from": { "apple_vendor_top_case_key_code": "keyboard_fn" }, "to": [{ "key_code": "left_control" }] },
                { "from": { "key_code": "left_control" }, "to": [{ "apple_vendor_top_case_key_code": "keyboard_fn" }] }
              ]
            },
            {
              "fn_function_keys": [
                { "from": { "key_code": "f7" }, "to": [{ "consumer_key_code": "scan_previous_track" }] }
              ],
              "identifiers": { "is_keyboard": true, "product_id": 45929, "vendor_id": 1133 }
            },
            {
              "identifiers": { "is_keyboard": true },
              "simple_modifications": [
                { "from": { "apple_vendor_top_case_key_code": "keyboard_fn" }, "to": [{ "key_code": "left_control" }] }
              ]
            }
          ],
          "simple_modifications": [
            { "from": { "key_code": "caps_lock" }, "to": [{ "key_code": "escape" }] },
            { "from": { "key_code": "non_us_backslash" }, "to": [{ "key_code": "grave_accent_and_tilde" }] },
            { "from": { "key_code": "right_command" }, "to": [{ "key_code": "left_control" }] }
          ],
          "virtual_hid_keyboard": { "country_code": 0, "keyboard_type_v2": "ansi" }
        }
      ]
    }
    """#.utf8)
}
