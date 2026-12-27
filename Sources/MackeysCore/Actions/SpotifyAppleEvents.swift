import AppKit
import Carbon

/// Sends raw Apple events, using the codes in Spotify's sdef. NSAppleScript would tie this to the
/// main thread, and events addressed to a process ID cannot launch the app.
struct SpotifyAppleEvents: SpotifyRemote {
    private static let bundleID = "com.spotify.client"
    private static let timeout: TimeInterval = 5
    private static let suite = fourCharCode("spfy")

    enum Property: String {
        case volume = "pVol"
        case shuffling = "pShu"
        case repeating = "pRep"
    }

    func send(_ command: SpotifyCommand) throws {
        _ = try send(eventClass: Self.suite, eventID: fourCharCode(command.eventID))
    }

    func volume() throws -> Int {
        Int(try value(of: .volume).int32Value)
    }

    func setVolume(_ volume: Int) throws {
        try set(.volume, to: NSAppleEventDescriptor(int32: Int32(volume)))
    }

    func isShuffling() throws -> Bool {
        try value(of: .shuffling).booleanValue
    }

    func setShuffling(_ isShuffling: Bool) throws {
        try set(.shuffling, to: NSAppleEventDescriptor(boolean: isShuffling))
    }

    func isRepeating() throws -> Bool {
        try value(of: .repeating).booleanValue
    }

    func setRepeating(_ isRepeating: Bool) throws {
        try set(.repeating, to: NSAppleEventDescriptor(boolean: isRepeating))
    }

    static func specifier(for property: Property) -> NSAppleEventDescriptor? {
        let record = NSAppleEventDescriptor.record()
        record.setDescriptor(NSAppleEventDescriptor(typeCode: DescType(typeProperty)), forKeyword: AEKeyword(keyAEDesiredClass))
        record.setDescriptor(.null(), forKeyword: AEKeyword(keyAEContainer))
        record.setDescriptor(NSAppleEventDescriptor(enumCode: OSType(formPropertyID)), forKeyword: AEKeyword(keyAEKeyForm))
        record.setDescriptor(NSAppleEventDescriptor(typeCode: fourCharCode(property.rawValue)), forKeyword: AEKeyword(keyAEKeyData))
        return record.coerce(toDescriptorType: DescType(typeObjectSpecifier))
    }

    private func value(of property: Property) throws -> NSAppleEventDescriptor {
        let reply = try send(eventClass: AEEventClass(kAECoreSuite), eventID: AEEventID(kAEGetData)) {
            $0.setParam(Self.specifier(for: property) ?? .null(), forKeyword: AEKeyword(keyDirectObject))
        }

        guard let value = reply.paramDescriptor(forKeyword: AEKeyword(keyDirectObject)) else {
            throw SpotifyError.noResponse
        }

        return value
    }

    private func set(_ property: Property, to value: NSAppleEventDescriptor) throws {
        _ = try send(eventClass: AEEventClass(kAECoreSuite), eventID: AEEventID(kAESetData)) {
            $0.setParam(Self.specifier(for: property) ?? .null(), forKeyword: AEKeyword(keyDirectObject))
            $0.setParam(value, forKeyword: AEKeyword(keyAEData))
        }
    }

    private func send(
        eventClass: AEEventClass,
        eventID: AEEventID,
        configure: (NSAppleEventDescriptor) -> Void = { _ in }
    ) throws -> NSAppleEventDescriptor {
        guard let process = NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleID).first else {
            throw SpotifyError.notRunning
        }

        let event = NSAppleEventDescriptor(
            eventClass: eventClass,
            eventID: eventID,
            targetDescriptor: NSAppleEventDescriptor(processIdentifier: process.processIdentifier),
            returnID: AEReturnID(kAutoGenerateReturnID),
            transactionID: AETransactionID(kAnyTransactionID)
        )
        configure(event)

        let reply: NSAppleEventDescriptor
        do {
            reply = try event.sendEvent(options: [.waitForReply], timeout: Self.timeout)
        } catch {
            throw SpotifyError(appleEventStatus: (error as NSError).code)
        }

        if let status = reply.paramDescriptor(forKeyword: AEKeyword(keyErrorNumber))?.int32Value, status != 0 {
            throw SpotifyError(appleEventStatus: Int(status))
        }

        return reply
    }
}

private extension SpotifyCommand {
    var eventID: String {
        switch self {
        case .playPause: return "PlPs"
        case .nextTrack: return "Next"
        case .previousTrack: return "Prev"
        }
    }
}

func fourCharCode(_ string: String) -> FourCharCode {
    string.utf8.reduce(0) { $0 << 8 | FourCharCode($1) }
}
