import Foundation
import os
import RadioCore

/// The person's stations on disk: `stations.json` in Application Support, never Caches. It is
/// backed up with the rest of the app's data (not excluded from backup): the list is theirs.
struct StationStore {
    let folder: URL

    private static let log = Logger(subsystem: "HingeRadio", category: "stations")

    /// The folder is made on the first save.
    init(folder: URL = URL.applicationSupportDirectory.appending(path: "HingeRadio", directoryHint: .isDirectory)) {
        self.folder = folder
    }

    var file: URL { folder.appending(path: "stations.json", directoryHint: .notDirectory) }

    /// The saved list; empty when nothing was saved yet, or when the file cannot be read or
    /// decoded (logged without its contents: the stream links stay out of the log).
    func load() -> StationList {
        let data: Data
        do {
            data = try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            return StationList()                    // nothing saved yet
        } catch {
            Self.log.error("STATIONS unreadable (\(Self.describe(error), privacy: .public)), starting empty")
            return StationList()
        }
        let list = StationList.decoded(from: data)
        if list.presets.isEmpty, (try? JSONDecoder().decode(StationList.self, from: data)) == nil {
            Self.log.error("STATIONS undecodable (\(data.count) bytes), starting empty")
        }
        return list
    }

    /// Writes the whole list atomically, so a crash mid-write leaves the last good file.
    func save(_ list: StationList) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try list.encoded().write(to: file, options: .atomic)
            Self.log.notice("STATIONS saved \(list.presets.count)")
        } catch {
            Self.log.error("STATIONS not saved (\(Self.describe(error), privacy: .public))")
        }
    }

    /// The error's domain and code only: no path, no contents.
    private static func describe(_ error: Error) -> String {
        let error = error as NSError
        return "\(error.domain) \(error.code)"
    }
}
