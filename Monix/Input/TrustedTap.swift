import UIKit
import WebKit

/// Справжнє («довірене») торкання вебвʼю: подія йде через UIKit, тож сторінка бачить isTrusted = true.
/// Потрібне там, де сайт відкидає програмні кліки (YouTube «Пропустити рекламу»). Використовує приватні виклики UIKit,
/// кожен перевіряється перед викликом; якщо чогось нема, повертає false і сторінка натискає запасним способом.
enum TrustedTap {
    private typealias SetPoint = @convention(c) (AnyObject, Selector, CGPoint, Bool) -> Void
    private typealias SetInt = @convention(c) (AnyObject, Selector, Int) -> Void
    private typealias SetBool = @convention(c) (AnyObject, Selector, Bool) -> Void
    private typealias SetDouble = @convention(c) (AnyObject, Selector, Double) -> Void
    private typealias SetObj = @convention(c) (AnyObject, Selector, AnyObject?) -> Void
    private typealias SetObjBool = @convention(c) (AnyObject, Selector, AnyObject?, Bool) -> Void
    private typealias SetPtr = @convention(c) (AnyObject, Selector, UnsafeMutableRawPointer?) -> Void

    private typealias HIDHand = @convention(c) (CFAllocator?, UInt64, UInt32, UInt32, UInt32, UInt32, UInt32, Double, Double, Double, Double, Double, UInt8, UInt8, UInt32) -> UnsafeMutableRawPointer?
    private typealias HIDFinger = @convention(c) (CFAllocator?, UInt64, UInt32, UInt32, UInt32, Double, Double, Double, Double, Double, UInt8, UInt8, UInt32) -> UnsafeMutableRawPointer?
    private typealias HIDAppend = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, UInt32) -> Void
    private typealias HIDSetInt = @convention(c) (UnsafeMutableRawPointer?, UInt32, Int) -> Void

    private static func imp<T>(_ o: NSObject, _ name: String, _ t: T.Type) -> (T, Selector)? {
        let sel = Selector(name)
        guard o.responds(to: sel), let m = o.method(for: sel) else { return nil }
        return (unsafeBitCast(m, to: T.self), sel)
    }

    private static func hidEvent(x: Double, y: Double, touching: Bool) -> UnsafeMutableRawPointer? {
        guard let h = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW),
              let a = dlsym(h, "IOHIDEventCreateDigitizerEvent"),
              let b = dlsym(h, "IOHIDEventCreateDigitizerFingerEvent"),
              let c = dlsym(h, "IOHIDEventAppendEvent") else { return nil }
        let hand = unsafeBitCast(a, to: HIDHand.self)
        let finger = unsafeBitCast(b, to: HIDFinger.self)
        let append = unsafeBitCast(c, to: HIDAppend.self)
        let t = mach_absolute_time()
        let mask: UInt32 = touching ? 3 : 1   // range | touch
        guard let ev = hand(kCFAllocatorDefault, t, 3, 0, 0, mask, 0, 0, 0, 0, 0, 0, 1, touching ? 1 : 0, 0) else { return nil }
        if let d = dlsym(h, "IOHIDEventSetIntegerValue") {
            unsafeBitCast(d, to: HIDSetInt.self)(ev, 0xB0019, 1)   // IsDisplayIntegrated
        }
        if let f = finger(kCFAllocatorDefault, t, 1, 2, mask, x, y, 0, touching ? 1 : 0, 0, 1, touching ? 1 : 0, 0) {
            append(ev, f, 0)
        }
        return ev
    }

    /// Торкання в точці `local` (координати вебвʼю). Повертає опис результату для діагностики.
    static func tap(_ web: WKWebView, at local: CGPoint) -> String {
        guard let window = web.window else { return "нема вікна" }
        let pt = web.convert(local, to: window)
        guard let view = window.hitTest(pt, with: nil) else { return "hitTest порожній" }
        guard let cls = NSClassFromString("UITouch") as? NSObject.Type else { return "нема UITouch" }
        let app = UIApplication.shared
        guard app.responds(to: Selector(("_touchesEvent"))),
              let evObj = app.perform(Selector(("_touchesEvent")))?.takeUnretainedValue() as? UIEvent else { return "нема _touchesEvent" }

        func make(_ phase: Int) -> NSObject? {
            let t = cls.init()
            guard let (setWin, sw) = imp(t, "setWindow:", SetObj.self),
                  let (setView, sv) = imp(t, "setView:", SetObj.self),
                  let (setLoc, sl) = imp(t, "_setLocationInWindow:resetPrevious:", SetPoint.self),
                  let (setPhase, sp) = imp(t, "setPhase:", SetInt.self),
                  let (setTap, st) = imp(t, "setTapCount:", SetInt.self),
                  let (setTime, stt) = imp(t, "setTimestamp:", SetDouble.self) else { return nil }
            setWin(t, sw, window)
            setView(t, sv, view)
            setLoc(t, sl, pt, true)
            setPhase(t, sp, phase)
            setTap(t, st, 1)
            setTime(t, stt, ProcessInfo.processInfo.systemUptime)
            if let (f, s) = imp(t, "_setIsFirstTouchForView:", SetBool.self) { f(t, s, true) }
            if let (f, s) = imp(t, "setGestureView:", SetObj.self) { f(t, s, view) }
            let size = window.bounds.size
            if size.width > 0, size.height > 0, let (f, s) = imp(t, "_setHidEvent:", SetPtr.self) {
                f(t, s, hidEvent(x: Double(pt.x / size.width), y: Double(pt.y / size.height), touching: phase != 3))
            }
            return t
        }

        func send(_ t: NSObject) -> Bool {
            guard evObj.responds(to: Selector(("_clearTouches"))),
                  let (add, sa) = imp(evObj, "_addTouch:forDelayedDelivery:", SetObjBool.self) else { return false }
            _ = evObj.perform(Selector(("_clearTouches")))
            add(evObj, sa, t, false)
            if let (f, s) = imp(evObj, "_setTimestamp:", SetDouble.self) { f(evObj, s, ProcessInfo.processInfo.systemUptime) }
            app.sendEvent(evObj)
            return true
        }

        guard let down = make(0) else { return "UITouch: нема потрібних методів" }
        guard send(down) else { return "UIEvent: нема потрібних методів" }
        let hit = String(describing: type(of: view))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            if let up = make(3) { _ = send(up) }
        }
        return "торкання надіслано в \(hit)"
    }
}
