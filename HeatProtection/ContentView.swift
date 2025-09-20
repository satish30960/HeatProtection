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

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Charge Limit")
                        .font(.headline)
                    Spacer()
                    Text("\(monitor.chargeLimit)%")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                HStack(alignment: .center, spacing: 12) {
                    Toggle(isOn: $monitor.limitChargingEnabled) {
                        Text("Enable")
                    }
                    .toggleStyle(.switch)
                    .help("Pause charging when the battery reaches the limit.")
                    Spacer()
                }

                HStack(spacing: 12) {
                    Slider(value: Binding(
                        get: { Double(monitor.chargeLimit) },
                        set: { monitor.chargeLimit = Int($0.rounded()) }
                    ), in: 20...100, step: 1) {
                        Text("Charge Limit")
                    }
                    .disabled(!monitor.limitChargingEnabled)

                    TextField("%", value: $monitor.chargeLimit, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 56)
                        .multilineTextAlignment(.trailing)
                        .disabled(!monitor.limitChargingEnabled)
                        .onSubmit {
                            // clamp on submit
                            if monitor.chargeLimit < 20 { monitor.chargeLimit = 20 }
                            if monitor.chargeLimit > 100 { monitor.chargeLimit = 100 }
                        }
                        .help("Click to enter a precise limit.")
                }

                Text("Tip: For longevity, many users pick 50–80%. 80% is a practical everyday choice.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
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

