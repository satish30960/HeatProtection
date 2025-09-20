import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var monitor: BatteryMonitor
    
    var body: some View {
        VStack {
            Form {
                Section("Charge Limit") {
                    Section {
                        Toggle(isOn: $monitor.limitChargingEnabled) {
                            Text("Enable Charge Limit")
                                .font(.body)
                        }
                        .help("Pause charging when the battery reaches the selected limit.")
                        .toggleStyle(.switch)
                        
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Battery Charge Limit")
                                    .font(.body)
                                Spacer()
                                HStack(spacing: 4) {
                                    TextField(
                                        "20–100",
                                        value: Binding(
                                            get: { monitor.chargeLimit },
                                            set: { monitor.chargeLimit = min(100, max(20, $0)) }
                                        ),
                                        format: .number
                                    )
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 80)
                                    .multilineTextAlignment(.center)
                                    Text("%")
                                        .font(.body)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .disabled(!monitor.limitChargingEnabled)
                            
                            Text("For longevity, many users choose 50–80%.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    
                    Section("Heat Protection") {
                        Section {
                            VStack(spacing: 12) {
                                HStack {
                                    Label("Temperature Threshold", systemImage: "thermometer.medium")
                                        .font(.body)
                                    Spacer()
                                    Text(String(format: "%.0f°C", monitor.temperatureThresholdC))
                                        .font(.body)
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                                .help("Charging pauses when battery temperature reaches this threshold.")
                                
                                HStack {
                                    Label("Pre-alert Temperature", systemImage: "bell")
                                        .font(.body)
                                    Spacer()
                                    Text(String(format: "%.0f°C", monitor.preAlertThresholdC))
                                        .font(.body)
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                                .help("You'll receive a notification when nearing the threshold.")
                                
                                HStack {
                                    Label("Cooldown Duration", systemImage: "timer")
                                        .font(.body)
                                    Spacer()
                                    Text(String(format: "%.0f min", monitor.cooldownDuration/60))
                                        .font(.body)
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                                .help("Minimum pause duration before charging resumes.")
                                
                                HStack {
                                    Text("Heat Protection Profile")
                                        .font(.body)
                                    Spacer()
                                    Picker("Profile", selection: $monitor.activeProfile) {
                                        ForEach(BatteryMonitor.Profile.allCases) { profile in
                                            Text(profile.displayName).tag(profile)
                                        }
                                    }
                                    .pickerStyle(.menu)
                                    .frame(width: 150)
                                }
                            }
                        }
                        
                        Section("About") {
                            Section {
                                VStack(alignment: .center, spacing: 8) {
                                    Text("HeatProtection")
                                        .font(.title2)
                                        .fontWeight(.semibold)
                                    Text("Manage charging behavior to reduce battery wear and heat.")
                                        .font(.body)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.center)
                                        .lineLimit(nil)
                                }
                            }
                            .formStyle(.grouped)
                            .scrollContentBackground(.hidden)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(20)
                        .frame(minWidth: 500, idealWidth: 600, maxWidth: 700)
                        .frame(minHeight: 400, idealHeight: 500)
                    }
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    let monitor: BatteryMonitor = {
        let m = BatteryMonitor()
        m.percentage = 75
        m.temperatureC = 36.0
        m.limitChargingEnabled = true
        m.chargeLimit = 80
        return m
    }()

    SettingsView()
        .environmentObject(monitor)
}
#endif
