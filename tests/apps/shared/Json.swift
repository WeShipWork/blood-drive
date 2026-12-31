// A small JSON writer. It keeps the order of the fields, so a person can read the log,
// and it writes short numbers, so a test can compare text.
import Foundation

/// An object whose fields stay in order. A field with a nil value is left out.
struct Fields {
    var pairs: [(String, Any?)]
    init(_ pairs: [(String, Any?)] = []) { self.pairs = pairs }
    static func + (a: Fields, b: Fields) -> Fields { Fields(a.pairs + b.pairs) }
}

/// Writes JSON null. A nil field would be left out.
struct Null {}

func json(_ value: Any?) -> String {
    switch value {
    case nil, is Null: return "null"
    case let v as Fields:
        return "{" + v.pairs.compactMap { key, v in v.map { quote(key) + ":" + json($0) } }.joined(separator: ",") + "}"
    case let v as String: return quote(v)
    case let v as Bool: return v ? "true" : "false"
    case let v as Int: return String(v)
    case let v as Int64: return String(v)
    case let v as Double: return number(v)
    case let v as CGFloat: return number(Double(v))
    case let v as [Any]: return "[" + v.map { json($0) }.joined(separator: ",") + "]"
    default: return quote(String(describing: value!))
    }
}

/// At most two decimals, and no ".0" on whole numbers.
func number(_ v: Double) -> String {
    guard v.isFinite else { return "null" }
    let r = (v * 100).rounded() / 100
    if r == r.rounded(), abs(r) < 1e15 { return String(Int64(r)) }
    var s = String(format: "%.2f", r)
    while s.hasSuffix("0") { s.removeLast() }
    return s
}

func quote(_ s: String) -> String {
    var out = "\""
    for u in s.unicodeScalars {
        switch u {
        case "\"": out += "\\\""
        case "\\": out += "\\\\"
        case "\n": out += "\\n"
        case "\r": out += "\\r"
        case "\t": out += "\\t"
        default:
            if u.value < 0x20 || u.value == 0x7f || u.value == 0x2028 || u.value == 0x2029 { out += String(format: "\\u%04x", u.value) }
            else { out.unicodeScalars.append(u) }
        }
    }
    return out + "\""
}
