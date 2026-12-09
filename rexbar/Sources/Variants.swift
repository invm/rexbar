import AppKit

enum Palette {
    static let key = NSColor(srgbRed: 0.12, green: 0.10, blue: 0.17, alpha: 1)
    static let keyLit = NSColor(srgbRed: 0.22, green: 0.20, blue: 0.29, alpha: 1)
    static let brass = NSColor(srgbRed: 0.94, green: 0.65, blue: 0.31, alpha: 1)
    static let brassInk = NSColor(srgbRed: 0.07, green: 0.06, blue: 0.10, alpha: 1)
    static let rose = NSColor(srgbRed: 0.93, green: 0.48, blue: 0.56, alpha: 1)
    static let live = NSColor(srgbRed: 0.44, green: 0.83, blue: 0.60, alpha: 1)
    static let ink = NSColor(srgbRed: 0.96, green: 0.95, blue: 0.97, alpha: 1)
    static let muted = NSColor(srgbRed: 0.64, green: 0.62, blue: 0.69, alpha: 1)

    static func color(_ s: State) -> NSColor {
        switch s {
        case .blocked: return brass
        case .error: return rose
        case .done: return live
        case .working: return ink
        case .idle: return muted
        }
    }
}

final class Key: NSButton {
    var handler: () -> Void = {}
    @objc func fire() { handler() }


    var spinner: NSView?

    override func layout() {
        super.layout()
        guard image === spinSlot, let cell = cell else { return }
        let v = spinner ?? {
            let v = NSView()
            v.wantsLayer = true
            let l = CAShapeLayer()
            l.fillColor = nil
            l.strokeColor = Palette.color(.working).cgColor
            l.lineWidth = 2
            l.lineCap = .round
            l.strokeEnd = 0.7
            v.layer = CALayer()
            v.layer?.addSublayer(l)
            addSubview(v)
            spinner = v
            return v
        }()
        v.frame = cell.imageRect(forBounds: bounds)
        guard let l = v.layer?.sublayers?.first as? CAShapeLayer else { return }
        l.bounds = v.bounds
        l.position = CGPoint(x: v.bounds.midX, y: v.bounds.midY)
        l.path = CGPath(ellipseIn: v.bounds.insetBy(dx: 1.5, dy: 1.5), transform: nil)
        if l.animation(forKey: "spin") == nil {
            let spin = CABasicAnimation(keyPath: "transform.rotation.z")
            spin.fromValue = 0
            spin.toValue = -2 * Double.pi
            spin.duration = 0.9
            spin.repeatCount = .infinity
            spin.isRemovedOnCompletion = false
            l.add(spin, forKey: "spin")
        }
    }
}

let spinSlot = NSImage(size: NSSize(width: 14, height: 14))

func key(_ title: NSAttributedString, image: NSImage? = nil, bezel: NSColor? = Palette.key, maxWidth: CGFloat = 300, _ handler: @escaping () -> Void) -> Key {
    let b = Key(title: "", target: nil, action: nil)
    b.attributedTitle = title
    b.image = image
    b.wantsLayer = true
    b.imagePosition = image == nil ? .noImage : (title.length == 0 ? .imageOnly : .imageLeading)
    b.bezelColor = bezel
    b.target = b
    b.action = #selector(Key.fire)
    b.handler = handler
    b.lineBreakMode = .byTruncatingTail
    b.setContentCompressionResistancePriority(.init(300), for: .horizontal)
    b.widthAnchor.constraint(lessThanOrEqualToConstant: maxWidth).isActive = true
    return b
}

func text(_ parts: [(String, NSColor, Bool)]) -> NSAttributedString {
    let s = NSMutableAttributedString()
    for (str, color, mono) in parts {
        let font = mono ? NSFont.monospacedSystemFont(ofSize: 13, weight: .regular) : NSFont.systemFont(ofSize: 14)
        s.append(NSAttributedString(string: str, attributes: [.foregroundColor: color, .font: font]))
    }
    return s
}

func symbol(_ s: State, on ground: NSColor = Palette.key) -> NSImage? {
    let name: String
    switch s {
    case .blocked: name = "pause.circle.fill"
    case .error: name = "xmark.octagon.fill"
    case .done: name = "checkmark.circle.fill"
    case .working: name = "circle.dotted"
    case .idle: name = "minus"
    }
    if s == .working { return spinSlot }
    let colors = s == .blocked && ground == Palette.brass ? [Palette.brass, Palette.brassInk] : [ground, Palette.color(s)]
    let cfg = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        .applying(.init(paletteColors: s == .working || s == .idle ? [Palette.color(s)] : colors))
    return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(cfg)
}

func label(_ title: NSAttributedString) -> NSTextField {
    let l = NSTextField(labelWithAttributedString: title)
    l.lineBreakMode = .byTruncatingTail
    l.maximumNumberOfLines = 1
    l.usesSingleLineMode = true
    l.cell?.wraps = false
    l.setContentHuggingPriority(.init(1), for: .horizontal)
    l.setContentCompressionResistancePriority(.init(200), for: .horizontal)
    return l
}

