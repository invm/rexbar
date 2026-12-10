import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSTouchBarDelegate, NSMenuDelegate {
    let trayID = NSTouchBarItem.Identifier("dev.touchbar.rexbar.tray")
    let stripID = NSTouchBarItem.Identifier("dev.touchbar.rexbar.strip")
    let rexID = NSTouchBarItem.Identifier("dev.touchbar.rexbar.rex")
    lazy var rexButton = rexKey()
    let bar = NSTouchBar()
    let stack = NSStackView()
    let trayButton = NSButton(title: "rex", target: nil, action: nil)
    var statusItem: NSStatusItem!
    var snap = Snapshot()
    var currentSession: String?
    var signatures: [String: String] = [:]
    var unread: Set<String> = []
    var lastState: [String: State] = [:]
    var polling = false
    var pollAgain = false
    var rexIcon: NSImage?

    static func currentRexIcon(pid: pid_t) -> NSImage? {
        let app = NSRunningApplication(processIdentifier: pid)
        if let choice = UserDefaults(suiteName: "com.superlogical.rex")?.string(forKey: "Workspace.appIcon"),
           let url = app?.bundleURL, let bundle = Bundle(url: url),
           let icon = bundle.image(forResource: choice.prefix(1).uppercased() + choice.dropFirst() + "AppIcon") {
            return icon
        }
        return app?.icon
    }

    var hideControlStrip: Bool {
        get { UserDefaults.standard.bool(forKey: "hideControlStrip") }
        set { UserDefaults.standard.set(newValue, forKey: "hideControlStrip"); present() }
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        stack.orientation = .horizontal
        stack.spacing = 6
        stack.alignment = .centerY
        stack.distribution = .fill
        stack.setHuggingPriority(.init(1), for: .horizontal)

        bar.delegate = self
        bar.defaultItemIdentifiers = [stripID]
        bar.escapeKeyReplacementItemIdentifier = rexID

        trayButton.target = self
        trayButton.action = #selector(present)
        let tray = NSCustomTouchBarItem(identifier: trayID)
        tray.view = trayButton
        PrivateTouchBar.showsCloseBox(false)
        PrivateTouchBar.addSystemTrayItem(tray)
        PrivateTouchBar.setControlStripPresence(trayID, true)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "rex"
        rebuildMenu()

        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(present), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.poll() }
        render()
        present()
        poll()
        watchEvents()
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier id: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        let item = NSCustomTouchBarItem(identifier: id)
        switch id {
        case stripID: item.view = stack
        case rexID: item.view = rexButton
        default: return nil
        }
        return item
    }

    @objc func present() {
        PrivateTouchBar.present(bar, hideControlStrip: hideControlStrip, tray: trayID)
    }

    func poll() {
        guard !polling else { pollAgain = true; return }
        polling = true
        DispatchQueue.global().async {
            let s = Rex.snapshot()
            DispatchQueue.main.async {
                self.polling = false
                if let s { self.update(s) }
                if self.pollAgain { self.pollAgain = false; self.poll() }
            }
        }
    }

    func watchEvents() {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: Rex.bin)
        p.arguments = ["events", "--all", "--json"]
        p.environment = Rex.env
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        out.fileHandleForReading.readabilityHandler = { [weak self] h in
            let lines = String(decoding: h.availableData, as: UTF8.self).split(separator: "\n")
            let shown = lines.compactMap(Self.shownSession).last
            guard shown != nil || lines.contains(where: Self.matters) else { return }
            DispatchQueue.main.async {
                guard let self else { return }
                if let shown, shown.owner == self.snap.clientID, shown.session != self.currentSession {
                    self.currentSession = shown.session
                    self.render()
                }
                self.poll()
            }
        }
        p.terminationHandler = { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self?.watchEvents() }
        }
        try? p.run()
    }

    // The app re-sends its terminal size for the session it starts showing, the only server-side trace of a session switch
    static func shownSession(_ line: Substring) -> (session: String, owner: String)? {
        guard let e = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
              let outer = e["payload"] as? [String: Any], let session = outer["session_id"] as? String,
              let block = (outer["event"] as? [String: Any])?["payload"] as? [String: Any],
              block["name"] as? String == "size_changed",
              let owner = (block["payload"] as? [String: Any])?["owner"] as? String else { return nil }
        return (session, owner)
    }

    static func matters(_ line: Substring) -> Bool {
        guard let e = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else { return true }
        let inner = (e["payload"] as? [String: Any])?["event"] as? [String: Any]
        let type = inner?["type"] as? String ?? e["type"] as? String ?? ""
        if type.hasPrefix("client_") { return false }
        if type == "block_event", (inner?["payload"] as? [String: Any])?["name"] as? String == "size_changed" { return false }
        return true
    }

    // ponytail: between switches, the session whose focus changed last counts as current
    func update(_ s: Snapshot) {
        for session in s.sessions {
            let sig = (session.activeWindow ?? "") + session.tabs.map { $0.focusedBlock ?? "" }.joined()
            if let old = signatures[session.id], old != sig { currentSession = session.id }
            signatures[session.id] = sig
        }
        if currentSession == nil || !s.sessions.contains(where: { $0.id == currentSession }) {
            currentSession = s.sessions.first?.id
        }
        if rexIcon == nil, let pid = s.clientPID, let icon = Self.currentRexIcon(pid: pid) {
            rexIcon = icon.copy() as? NSImage
            rexIcon?.size = NSSize(width: 22, height: 22)
            trayButton.image = rexIcon
            rexButton.image = rexIcon
            trayButton.imagePosition = .imageOnly
            statusItem.button?.image = rexIcon.map { i in let c = i.copy() as! NSImage; c.size = NSSize(width: 18, height: 18); return c }
            statusItem.button?.imagePosition = .imageLeading
            render()
        }
        let wasUnread = unread
        markUnread(s)
        guard s != snap || unread != wasUnread else { return }
        snap = s
        render()
    }

    // ponytail: Rex keeps its own unread flag in the app with no API to read it, so this approximates it: finished while not the active tab, cleared on view
    func markUnread(_ s: Snapshot) {
        var seen: [String: State] = [:]
        for session in s.sessions {
            for t in session.tabs {
                seen[t.windowID] = t.state
                let finished = t.state == .done || t.state == .error
                if finished, let old = lastState[t.windowID], old != t.state, t.windowID != session.activeWindow { unread.insert(t.windowID) }
                if t.windowID == session.activeWindow { unread.remove(t.windowID) }
            }
        }
        lastState = seen
        unread.formIntersection(seen.keys)
    }

    func render() {
        stack.setViews(barViews(), in: .leading)
    }

    func jump(_ t: Tab) {
        currentSession = t.sessionID
        var steps: [[String]] = []
        if let c = snap.clientID { steps.append(["-C", c, "do", "session.select", "session_id=\(t.sessionID)", "window_id=\(t.windowID)"]) }
        if let b = t.block, b != t.focusedBlock { steps.append(["focus", "-s", t.sessionID, b]) }
        Rex.background(steps) { self.activateRex(); self.poll() }
    }

    func switchSession() {
        guard let c = snap.clientID else { return }
        activateRex()
        Rex.background([["-C", c, "do", "session.switch"]]) {}
    }

    func activateRex() {
        if let pid = snap.clientPID { NSRunningApplication(processIdentifier: pid)?.activate() }
    }

    func rebuildMenu() {
        let menu = NSMenu()
        let strip = NSMenuItem(title: "Hide Control Strip", action: #selector(toggleStrip), keyEquivalent: "")
        strip.state = hideControlStrip ? .on : .off
        strip.target = self
        menu.addItem(strip)
        let show = NSMenuItem(title: "Show Bar", action: #selector(present), keyEquivalent: "")
        show.target = self
        menu.addItem(show)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit RexBar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    @objc func toggleStrip() { hideControlStrip.toggle(); rebuildMenu() }
}
