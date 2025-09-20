import SwiftUI

@main
struct HeatProtectionApp: App {
    @StateObject private var monitor = BatteryMonitor()

    var body: some Scene {
        MenuBarExtra(content: {
            // The popover content shown when the user clicks the menu bar item
            ContentView()
                .environmentObject(monitor)
                .frame(width: 320)
        }, label: {
            // Compact label in the menu bar: battery % and temp
            HStack(spacing: 4) {
//                Text("\(monitor.percentage)%")
                Text(String(format: "%.0f°", monitor.temperatureC))
                    .foregroundStyle(monitor.temperatureC >= monitor.temperatureThresholdC ? .red : .primary)
            }
        })
        .menuBarExtraStyle(.window)
        
        Settings {
            SettingsView()
                .environmentObject(monitor)
        }
    }
}
