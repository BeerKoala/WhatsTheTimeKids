//
//  LearningLanguage.swift
//  WhatsTheTimeKids
//
//  Created by Alex Dess.
//  Modified by Beer_Koala.
//

import Foundation

/// Languages that are available throughout the learning experience.
public enum LearningLanguage: String, CaseIterable, Codable, Identifiable, Sendable {
    case german = "de"
    case english = "en"
    case russian = "ru"

    public var id: String { rawValue }

    public var speechLocaleIdentifier: String {
        switch self {
        case .german: "de-DE"
        case .english: "en-US"
        case .russian: "ru-RU"
        }
    }

    /// A short label that remains understandable when the other language is active.
    public var pickerLabel: String {
        switch self {
        case .german: "Deutsch"
        case .english: "English"
        case .russian: "Русский"
        }
    }

    /// Chooses the text written for this language.
    public func pick(de: String, en: String, ru: String) -> String {
        switch self {
        case .german: de
        case .english: en
        case .russian: ru
        }
    }
}

/// Russian nouns agree with the number in front of them:
/// 1 звезда, 2 звезды, 5 звёзд, 11 звёзд, 21 звезда.
public enum RussianPlural {
    public static func form(_ number: Int, one: String, few: String, many: String) -> String {
        let value = abs(number)
        let lastTwo = value % 100
        let last = value % 10
        if (11...14).contains(lastTwo) { return many }
        if last == 1 { return one }
        if (2...4).contains(last) { return few }
        return many
    }
}
