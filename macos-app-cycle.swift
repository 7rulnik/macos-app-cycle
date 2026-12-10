// macos-app-cycle — switch to an app, or cycle its windows if it is already in front.
//
//   macos-app-cycle "/Applications/Google Chrome.app"
//
// Everything happens on the "active display": the display under the mouse pointer.
//
// App not frontmost        → switch to it, bringing forward its front-most window on the active
//                            display (if it has none there, it opens as usual)
// App frontmost, 0 wins    → reopen (app usually creates a new window)
// Current window elsewhere → bring forward its front-most window on the active display
// Current window here      → raise its back-most window on the active display, so repeated
//                            presses visit every window on that display
// No window on the active display → behave as if the current window's display were active
//
// Needs Accessibility permission for the app that runs it.
// Build: make install  (or: swiftc -O macos-app-cycle.swift -o macos-app-cycle)

import AppKit
import ApplicationServices

// Debug log only while ~/Library/Logs/macos-app-cycle.debug exists (touch it to enable, rm to disable).
let debugLog = NSHomeDirectory() + "/Library/Logs/macos-app-cycle.log"
let debugOn = FileManager.default.fileExists(atPath: NSHomeDirectory() + "/Library/Logs/macos-app-cycle.debug")
func log(_ msg: @autoclosure () -> String) {
  guard debugOn else { return }
  let line = "\(Date()) pid=\(getpid()) \(msg())\n"
  if let h = FileHandle(forWritingAtPath: debugLog) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); h.closeFile() }
  else { FileManager.default.createFile(atPath: debugLog, contents: line.data(using: .utf8)) }
}

func fail(_ msg: String) -> Never {
  log("FAIL " + msg)
  FileHandle.standardError.write((msg + "\n").data(using: .utf8)!)
  exit(1)
}

// In-process LaunchServices call: no /usr/bin/open subprocess. Activates a running app
// (sending reopen, so a windowless app gets a window) or launches it.
func openApp(_ url: URL) {
  let done = DispatchSemaphore(value: 0)
  NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, err in
    if let err { FileHandle.standardError.write("\(err.localizedDescription)\n".data(using: .utf8)!) }
    done.signal()
  }
  _ = done.wait(timeout: .now() + 5)
}

func attr(_ el: AXUIElement, _ name: String) -> CFTypeRef? {
  var v: CFTypeRef?
  return AXUIElementCopyAttributeValue(el, name as CFString, &v) == .success ? v : nil
}

// Several attributes in one round trip to the app; AX error placeholders become nil.
func attrs(_ el: AXUIElement, _ names: [String]) -> [CFTypeRef?] {
  var out: CFArray?
  guard AXUIElementCopyMultipleAttributeValues(el, names as CFArray, AXCopyMultipleAttributeOptions(rawValue: 0), &out) == .success,
    let values = out as? [AnyObject], values.count == names.count
  else { return names.map { _ in nil } }
  return values.map { v in
    CFGetTypeID(v) == AXValueGetTypeID() && AXValueGetType(v as! AXValue) == .axError ? nil : v
  }
}

// Display bounds use the same top-left global coordinates as AX window positions and CGWindowList.
let displays: [CGRect] = {
  var n: UInt32 = 0
  CGGetActiveDisplayList(0, nil, &n)
  var ids = [CGDirectDisplayID](repeating: 0, count: Int(n))
  CGGetActiveDisplayList(n, &ids, &n)
  return ids.prefix(Int(n)).map { CGDisplayBounds($0) }
}()

// The display holding most of the rect.
func displayIndex(_ r: CGRect) -> Int? {
  func area(_ x: CGRect) -> CGFloat { x.isNull ? 0 : x.width * x.height }
  return displays.indices.max { area(displays[$0].intersection(r)) < area(displays[$1].intersection(r)) }
}

// Active display: the one under the mouse pointer (same global top-left coordinates).
func activeDisplay() -> Int? {
  guard let mouse = CGEvent(source: nil)?.location else { return nil }
  return displays.firstIndex { $0.contains(mouse) }
}

struct Win { let el: AXUIElement; let display: Int? }

// Standard, non-minimized windows, front to back.
func windows(of app: AXUIElement) -> [Win] {
  (attr(app, kAXWindowsAttribute) as? [AXUIElement] ?? []).compactMap { w in
    let v = attrs(w, [kAXSubroleAttribute, kAXMinimizedAttribute, kAXPositionAttribute, kAXSizeAttribute])
    guard (v[0] as? String) == kAXStandardWindowSubrole, (v[1] as? Bool) != true else { return nil }
    var origin = CGPoint.zero, size = CGSize.zero
    if let p = v[2] { AXValueGetValue(p as! AXValue, .cgPoint, &origin) }
    if let s = v[3] { AXValueGetValue(s as! AXValue, .cgSize, &size) }
    return Win(el: w, display: displayIndex(CGRect(origin: origin, size: size)))
  }
}

func raise(_ w: Win) {
  AXUIElementSetAttributeValue(w.el, kAXMainAttribute as CFString, kCFBooleanTrue)
  AXUIElementPerformAction(w.el, kAXRaiseAction as CFString)
}

let args = CommandLine.arguments
guard args.count == 2 else { fail("usage: macos-app-cycle /Applications/Some.app") }
let url = URL(fileURLWithPath: (args[1] as NSString).expandingTildeInPath)
guard let bundleID = Bundle(url: url)?.bundleIdentifier else { fail("no bundle id: \(url.path)") }

let front = NSWorkspace.shared.frontmostApplication
let trusted = AXIsProcessTrusted()
log("target=\(bundleID) front=\(front?.bundleIdentifier ?? "nil") trusted=\(trusted)")

// Switching to the app: make its window on the active display the main one first, so it is
// the one that comes forward.
guard let front, front.bundleIdentifier == bundleID else {
  var picked: Win?
  if trusted, let target = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first,
    let display = activeDisplay()
  {
    picked = windows(of: AXUIElementCreateApplication(target.processIdentifier)).first { $0.display == display }
    log("switch: active display=\(display) picked=\(picked != nil)")
  }
  if let picked { raise(picked) }
  openApp(url)
  if let picked { raise(picked) }
  exit(0)
}

// Privacy & Security → Accessibility ("Device Control and Data Access" on macOS 27).
let accessibilitySettings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

guard trusted else {
  NSWorkspace.shared.open(accessibilitySettings)
  fail("""
    macos-app-cycle needs Accessibility permission for the app that runs it.
    Opened System Settings → Privacy & Security → Accessibility (on macOS 27: "Device Control and Data Access").
    Add the app with + and switch it on. If it is already on, remove it with − and add it again \
    (a rebuilt or re-signed app keeps a stale entry).
    """)
}

// Already in front: work on the active display; if the app has no window there, on the
// display of its current window (focused, else front-most).
let axApp = AXUIElementCreateApplication(front.processIdentifier)
let all = windows(of: axApp)
let focused = attr(axApp, kAXFocusedWindowAttribute).map { $0 as! AXUIElement }
let current = all.first { w in focused.map { CFEqual(w.el, $0) } ?? false } ?? all.first
let mouseDisplay = activeDisplay()
let display = all.contains { $0.display == mouseDisplay } ? mouseDisplay : current?.display
let here = all.filter { $0.display == display }

log("cycle: windows=\(all.count) display=\(display.map(String.init) ?? "nil") here=\(here.count) currentHere=\(current?.display == display)")
if all.isEmpty {
  openApp(url)
} else if current?.display != display, let first = here.first {
  raise(first)  // current window is on another display: come over to this one
} else if here.count > 1, let next = here.last {
  raise(next)
}
