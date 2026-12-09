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
    var cycle = 0
    var polling = false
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

    var variant: String {
        get { UserDefaults.standard.string(forKey: "variant") ?? "A" }
        set { UserDefaults.standard.set(newValue, forKey: "variant"); render(); rebuildMenu() }
    }

    var hideControlStrip: Bool {
        get { UserDefaults.standard.bool(forKey: "hideControlStrip") }
        set { UserDefaults.standard.set(newValue, forKey: "hideControlStrip"); present() }
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        if let v = ProcessInfo.processInfo.environment["REXBAR_VARIANT"] { UserDefaults.standard.set(v, forKey: "variant") }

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

    // ponytail: polls one rex do script per second; switch to rex.on("terminal.program_status_changed") streaming if the lag bothers you
    func poll() {
        guard !polling else { return }
        polling = true
        DispatchQueue.global().async {
            let s = Rex.snapshot()
            DispatchQueue.main.async {
                self.polling = false
                if let s { self.update(s) }
            }
        }
    }

    // ponytail: Rex exposes no "session the app is showing", so the session whose focus changed last counts as current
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
            snap = s
            render()
        }
        guard s != snap else { return }
        snap = s
        render()
    }

    var current: Session? { snap.sessions.first { $0.id == currentSession } }

    func render() {
        let views: [NSView]
        switch variant {
        case "B": views = sessionRail()
        case "C": views = focusAndAct()
        default: views = needsYouFirst()
        }
        stack.setViews(views, in: .leading)    }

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

    func sendKey(_ t: Tab, _ key: String) {
        guard let b = t.block ?? t.focusedBlock else { return }
        Rex.background([["send-key", "-s", t.sessionID, "-b", b, key]]) { self.poll() }
    }

    func rebuildMenu() {
        let menu = NSMenu()
        for (key, name) in [("A", "A: needs you first"), ("B", "B: session rail"), ("C", "C: focus and act")] {
            let item = NSMenuItem(title: name, action: #selector(pickVariant(_:)), keyEquivalent: key.lowercased())
            item.representedObject = key
            item.state = variant == key ? .on : .off
            item.target = self
            menu.addItem(item)
        }
        menu.addItem(.separator())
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

    @objc func pickVariant(_ sender: NSMenuItem) { variant = sender.representedObject as? String ?? "A" }
    @objc func toggleStrip() { hideControlStrip.toggle(); rebuildMenu() }
}
