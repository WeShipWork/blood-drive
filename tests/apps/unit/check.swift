// A very small test kit.
import Foundation

var passed = 0, failed = 0
func check<T: Equatable>(_ name: String, _ got: T, _ want: T) {
    if got == want { passed += 1 } else { failed += 1; print("FAIL \(name)\n  want \(want)\n  got  \(got)") }
}
func fails(_ name: String, _ text: String, _ run: () throws -> Void) {
    do { try run(); check(name, "no error", text) } catch { check(name, (error as? FlagError)?.message ?? "\(error)", text) }
}

/// The field names and the event of a line, also inside objects. The members of "controls" are ids of controls.
func names(_ o: [String: Any]) -> [String] {
    o.flatMap { key, v in [key] + (key == "controls" ? [] : (v as? [String: Any]).map(names) ?? []) } + [o["event"] as? String].compactMap { $0 }
}

/// The lines of a log since the last call.
final class Reader {
    let path: String
    private var seen = 0
    init(_ path: String) { self.path = path; try? FileManager.default.removeItem(atPath: path) }
    func take() -> [[String: Any]] {
        let all = ((try? String(contentsOfFile: path, encoding: .utf8)) ?? "").split(separator: "\n")
        defer { seen = all.count }
        return all.dropFirst(seen).map { line in
            guard let o = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else { check("the line is JSON", String(line), ""); return [:] }
            seenInLog.formUnion(names(o))
            return o
        }
    }
    /// "event control value" for each line of one kind: short enough to compare.
    func short(_ kind: String = "control") -> [String] { brief(take(), kind) }
}
func brief(_ lines: [[String: Any]], _ kind: String = "control") -> [String] {
    lines.filter { $0["kind"] as? String == kind }.map { l in
        ([l["event"] as? String, l["control"] as? String].compactMap { $0 } + (l["value"].map { [plain($0)] } ?? [])).joined(separator: " ")
    }
}
func plain(_ v: Any) -> String {
    if let s = v as? String { return s }
    guard let d = try? JSONSerialization.data(withJSONObject: v, options: [.fragmentsAllowed, .withoutEscapingSlashes]) else { return "\(v)" }
    return String(decoding: d, as: UTF8.self)
}
