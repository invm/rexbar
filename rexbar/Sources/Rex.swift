import AppKit

enum State: Int {
    case blocked = 0, error, done, working, idle

    init(_ s: String?) {
        switch s {
        case "blocked": self = .blocked
        case "error": self = .error
        case "done": self = .done
        case "working": self = .working
        default: self = .idle
        }
    }
}

struct Tab: Equatable {
    let sessionID: String
    let sessionLabel: String
    let windowID: String
    let label: String
    let focusedBlock: String?
    let state: State
    let kind: String?
    let msg: String?
    let app: String?
    let progress: Int?
    let block: String?

    var path: String { "\(sessionLabel.lowercased())/\(label)" }

    var verb: String {
        switch state {
        case .blocked:
            switch kind {
            case "permission": return "needs approval"
            case "question": return "asks a question"
            case "auth": return "needs sign-in"
            default: return "needs you"
            }
        case .working: return progress.map { "working \($0)%" } ?? "working"
        case .done: return "done"
        case .error: return "failed"
        case .idle: return "idle"
        }
    }

    var line: String { msg.flatMap { $0.isEmpty ? nil : $0 } ?? verb }
}

struct Session: Equatable {
    let id: String
    let label: String
    let activeWindow: String?
    let tabs: [Tab]

    var activeTab: Tab? { tabs.first { $0.windowID == activeWindow } ?? tabs.first }
    var mostUrgent: Tab? { tabs.min { $0.state.rawValue < $1.state.rawValue } }
}

struct Snapshot: Equatable {
    var sessions: [Session] = []
    var clientID: String?
    var clientPID: Int32?

    var tabs: [Tab] { sessions.flatMap(\.tabs) }

    var byUrgency: [Tab] {
        tabs.enumerated()
            .sorted { ($0.element.state.rawValue, $0.offset) < ($1.element.state.rawValue, $1.offset) }
            .map(\.element)
    }

    init() {}

    static func name(title: String?) -> String? {
        guard let t = title?.trimmingCharacters(in: .whitespaces), !t.isEmpty else { return nil }
        if t.contains("@"), let path = t.split(separator: ":").last {
            return path.split(separator: "/").last.map(String.init) ?? t
        }
        return t
    }

    init?(json: Data) {
        guard let root = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else { return nil }
        clientID = root["client_id"] as? String
        clientPID = (root["client_pid"] as? NSNumber)?.int32Value
        for s in root["sessions"] as? [[String: Any]] ?? [] {
            let sid = s["session_id"] as? String ?? ""
            let slabel = s["label"] as? String ?? "session"
            var tabs: [Tab] = []
            for (i, w) in (s["tabs"] as? [[String: Any]] ?? []).enumerated() {
                let records = w["records"] as? [[String: Any]] ?? []
                let top = records.min { State($0["state"] as? String).rawValue < State($1["state"] as? String).rawValue }
                let app = (top?["effective_app"] ?? top?["app"]) as? String
                var label = w["label"] as? String ?? ""
                if label.isEmpty || label.hasPrefix("Window ") { label = Self.name(title: w["title"] as? String) ?? app ?? "tab \(i + 1)" }
                tabs.append(Tab(
                    sessionID: sid, sessionLabel: slabel,
                    windowID: w["window_id"] as? String ?? "",
                    label: label,
                    focusedBlock: w["focused_block_id"] as? String,
                    state: State(top?["state"] as? String),
                    kind: top?["kind"] as? String,
                    msg: top?["msg"] as? String,
                    app: app,
                    progress: (top?["progress"] as? NSNumber)?.intValue,
                    block: top?["block_id"] as? String))
            }
            sessions.append(Session(id: sid, label: slabel, activeWindow: s["active_window_id"] as? String, tabs: tabs))
        }
    }
}

enum Rex {
    static let bin: String = {
        if let e = ProcessInfo.processInfo.environment["REXBAR_REX"] { return e }
        let candidates = [
            NSHomeDirectory() + "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex",
            "/opt/homebrew/bin/rex",
            "/usr/local/bin/rex",
        ]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) } ?? "/usr/local/bin/rex"
    }()

    @discardableResult
    static func run(_ args: [String]) -> Data? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: bin)
        p.arguments = args
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return p.terminationStatus == 0 ? data : nil
    }

    static func background(_ steps: [[String]], then: (() -> Void)? = nil) {
        DispatchQueue.global().async {
            steps.forEach { run($0) }
            if let then { DispatchQueue.main.async(execute: then) }
        }
    }

    static func snapshot() -> Snapshot? {
        guard let script = Bundle.main.path(forResource: "snapshot", ofType: "lua"),
              let data = run(["do", script, "--json"]) else { return nil }
        return Snapshot(json: data)
    }
}
