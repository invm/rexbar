import AppKit

// Private DFRFoundation and NSTouchBar calls, the same ones MTMR and Pock use.
// They let a background app keep its bar on screen over every app. Any macOS update can remove them.
enum PrivateTouchBar {
    private static let dfr = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW)

    static func setControlStripPresence(_ id: NSTouchBarItem.Identifier, _ on: Bool) {
        typealias F = @convention(c) (NSString, Bool) -> Void
        guard let dfr, let sym = dlsym(dfr, "DFRElementSetControlStripPresenceForIdentifier") else { return }
        unsafeBitCast(sym, to: F.self)(id.rawValue as NSString, on)
    }

    static func showsCloseBox(_ on: Bool) {
        typealias F = @convention(c) (Bool) -> Void
        guard let dfr, let sym = dlsym(dfr, "DFRSystemModalShowsCloseBoxWhenFrontMost") else { return }
        unsafeBitCast(sym, to: F.self)(on)
    }

    static func addSystemTrayItem(_ item: NSTouchBarItem) {
        let sel = NSSelectorFromString("addSystemTrayItem:")
        guard NSTouchBarItem.responds(to: sel) else { return }
        _ = (NSTouchBarItem.self as AnyObject).perform(sel, with: item)
    }

    static func present(_ bar: NSTouchBar, hideControlStrip: Bool, tray: NSTouchBarItem.Identifier) {
        let sel = NSSelectorFromString("presentSystemModalTouchBar:placement:systemTrayItemIdentifier:")
        if let m = class_getClassMethod(NSTouchBar.self, sel) {
            typealias F = @convention(c) (AnyObject, Selector, NSTouchBar, Int64, NSString) -> Void
            unsafeBitCast(method_getImplementation(m), to: F.self)(NSTouchBar.self, sel, bar, hideControlStrip ? 1 : 0, tray.rawValue as NSString)
            return
        }
        let old = NSSelectorFromString("presentSystemModalTouchBar:systemTrayItemIdentifier:")
        if NSTouchBar.responds(to: old) {
            _ = (NSTouchBar.self as AnyObject).perform(old, with: bar, with: tray.rawValue as NSString)
        }
    }

    static func minimize(_ bar: NSTouchBar) {
        let sel = NSSelectorFromString("minimizeSystemModalTouchBar:")
        if NSTouchBar.responds(to: sel) { _ = (NSTouchBar.self as AnyObject).perform(sel, with: bar) }
    }
}
