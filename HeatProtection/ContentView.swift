import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var monitor: BatteryMonitor

    var body: some View {
        VStack(spacing: 16) {
            Text("Battery Monitor")
                .font(.title2)
                .bold()

            HStack {
                Text("Charge:")
                Spacer()
                Text("\(monitor.percentage)%")
            }

            HStack {
                Text("Temperature:")
                Spacer()
                Text(String(format: "%.1f °C", monitor.temperatureC))
                    .foregroundStyle(
                        monitor.temperatureC >= monitor.temperatureThresholdC ? .red :
                        (monitor.temperatureC >= max(0, monitor.temperatureThresholdC - 5) ? .orange : .primary)
                    )
                    .animation(.easeInOut(duration: 0.2), value: monitor.temperatureC)
            }

            HStack {
                Text("Protection:")
                Spacer()
                Text(monitor.protectionStatus)
                    .foregroundStyle(monitor.shouldInhibitCharging ? .orange : .secondary)
                    .multilineTextAlignment(.trailing)
            }

            HStack {
                Text("Charging:")
                Spacer()
                Text(monitor.shouldInhibitCharging ? "⏸️ Paused" : (monitor.isCharging ? "⚡︎ Charging" : "🔋 On Battery"))
            }

            Spacer()
            Text("Updates every 5 mins • 5 min cooldown")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
        .navigationTitle("Battery Monitor")
        .padding()
        .frame(width: 320, height: 220)
    }
}

#if DEBUG
#Preview {
    let monitor = BatteryMonitor()
    // Provide stable values and avoid any heavy/system work in previews
    monitor.percentage = 72
    monitor.temperatureC = 36.5
    monitor.temperatureThresholdC = 40
    monitor.isCharging = false
    monitor.shouldInhibitCharging = false
    monitor.protectionStatus = "Normal"

    return ContentView()
        .environmentObject(monitor)
}
#endif
