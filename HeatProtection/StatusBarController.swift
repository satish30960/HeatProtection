#if os(macOS)
import AppKit
import SwiftUI

final class StatusBarController: NSObject {
    static let shared = StatusBarController()

    private var statusItem: NSStatusItem?
    private var statusMenu: NSMenu?
    private var dynamicItem: NSMenuItem?
    private var installed = false

    private override init() {
        super.init()
    }

    func installIfNeeded(with monitor: BatteryMonitor) {
        if installed {
            refresh(with: monitor)
            return
        }
        installed = true

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem = item

        if let button = item.button {
            if let img = NSImage(systemSymbolName: monitor.shouldInhibitCharging ? "battery.100.exclamationmark" : (monitor.isCharging ? "battery.100.bolt" : "battery.100"), accessibilityDescription: "Battery") {
                img.isTemplate = true
                button.image = img
            } else {
                let dot = NSImage(size: NSSize(width: 18, height: 18))
                dot.isTemplate = true
                button.image = dot
            }
        }

        let menu = NSMenu()
        self.statusMenu = menu

        let titleItem = NSMenuItem(title: "Battery Monitor", action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)

        let current = String(format: "%.1f°C • %d%%", monitor.temperatureC, monitor.percentage)
        let dyn = NSMenuItem(title: current, action: nil, keyEquivalent: "")
        dyn.isEnabled = false
        menu.addItem(dyn)
        self.dynamicItem = dyn

        menu.addItem(NSMenuItem.separator())

        let openItem = NSMenuItem(title: "Open Window", action: #selector(openMainWindow), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
    }

    func refresh(with monitor: BatteryMonitor) {
        guard let button = statusItem?.button else { return }
        if let img = NSImage(systemSymbolName: monitor.shouldInhibitCharging ? "battery.100.exclamationmark" : (monitor.isCharging ? "battery.100.bolt" : "battery.100"), accessibilityDescription: "Battery") {
            img.isTemplate = true
            button.image = img
        }
        let current = String(format: "%.1f°C • %d%%", monitor.temperatureC, monitor.percentage)
        dynamicItem?.title = current
    }

    @objc private func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
#endif
