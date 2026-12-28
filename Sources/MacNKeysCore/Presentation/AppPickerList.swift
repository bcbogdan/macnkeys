import Foundation

/// The app picker's two groups. An app that is running is only listed under Running.
public struct AppPickerList: Equatable, Sendable {
    public var running: [InstalledApp]
    public var others: [InstalledApp]

    public init(installed: [InstalledApp], running: [InstalledApp], excluded: Set<String> = [], query: String = "") {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let isShown = { (app: InstalledApp) in
            !excluded.contains(app.bundleID)
                && (query.isEmpty
                    || app.name.localizedCaseInsensitiveContains(query)
                    || app.bundleID.localizedCaseInsensitiveContains(query))
        }

        let runningIDs = Set(running.map(\.bundleID))
        self.running = running.filter(isShown).sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        others = installed.filter { !runningIDs.contains($0.bundleID) && isShown($0) }
    }

    public var isEmpty: Bool {
        running.isEmpty && others.isEmpty
    }
}
