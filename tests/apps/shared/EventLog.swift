// The log that the tests read: one JSON object on each line.
import Foundation

final class EventLog {
    let path: String
    let app: String
    private var seq = 0
    /// Tells if the app is active at this moment. Each line says so.
    var isActive: () -> Bool = { false }

    init(path: String, app: String) { self.path = path; self.app = app }

    /// Opens the file for each line, so a test may delete the log between two steps.
    func note(_ kind: String, _ event: String, _ fields: Fields = Fields()) {
        seq += 1
        let head = Fields([
            ("seq", seq), ("time_ms", Int64((Date().timeIntervalSince1970 * 1000).rounded())),
            ("app", app), ("pid", Int(getpid())), ("active", isActive()), ("kind", kind), ("event", event),
        ])
        let line = Array((json(head + fields) + "\n").utf8)
        let fd = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
        // One write for each line: two writers of one file never mix their lines.
        guard fd >= 0, write(fd, line, line.count) == line.count else {
            FileHandle.standardError.write(Data("cannot write the log \(path): \(String(cString: strerror(errno)))\n".utf8))
            exit(3)
        }
        close(fd)
    }
}
