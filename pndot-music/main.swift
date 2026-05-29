import Cocoa

private let app = NSApplication.shared
private let appDelegate = AppDelegate()

app.delegate = appDelegate
app.setActivationPolicy(.regular)
app.run()
