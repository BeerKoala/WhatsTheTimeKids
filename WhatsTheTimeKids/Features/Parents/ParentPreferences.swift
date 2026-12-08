//
//  ParentPreferences.swift
//  WhatsTheTimeKids
//
//  Created by Alex Dess.
//  Modified by Beer_Koala.
//

import Foundation
import Observation

enum InterfaceLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case german = "de"
    case english = "en"
    case russian = "ru"

    var id: String { rawValue }

    func pick(de: String, en: String, ru: String) -> String {
        learningLanguage.pick(de: de, en: en, ru: ru)
    }
}

/// Parent choices that stay on this device: the child's language and the clock format.
@MainActor
@Observable
final class ParentPreferences {
    private enum Keys {
        static let language = "parent.language"
        static let followsDeviceLanguage = "parent.follows-device-language"
        static let uses24HourClock = "parent.uses-24-hour-clock"
        static let followsDeviceClockFormat = "parent.follows-device-clock-format"
    }

    private let defaults: UserDefaults

    var language: InterfaceLanguage {
        didSet { defaults.set(language.rawValue, forKey: Keys.language) }
    }

    var followsDeviceLanguage: Bool {
        didSet {
            defaults.set(followsDeviceLanguage, forKey: Keys.followsDeviceLanguage)
            refreshDeviceLanguage()
        }
    }

    /// Exercises are written from 0:00 to 23:59 instead of 1:00 to 12:59.
    var uses24HourClock: Bool {
        didSet { defaults.set(uses24HourClock, forKey: Keys.uses24HourClock) }
    }

    /// Like the language, the clock format follows iOS (Settings → General →
    /// Date & Time, which defaults to the region) until a parent chooses one.
    var followsDeviceClockFormat: Bool {
        didSet {
            defaults.set(followsDeviceClockFormat, forKey: Keys.followsDeviceClockFormat)
            refreshDeviceClockFormat()
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Existing explicit choices remain valid; new installations follow iOS.
        let followsDevice = defaults.object(forKey: Keys.followsDeviceLanguage) as? Bool
            ?? (defaults.string(forKey: Keys.language) == nil)
        self.followsDeviceLanguage = followsDevice
        self.language = followsDevice ? Self.deviceLanguage() : (InterfaceLanguage(
            rawValue: defaults.string(forKey: Keys.language) ?? "en"
        ) ?? .english)
        let followsDeviceClock = defaults.object(forKey: Keys.followsDeviceClockFormat) as? Bool
            ?? (defaults.object(forKey: Keys.uses24HourClock) == nil)
        self.followsDeviceClockFormat = followsDeviceClock
        self.uses24HourClock = followsDeviceClock
            ? Self.deviceUses24HourClock()
            : defaults.bool(forKey: Keys.uses24HourClock)
    }

    static func deviceLanguage(preferredLanguages: [String] = Locale.preferredLanguages) -> InterfaceLanguage {
        let preferred = preferredLanguages.first?.lowercased() ?? ""
        if preferred.hasPrefix("de") { return .german }
        if preferred.hasPrefix("ru") { return .russian }
        return .english
    }

    func refreshDeviceLanguage() {
        if followsDeviceLanguage { language = Self.deviceLanguage() }
    }

    /// The `j` template yields the hour style the user prefers, including the
    /// 24-Hour Time switch; an `a` (AM/PM marker) means a twelve-hour clock.
    static func deviceUses24HourClock(locale: Locale = .autoupdatingCurrent) -> Bool {
        let format = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: locale) ?? ""
        return !format.contains("a")
    }

    func refreshDeviceClockFormat() {
        if followsDeviceClockFormat { uses24HourClock = Self.deviceUses24HourClock() }
    }

    func resetForUITesting() {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("--ui-testing"),
              !arguments.contains("--ui-testing-preserve-state") else { return }
        followsDeviceLanguage = false
        followsDeviceClockFormat = false
        uses24HourClock = arguments.contains("--24-hour-clock")
        language = arguments.contains("--english") ? .english
            : arguments.contains("--russian") ? .russian : .german
        #endif
    }
}