extension AppDelegate {
    func rexKey() -> Key {
        let fallback = NSImage(systemSymbolName: "terminal", accessibilityDescription: "Rex")
        return key(NSAttributedString(), image: rexIcon ?? fallback, bezel: .clear) { [weak self] in self?.activateRex() }
    }

    func chip(_ t: Tab, showPath: Bool = true) -> Key {
        let blocked = t.state == .blocked
        let pathColor = blocked ? Palette.brassInk : Palette.muted
        let lineColor = blocked ? Palette.brassInk : (t.state == .error ? Palette.rose : Palette.ink)
        var parts: [(String, NSColor, Bool)] = []
        if showPath { parts.append((t.path + "  ", pathColor, true)) }
        parts.append((t.line, lineColor, false))
        return key(text(parts), image: symbol(t.state, on: blocked ? Palette.brass : Palette.key), bezel: blocked ? Palette.brass : Palette.key) { [weak self] in self?.jump(t) }
    }

    func needsYouFirst() -> [NSView] {
        let live = snap.byUrgency.filter { $0.state != .idle }
        if live.isEmpty {
            let idle = snap.tabs.count
            return [label(text([("nothing needs you", Palette.ink, false), ("   \(idle) tabs idle", Palette.muted, true)]))]
        }
        return live.map { chip($0) } + [label(NSAttributedString())]
    }

    func sessionRail() -> [NSView] {
        var views: [NSView] = []
        for s in snap.sessions {
            if s.id == currentSession {
                let name = key(text([(s.label.lowercased(), Palette.muted, true)]), image: NSImage(systemSymbolName: "square.stack", accessibilityDescription: "session")) { [weak self] in
                    self?.switchSession()
                }
                name.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
                views.append(name)
                for t in s.tabs {
                    let isActive = t.windowID == s.activeWindow
                    let bezel = t.state == .blocked ? Palette.brass : (isActive ? Palette.keyLit : Palette.key)
                    let ink = t.state == .blocked ? Palette.brassInk : Palette.ink
                    views.append(key(text([(t.label, ink, false)]), image: symbol(t.state, on: bezel), bezel: bezel, maxWidth: 160) { [weak self] in self?.jump(t) })
                }
            } else {
                var parts: [(String, NSColor, Bool)] = [(s.label.lowercased() + " ", Palette.ink, true)]
                for t in s.tabs { parts.append(("\u{25AE}", Palette.color(t.state), false)) }
                let urgent = s.mostUrgent
                views.append(key(text(parts), bezel: urgent?.state == .blocked ? Palette.keyLit : Palette.key, maxWidth: 200) { [weak self] in
                    if let t = urgent { self?.jump(t) }
                })
            }
        }
        views.append(label(NSAttributedString()))
        return views
    }

    func focusAndAct() -> [NSView] {
        guard let here = current?.activeTab else { return [label(text([("no rex sessions", Palette.muted, false)]))] }
        let attention = snap.byUrgency.filter { $0.state.rawValue <= State.done.rawValue }
        let target = attention.isEmpty ? here : attention[cycle % attention.count]
        var views: [NSView] = [
            key(text([(here.path, Palette.ink, true)]), bezel: Palette.keyLit, maxWidth: 180) { [weak self] in self?.jump(here) },
        ]
        let ticker = NSStackView(views: [
            NSImageView(image: symbol(target.state) ?? NSImage()),
            label(text([(target.path + "  ", Palette.muted, true), (target.line, Palette.ink, false)])),
        ])
        ticker.spacing = 6
        ticker.setHuggingPriority(.init(1), for: .horizontal)
        views.append(ticker)

        if attention.count > 1 {
            views.append(key(text([("\(attention.count - 1) more", Palette.muted, true)]), image: NSImage(systemSymbolName: "chevron.right", accessibilityDescription: "next")) { [weak self] in
                self?.cycle += 1
                self?.render()
            })
        }

        let primary = { (t: String, h: @escaping () -> Void) in key(text([(t, Palette.brassInk, false)]), bezel: Palette.brass, h) }
        let plain = { (t: String, h: @escaping () -> Void) in key(text([(t, Palette.ink, false)]), h) }

        switch (target.state, target.kind) {
        case (.blocked, "permission"):
            views.append(primary("allow") { [weak self] in self?.sendKey(target, "enter") })
            views.append(plain("deny") { [weak self] in self?.sendKey(target, "escape") })
            views.append(plain("open") { [weak self] in self?.jump(target) })
        case (.blocked, _):
            views.append(primary("answer") { [weak self] in self?.jump(target) })
        case (.done, _), (.error, _):
            views.append(primary("open") { [weak self] in self?.jump(target) })
        default:
            let block = here.focusedBlock ?? ""
            views.append(plain("split") { [weak self] in
                Rex.background([["split", "-s", here.sessionID, "-b", block, "--split=right"]]) { self?.activateRex(); self?.poll() }
            })
            views.append(plain("new tab") { [weak self] in
                Rex.background([["window", "new", "-s", here.sessionID]]) { self?.activateRex(); self?.poll() }
            })
        }
        return views
    }
}
