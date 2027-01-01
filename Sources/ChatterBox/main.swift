import AppKit

let application = NSApplication.shared
let appDelegate = AppDelegate()
application.delegate = appDelegate
// A menu bar app. It becomes an ordinary one only while a window is open.
application.setActivationPolicy(.accessory)
application.run()
