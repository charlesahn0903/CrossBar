
import Foundation

public enum ActiveFolder {
    /// Two logs written this close together may mean two copies of Claude, one on each data folder.
    static let bothInUse: TimeInterval = 120

    /// Claude Desktop runs on one of two data folders, each with its own log. The one that loaded its sessions
    /// last is open. While both logs are fresh (right after a switch, or two copies running) both are protected.
    static func protectedKeys(running: Bool, paths: SessionSyncPaths, folderKeys: [String], now: Date) -> Set<String> {
        guard running else { return [] }
        let main = ClaudeLog.currentInitialization(log: paths.mainLog)
        // Never signed in with an API key: only the subscription folder can be open.
        guard let apiLog = paths.apiMainLog, FileManager.default.fileExists(atPath: apiLog.path) else {
            return protectedKeys(running: true, active: main?.identity, folderKeys: folderKeys)
        }
        // A log that names no account leaves open which folder is in use.
        guard let main, let api = ClaudeLog.currentInitialization(log: apiLog) else { return Set(folderKeys) }
        let apiKey = SessionSyncPaths.apiKeyPrefix + api.identity.folderKey
        let fresh = [paths.mainLog, apiLog].allSatisfy { log in
            let modified = (try? FileManager.default.attributesOfItem(atPath: log.path))?[.modificationDate] as? Date
            return modified.map { now.timeIntervalSince($0) < bothInUse } ?? false
        }
        guard !fresh, let mainAt = main.at, let apiAt = api.at, mainAt != apiAt else {
            return [main.identity.folderKey, apiKey]
        }
        return [mainAt > apiAt ? main.identity.folderKey : apiKey]
    }

    /// The folder Claude holds in memory must not have records overwritten or removed while it runs.
    /// When Claude runs but the active folder is unknown, every folder is protected.
    public static func protectedKeys(running: Bool, active: ClaudeIdentity?, folderKeys: [String]) -> Set<String> {
        guard running else { return [] }
        guard let active else { return Set(folderKeys) }
        return [active.folderKey]
    }
}
