// Command line flags of the test apps. Every flag has a value, except the switches.
import Foundation

struct FlagError: Error, Equatable { let message: String }

struct Flags {
    private(set) var values: [String: String] = [:]
    private(set) var switches: Set<String> = []

    /// Reads "--name value", "--name=value" and "--switch".
    /// macOS and drivers add their own single-dash settings ("-ApplePersistenceIgnoreState YES"). Those are skipped.
    init(_ args: [String], values known: Set<String>, switches knownSwitches: Set<String>) throws {
        var i = 0
        while i < args.count {
            let arg = args[i]; i += 1
            guard arg.hasPrefix("--") else {
                guard arg.hasPrefix("-") else { throw FlagError(message: "unexpected word: \(arg)") }
                if i < args.count, !args[i].hasPrefix("-") { i += 1 }
                continue
            }
            let body = arg.dropFirst(2)
            let name = String(body.prefix { $0 != "=" })
            if knownSwitches.contains(name) {
                guard !body.contains("=") else { throw FlagError(message: "--\(name) takes no value") }
                switches.insert(name); continue
            }
            guard known.contains(name) else { throw FlagError(message: "unknown flag: --\(name)") }
            if let eq = body.firstIndex(of: "=") { values[name] = String(body[body.index(after: eq)...]); continue }
            guard i < args.count else { throw FlagError(message: "--\(name) needs a value") }
            values[name] = args[i]; i += 1
        }
    }

    func has(_ name: String) -> Bool { switches.contains(name) }
    func text(_ name: String, _ fallback: String) -> String { values[name] ?? fallback }

    func number(_ name: String, _ fallback: Double, _ range: ClosedRange<Double>) throws -> Double {
        guard let raw = values[name] else { return fallback }
        guard let v = Double(raw), range.contains(v) else {
            throw FlagError(message: "--\(name) must be a number from \(json(range.lowerBound)) to \(json(range.upperBound)), not \(raw)")
        }
        return v
    }

    /// Two numbers with a comma, such as "--at 200,150".
    func pair(_ name: String, _ fallback: (Double, Double)) throws -> (Double, Double) {
        guard let raw = values[name] else { return fallback }
        let parts = raw.split(separator: ",", omittingEmptySubsequences: false).map { Double($0) }
        guard parts.count == 2, let a = parts[0], let b = parts[1], a.isFinite, b.isFinite else {
            throw FlagError(message: "--\(name) must be two numbers with a comma, not \(raw)")
        }
        return (a, b)
    }

    func choice(_ name: String, _ fallback: String, _ allowed: [String]) throws -> String {
        let v = text(name, fallback)
        guard allowed.contains(v) else { throw FlagError(message: "--\(name) must be one of \(allowed.joined(separator: ", ")), not \(v)") }
        return v
    }
}

/// Reads the flags of this process, or prints what is wrong and stops.
func orExit<T>(_ read: () throws -> T) -> T {
    do { return try read() }
    catch {
        let text = (error as? FlagError)?.message ?? String(describing: error)
        FileHandle.standardError.write(Data((text + "\n").utf8))
        exit(2)
    }
}
