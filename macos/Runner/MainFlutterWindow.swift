import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let controller = FlutterViewController()
    contentViewController = controller
    RegisterGeneratedPlugins(registry: controller)
    super.awakeFromNib()

    let name = "HealthCapitalMain"
    if !setFrameUsingName(name, force: true),
       let area = (screen ?? NSScreen.main)?.visibleFrame {
      let width = min(1520, area.width)
      let height = min(930, area.height, max(720, width - 580))
      setFrame(NSRect(x: area.midX - width / 2, y: area.midY - height / 2,
                      width: width, height: height), display: true)
    }
    setFrameAutosaveName(name)
  }
}
