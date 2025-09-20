//
//  BatteryMonitor.swift
//  HeatProtection
//
//  Created by Vamanapalli Satish Kumar on 20/09/25.
//
import Foundation
import Combine
import IOKit.ps
import IOKit
import UserNotifications

@MainActor
final class BatteryMonitor: ObservableObject {
    @Published var percentage: Int = 0
    @Published var isCharging: Bool = false
    @Published var temperatureC: Double = 0.0
    // Charge Limit feature
    @Published var chargeLimit: Int = UserDefaults.standard.integer(forKey: "BatteryMonitor.chargeLimit") == 0 ? 80 : UserDefaults.standard.integer(forKey: "BatteryMonitor.chargeLimit") {
        didSet {
            // Clamp between 20 and 100 to avoid extreme values
            if chargeLimit < 20 { chargeLimit = 20 }
            if chargeLimit > 100 { chargeLimit = 100 }
            UserDefaults.standard.set(chargeLimit, forKey: "BatteryMonitor.chargeLimit")
        }
    }
    /// If true, charging will be paused once percentage reaches or exceeds chargeLimit.
    @Published var limitChargingEnabled: Bool = UserDefaults.standard.object(forKey: "BatteryMonitor.limitChargingEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(limitChargingEnabled, forKey: "BatteryMonitor.limitChargingEnabled") }
    }
    /// Convenience: whether the current SOC is at or above the target.
    var isAtOrAboveChargeLimit: Bool { percentage >= chargeLimit }
    // Phase 2 – Protection Logic
    @Published var shouldInhibitCharging: Bool = false
    @Published var protectionStatus: String = "Idle"

    // Phase 3 – Extras
    struct LogEntry: Identifiable, Codable {
        let id: UUID
        let timestamp: Date
        let temperatureC: Double
        let percentage: Int
        let isCharging: Bool
        let inhibited: Bool
        let note: String?

        init(timestamp: Date, temperatureC: Double, percentage: Int, isCharging: Bool, inhibited: Bool, note: String? = nil) {
            self.id = UUID()
            self.timestamp = timestamp
            self.temperatureC = temperatureC
            self.percentage = percentage
            self.isCharging = isCharging
            self.inhibited = inhibited
            self.note = note
        }
    }

