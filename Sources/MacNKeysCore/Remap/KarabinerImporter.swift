import Foundation

public struct KarabinerImportResult: Equatable, Sendable {
    public struct Unsupported: Equatable, Sendable {
        public var location: String
        public var reason: String
    }

    public var remaps: [KeyRemap] = []
    public var unsupported: [Unsupported] = []
    /// Things that were imported, but that the user should know about.
    public var notes: [String] = []
}

public enum KarabinerImportError: LocalizedError, Equatable, Sendable {
    case invalidFile
    case noProfile

    public var errorDescription: String? {
        switch self {
        case .invalidFile:
            return "The file is not a Karabiner-Elements configuration."
        case .noProfile:
            return "The Karabiner-Elements configuration has no profile."
        }
    }
}

public struct KarabinerImporter: Sendable {
    public init() {}

    /// Karabiner's own file; reading it changes nothing.
    public static var defaultConfigURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/karabiner/karabiner.json")
    }

    public func importRemaps(from data: Data) throws -> KarabinerImportResult {
        guard
            let root = try? JSONSerialization.jsonObject(with: data) as? JSONObject,
            let profiles = root["profiles"] as? [JSONObject]
        else {
            throw KarabinerImportError.invalidFile
        }

        guard let profile = profiles.first(where: { $0["selected"] as? Bool == true }) ?? profiles.first else {
            throw KarabinerImportError.noProfile
        }

        var builder = Builder()
        builder.addProfile(profile)
        return builder.result
    }

    fileprivate typealias JSONObject = [String: Any]

    private struct Builder {
        var result = KarabinerImportResult()
        private var usedIDs = Set<String>()

        mutating func addProfile(_ profile: JSONObject) {
            addModifications(profile["simple_modifications"], at: "simple_modifications", device: .all, layer: .standard)
            addModifications(profile["fn_function_keys"], at: "fn_function_keys", device: .all, layer: .media)

            for (index, device) in objects(profile["devices"]).enumerated() {
                addDevice(device, at: "devices[\(index)]")
            }

            let complex = profile["complex_modifications"] as? JSONObject ?? [:]
            for (index, rule) in objects(complex["rules"]).enumerated() {
                addRule(rule, at: "complex_modifications.rules[\(index)]")
            }

            addVirtualKeyboard(profile["virtual_hid_keyboard"] as? JSONObject ?? [:])
            reportSettings(
                in: profile,
                except: [
                    "name", "selected", "simple_modifications", "fn_function_keys", "devices",
                    "complex_modifications", "virtual_hid_keyboard"
                ],
                at: "profile"
            )
        }

        private mutating func addDevice(_ device: JSONObject, at location: String) {
            let identifiers = device["identifiers"] as? JSONObject ?? [:]
            let extraIdentifiers = Set(identifiers.keys)
                .subtracting(["vendor_id", "product_id", "is_keyboard", "is_pointing_device"])

            guard identifiers["is_keyboard"] as? Bool == true, extraIdentifiers.isEmpty else {
                report(location, "Only keyboards identified by vendor and product ID are supported.")
                return
            }

            let vendorID = identifiers["vendor_id"] as? Int ?? 0
            let productID = identifiers["product_id"] as? Int ?? 0
            let selector: RemapDeviceSelector

            if vendorID == 0, productID == 0 {
                // Karabiner compares IDs exactly and omits zeros, so this is not a wildcard.
                selector = .builtIn
                result.notes.append(
                    "\(location) has no vendor or product ID. Karabiner uses that for keyboards that report 0:0, "
                        + "such as the built-in one on recent Macs, so its rules were imported for the built-in keyboard."
                )
            } else {
                selector = .device(vendorID: vendorID, productID: productID, name: nil)
            }

            addModifications(
                device["simple_modifications"],
                at: "\(location).simple_modifications",
                device: selector,
                layer: .standard
            )
            addModifications(
                device["fn_function_keys"],
                at: "\(location).fn_function_keys",
                device: selector,
                layer: .media
            )
            reportSettings(
                in: device,
                except: ["identifiers", "simple_modifications", "fn_function_keys"],
                at: location
            )
        }

        private mutating func addModifications(
            _ value: Any?,
            at location: String,
            device: RemapDeviceSelector,
            layer: FunctionKeyLayer
        ) {
            if let value, !(value is [JSONObject]) {
                report(location, "The format is not recognised.")
                return
            }

            for (index, modification) in objects(value).enumerated() {
                let itemLocation = "\(location)[\(index)]"
                guard let from = key(in: modification["from"]), let to = key(in: modification["to"]) else {
                    report(itemLocation, "Only one supported key mapped to one supported key can be imported.")
                    continue
                }

                add(from: RemapTrigger(key: from), to: to, device: device, layer: layer)
            }
        }

        private mutating func addRule(_ rule: JSONObject, at location: String) {
            let isEnabled = rule["enabled"] as? Bool ?? true

            for (index, manipulator) in objects(rule["manipulators"]).enumerated() {
                let itemLocation = "\(location).manipulators[\(index)]"
                guard let (from, to) = heldModifierCombo(manipulator) else {
                    report(
                        itemLocation,
                        "Only modifiers plus Escape, Tab, Return, Space or Delete held as another modifier is supported."
                    )
                    continue
                }

                add(from: from, to: to, device: .all, layer: .standard, enabled: isEnabled)
            }
        }

        private func heldModifierCombo(_ manipulator: JSONObject) -> (RemapTrigger, RemapKey)? {
            guard
                manipulator["type"] as? String == "basic",
                Set(manipulator.keys).isSubset(of: ["type", "from", "to", "description"]),
                var from = manipulator["from"] as? JSONObject,
                let modifiers = from.removeValue(forKey: "modifiers") as? JSONObject,
                Set(modifiers.keys) == ["mandatory"],
                let names = modifiers["mandatory"] as? [String],
                let trigger = key(in: from),
                let target = key(in: manipulator["to"]),
                ComboRule.triggerKeyCode(for: trigger) != nil,
                ComboTarget(key: target) != nil
            else {
                return nil
            }

            let mandatory = names.compactMap { Self.modifiers[$0] }
            guard !mandatory.isEmpty, mandatory.count == names.count else {
                return nil
            }

            return (RemapTrigger(key: trigger, modifiers: Set(mandatory)), target)
        }

        /// Karabiner types through a virtual keyboard. When that is ANSI, both ISO-specific keys behave as on an
        /// ANSI keyboard, which macOS does not do for an external ISO keyboard.
        private mutating func addVirtualKeyboard(_ keyboard: JSONObject) {
            guard keyboard["keyboard_type_v2"] as? String == "ansi" else {
                return
            }

            let corrected = [RemapKey.graveAccent, .nonUSBackslash].filter { key in
                !result.remaps.contains { $0.device == .all && !$0.isCombo && $0.from.key == key }
            }
            for key in corrected {
                add(from: RemapTrigger(key: key), to: key, device: .all, layer: .standard)
            }

            if !corrected.isEmpty {
                result.notes.append(
                    "Karabiner's virtual keyboard is set to ANSI. Rules that map a key to itself keep that behaviour "
                        + "on external ISO keyboards and do nothing on others."
                )
            }
        }

        private mutating func add(
            from: RemapTrigger,
            to: RemapKey,
            device: RemapDeviceSelector,
            layer: FunctionKeyLayer,
            enabled: Bool = true
        ) {
            let base = ["karabiner", from.rawValue, "to", to.rawValue, Self.suffix(for: device)]
                .compactMap { $0 }
                .joined(separator: "-")
            var id = base
            var number = 2
            while !usedIDs.insert(id).inserted {
                id = "\(base)-\(number)"
                number += 1
            }

            result.remaps.append(
                KeyRemap(id: id, enabled: enabled, from: from, to: to, device: device, layer: layer)
            )
        }

        private mutating func report(_ location: String, _ reason: String) {
            result.unsupported.append(.init(location: location, reason: reason))
        }

        private mutating func reportSettings(in object: JSONObject, except known: Set<String>, at location: String) {
            for name in object.keys.sorted() where !known.contains(name) {
                if object[name] as? Bool == false {
                    continue
                }

                report("\(location).\(name)", "This setting has no equivalent.")
            }
        }

        private func objects(_ value: Any?) -> [JSONObject] {
            value as? [JSONObject] ?? []
        }

        private func key(in value: Any?) -> RemapKey? {
            if let list = value as? [Any] {
                return list.count == 1 ? key(in: list[0]) : nil
            }

            guard
                let object = value as? JSONObject,
                object.count == 1,
                let (field, name) = object.first,
                let name = name as? String
            else {
                return nil
            }

            return KarabinerImporter.key(field: field, name: name)
        }

        private static func suffix(for device: RemapDeviceSelector) -> String? {
            switch device {
            case .all:
                return nil
            case .builtIn:
                return "built-in"
            case .device(let vendorID, let productID, _):
                return "\(vendorID)-\(productID)"
            }
        }

        private static let modifiers: [String: KeyModifier] = [
            "command": .cmd,
            "option": .option,
            "control": .ctrl,
            "shift": .shift
        ]
    }

    private static func key(field: String, name: String) -> RemapKey? {
        let names: [String: String]
        switch field {
        case "key_code":
            names = keyCodes
        case "consumer_key_code":
            names = consumerKeyCodes
        case "apple_vendor_keyboard_key_code":
            names = appleKeyboardKeyCodes
        case "apple_vendor_top_case_key_code":
            names = appleTopCaseKeyCodes
        case "generic_desktop":
            names = ["do_not_disturb": "doNotDisturb"]
        default:
            return nil
        }

        if let mapped = names[name] {
            return RemapKey(rawValue: mapped)
        }

        guard field == "key_code" else {
            return nil
        }

        // Most Karabiner names are the snake_case form of ours.
        let words = name.split(separator: "_")
        let camelCase = words.prefix(1).map(String.init) + words.dropFirst().map { $0.prefix(1).uppercased() + $0.dropFirst() }
        let key = RemapKey(rawValue: camelCase.joined())
        return key.definition?.usage.page == 0x07 ? key : nil
    }

    private static let keyCodes = [
        "return_or_enter": "returnKey",
        "delete_or_backspace": "delete",
        "delete_forward": "forwardDelete",
        "spacebar": "space",
        "grave_accent_and_tilde": "graveAccent",
        "non_us_backslash": "nonUSBackslash",
        "non_us_pound": "nonUSPound",
        "left_alt": "leftOption",
        "right_alt": "rightOption",
        "left_gui": "leftCommand",
        "right_gui": "rightCommand",
        "fn": "fn",
        "mute": "mute",
        "volume_increment": "volumeUp",
        "volume_decrement": "volumeDown",
        "display_brightness_increment": "brightnessUp",
        "display_brightness_decrement": "brightnessDown",
        "rewind": "rewind",
        "fastforward": "fastForward",
        "play_or_pause": "playPause",
        "mission_control": "missionControl",
        "launchpad": "launchpad"
    ]

    private static let consumerKeyCodes = [
        "scan_previous_track": "previousTrack",
        "scan_next_track": "nextTrack",
        "rewind": "rewind",
        "fast_forward": "fastForward",
        "fastforward": "fastForward",
        "play_or_pause": "playPause",
        "stop": "stop",
        "eject": "eject",
        "mute": "mute",
        "volume_increment": "volumeUp",
        "volume_decrement": "volumeDown",
        "display_brightness_increment": "brightnessUp",
        "display_brightness_decrement": "brightnessDown",
        "dictation": "dictation",
        "voice_command": "dictation"
    ]

    private static let appleKeyboardKeyCodes = [
        "mission_control": "missionControl",
        "expose_all": "missionControl",
        "spotlight": "spotlight",
        "launchpad": "launchpad"
    ]

    private static let appleTopCaseKeyCodes = [
        "keyboard_fn": "fn",
        "illumination_up": "keyboardBrightnessUp",
        "illumination_down": "keyboardBrightnessDown"
    ]
}
