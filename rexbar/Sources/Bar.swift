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
    static let unread = NSColor(srgbRed: 0.36, green: 0.63, blue: 1.0, alpha: 1)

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
    var unread = false { didSet { needsLayout = true } }
    var dot: NSView?

    override func layout() {
        super.layout()
        layoutDot()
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

extension Key {
    func layoutDot() {
        guard unread, let cell = cell else { dot?.removeFromSuperview(); dot = nil; return }
        let v = dot ?? {
            let v = NSView()
            v.wantsLayer = true
            v.layer?.backgroundColor = Palette.unread.cgColor
            v.layer?.cornerRadius = 3.5
            addSubview(v)
            dot = v
            return v
        }()
        let r = cell.imageRect(forBounds: bounds)
        v.frame = NSRect(x: r.maxX - 3.5, y: (isFlipped ? r.minY : r.maxY) - 3.5, width: 7, height: 7)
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
    case .working: return spinSlot
    case .blocked: name = "pause.circle.fill"
    case .error: name = "xmark.octagon.fill"
    case .done: name = "checkmark.circle.fill"
    case .idle: name = "minus"
    }
    let colors = s == .idle ? [Palette.color(s)] : s == .blocked && ground == Palette.brass ? [Palette.brass, Palette.brassInk] : [ground, Palette.color(s)]
    let cfg = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold).applying(.init(paletteColors: colors))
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

    func barViews() -> [NSView] {
        var views: [NSView] = []
        for s in snap.sessions where s.id == currentSession {
            let name = key(text([(s.label.lowercased(), Palette.muted, true)]), image: NSImage(systemSymbolName: "square.stack", accessibilityDescription: "session")) { [weak self] in
                self?.switchSession()
            }
            name.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
            views.append(name)
            for t in s.tabs {
                let isActive = t.windowID == s.activeWindow
                let bezel = t.state == .blocked ? Palette.brass : (isActive ? Palette.keyLit : Palette.key)
                let ink = t.state == .blocked ? Palette.brassInk : Palette.ink
                let k = key(text([(String(t.label.prefix(10)).trimmingCharacters(in: .whitespaces), ink, false)]), image: symbol(t.state, on: bezel), bezel: bezel, maxWidth: 160) { [weak self] in self?.jump(t) }
                k.unread = unread.contains(t.windowID)
                views.append(k)
            }
        }
        views.append(label(NSAttributedString()))
        return views
    }
}