    enum Profile: String, CaseIterable, Codable, Identifiable {
        case work
        case gaming
        case idle
        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .work: return "Work"
            case .gaming: return "Gaming"
            case .idle: return "Idle"
            }
        }

        // Tunables per profile
        var temperatureThresholdC: Double {
            switch self {
            case .work: return 40
            case .gaming: return 38 // more aggressive
            case .idle: return 42 // more relaxed
            }
        }
        var preAlertThresholdC: Double {
            switch self {
            case .work: return 35
            case .gaming: return 34
            case .idle: return 36
            }
        }
        var cooldownDuration: TimeInterval {
            switch self {
            case .work: return 5 * 60
            case .gaming: return 8 * 60
            case .idle: return 3 * 60
            }
        }
        var notificationCooldown: TimeInterval {
            switch self {
            case .work: return 15 * 60
            case .gaming: return 10 * 60
            case .idle: return 20 * 60
            }
        }
    }

    @Published private(set) var logs: [LogEntry] = []
    private let maxLogs = 500

    @Published var activeProfile: Profile = .work {
        didSet { apply(profile: activeProfile) }
    }

    // Configuration (overridden by active profile)
    var temperatureThresholdC: Double = 40.0 // start inhibiting at or above this temp
    var cooldownDuration: TimeInterval = 5 * 60 // 5 minutes
    var preAlertThresholdC: Double = 35.0 // notify user before inhibition threshold
    var notificationCooldown: TimeInterval = 15 * 60 // 15 minutes between alerts

    private var timer: Timer?
    private var cooldownUntil: Date?
    private var lastNotificationAt: Date?

    init() {
        requestNotificationAuthorization()
        start()

        // Load saved profile and apply
        if let raw = UserDefaults.standard.string(forKey: "BatteryMonitor.activeProfile"),
           let saved = Profile(rawValue: raw) {
            self.activeProfile = saved
        }
        apply(profile: activeProfile)
    }

    private func apply(profile: Profile) {
        self.temperatureThresholdC = profile.temperatureThresholdC
        self.preAlertThresholdC = profile.preAlertThresholdC
        self.cooldownDuration = profile.cooldownDuration
        self.notificationCooldown = profile.notificationCooldown
        UserDefaults.standard.set(profile.rawValue, forKey: "BatteryMonitor.activeProfile")
        log(note: "Applied profile: \(profile.displayName)")
    }

    func start(interval: TimeInterval = 5.0) {
        stop()
        // Use selector-based timer to avoid capturing `self` in a @Sendable closure (Swift 6 safe)
        timer = Timer.scheduledTimer(timeInterval: interval,
                                     target: self,
                                     selector: #selector(tick),
                                     userInfo: nil,
                                     repeats: true)
        if let timer {
            RunLoop.current.add(timer, forMode: .common)
        }
        // Perform an immediate update on start
        update()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func requestNotificationAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            // We are on the main actor; no UI changes needed here. Log only if needed.
            if let error = error {
                print("Notification auth error: \(error)")
            }
        }
    }

    private func sendTemperatureAlertNotification(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(identifier: UUID().uuidString,
                                            content: content,
                                            trigger: nil)
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Failed to schedule notification: \(error)")
            }
        }
        lastNotificationAt = Date()
    }

    private func log(note: String? = nil) {
        let entry = LogEntry(timestamp: Date(),
                             temperatureC: temperatureC,
                             percentage: percentage,
                             isCharging: isCharging,
                             inhibited: shouldInhibitCharging,
                             note: note)
        logs.append(entry)
        if logs.count > maxLogs {
            logs.removeFirst(logs.count - maxLogs)
        }
    }

    @objc private func tick() {
        // We're isolated to the main actor for this type, so this is safe.
        update()
    }

    private func update() {
        updatePowerSource()
        updateTemperature()
        evaluateProtection()
        log()
    }

    private func updatePowerSource() {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return }
        guard let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return }

        for ps in list {
            if let desc = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any] {
                if let current = desc[kIOPSCurrentCapacityKey as String] as? Int,
                   let max = desc[kIOPSMaxCapacityKey as String] as? Int {
                    percentage = Int(Double(current) / Double(max) * 100)
                }
                if let charging = desc[kIOPSIsChargingKey as String] as? Bool {
                    isCharging = charging
                }
            }
        }
    }

    private func updateTemperature() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault,
                                                  IOServiceNameMatching("AppleSmartBattery"))
        if service == 0 { return }
        defer { IOObjectRelease(service) }

        if let prop = IORegistryEntryCreateCFProperty(service,
                                                      "Temperature" as CFString,
                                                      kCFAllocatorDefault,
                                                      0)?.takeUnretainedValue() {
            if let num = prop as? NSNumber {
                let raw = num.doubleValue
                // On most Macs: value is in 0.1°C or 0.01°C
                if raw > 200 { // e.g. 3500 = 35.00°C
                    temperatureC = raw / 100.0
                } else {
                    temperatureC = raw
                }
            }
        }
    }

    // MARK: - Protection Logic with Hysteresis
    private func evaluateProtection() {
        let now = Date()

        // If we're in cooldown, remain inhibiting until cooldown expires
        if let until = cooldownUntil {
            if now < until {
                if !shouldInhibitCharging { shouldInhibitCharging = true }
                protectionStatus = "Cooling down… resumes at \(DateFormatter.shortTime.string(from: until))"
                return
            } else {
                cooldownUntil = nil
            }
        }

        // Pre-alert notification (does not change charging behavior)
        if temperatureC >= preAlertThresholdC && temperatureC < temperatureThresholdC {
            let now = Date()
            let shouldNotify: Bool
            if let last = lastNotificationAt {
                shouldNotify = now.timeIntervalSince(last) >= notificationCooldown
            } else {
                shouldNotify = true
            }
            if shouldNotify {
                sendTemperatureAlertNotification(title: "Battery warming up",
                                                body: String(format: "Battery temperature reached %.1f°C", temperatureC))
                log(note: String(format: "Pre-alert at %.1f°C", temperatureC))
            }
        }

        // Decide based on current temperature
        if temperatureC >= temperatureThresholdC {
            // Enter inhibit state and start cooldown window
            if !shouldInhibitCharging {
                shouldInhibitCharging = true
                // Notify when we start inhibiting
                if protectionStatus.hasPrefix("Idle") || protectionStatus.hasPrefix("Cooling") {
                    sendTemperatureAlertNotification(title: "Charging paused due to high battery temp",
                                                    body: String(format: "Charging paused at %.1f°C", temperatureC))
                    log(note: String(format: "Inhibit ON at %.1f°C", temperatureC))
                }
            }
            if cooldownUntil == nil {
                cooldownUntil = now.addingTimeInterval(cooldownDuration)
            }
            protectionStatus = "Inhibiting charging (T=\(String(format: "%.1f", temperatureC))°C)"
        } else {
            // Temperature is below threshold and not in cooldown => resume
            if shouldInhibitCharging {
                shouldInhibitCharging = false
                sendTemperatureAlertNotification(title: "Charging resumed",
                                                body: String(format: "Temperature dropped to %.1f°C", temperatureC))
                log(note: String(format: "Inhibit OFF at %.1f°C", temperatureC))
            }
            protectionStatus = "Idle (T=\(String(format: "%.1f", temperatureC))°C)"
        }

        // Enforce Charge Limit inhibition (takes effect in addition to temperature logic)
        if limitChargingEnabled {
            if isAtOrAboveChargeLimit {
                if !shouldInhibitCharging {
                    shouldInhibitCharging = true
                    protectionStatus = "Charge limit reached (\(percentage)%)"
                } else if protectionStatus.hasPrefix("Idle") {
                    protectionStatus = "Charge limit reached (\(percentage)%)"
                }
            } else {
                // Below limit: only clear inhibit if not required by heat protection
                // If heat protection already set inhibit, keep it.
                // We infer heat protection active if protectionStatus contains "Inhibiting charging" or "Cooling".
                let heatActive = protectionStatus.contains("Inhibiting charging") || protectionStatus.contains("Cooling")
                if !heatActive {
                    if shouldInhibitCharging {
                        shouldInhibitCharging = false
                        protectionStatus = "Charging allowed (below limit)"
                    }
                }
            }
        }
    }
}

private extension DateFormatter {
    static let shortTime: DateFormatter = {
        let df = DateFormatter()
        df.timeStyle = .short
        df.dateStyle = .none
        return df
    }()
}

