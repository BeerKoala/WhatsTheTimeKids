//
//  ClockTime.swift
//  WhatsTheTimeKids
//
//  Created by Alex Dess.
//  Modified by Beer_Koala.
//

import Foundation

/// A time on a twelve-hour teaching clock.
public struct ClockTime: Hashable, Codable, Sendable {
    /// The hour on the dial, 1...12. Hands, hints and spoken readings use it.
    public let hour: Int
    public let minute: Int
    /// The hour of the day, 0...23, for exercises written in 24-hour format.
    /// `nil` for twelve-hour exercises. It only changes how the time is written.
    public let dayHour: Int?

    /// Creates a clock time and safely wraps values around a twelve-hour clock.
    /// For example, `(hour: 12, minute: 60)` becomes `1:00`.
    public init(hour: Int, minute: Int) {
        let hourIndex = Self.positiveModulo(hour, 12)
        let totalMinutes = hourIndex * 60 + minute
        let wrappedMinutes = Self.positiveModulo(totalMinutes, 12 * 60)
        let normalizedHour = wrappedMinutes / 60

        self.hour = normalizedHour == 0 ? 12 : normalizedHour
        self.minute = wrappedMinutes % 60
        self.dayHour = nil
    }

    /// Creates a time written in 24-hour format, wrapping around midnight.
    /// For example, `(dayHour: 23, minute: 60)` becomes `0:00`.
    public init(dayHour: Int, minute: Int) {
        let wrappedMinutes = Self.positiveModulo(dayHour * 60 + minute, 24 * 60)
        let normalizedDayHour = wrappedMinutes / 60
        let dialHour = normalizedDayHour % 12

        self.hour = dialHour == 0 ? 12 : dialHour
        self.minute = wrappedMinutes % 60
        self.dayHour = normalizedDayHour
    }

    /// Shortest distance in minutes, around the twelve-hour dial or, for two
    /// 24-hour times, around the day.
    public func minutesApart(from other: ClockTime) -> Int {
        let period = dayHour != nil && other.dayHour != nil ? 24 * 60 : 12 * 60
        let first = (dayHour ?? hour % 12) * 60 + minute
        let second = (other.dayHour ?? other.hour % 12) * 60 + other.minute
        let difference = Self.positiveModulo(first - second, period)
        return min(difference, period - difference)
    }

    /// Whether both times put the hands in the same place, whatever the half of the day.
    public func showsSameDial(as other: ClockTime) -> Bool {
        hour == other.hour && minute == other.minute
    }

    public var nextHour: Int {
        hour == 12 ? 1 : hour + 1
    }

    public var hourHandDegrees: Double {
        Double(hour % 12) * 30 + Double(minute) * 0.5
    }

    public var minuteHandDegrees: Double {
        Double(minute) * 6
    }

    public func digitalText(language: LearningLanguage, includesSuffix: Bool = false) -> String {
        let time = String(format: "%d:%02d", dayHour ?? hour, minute)
        if language == .german, includesSuffix {
            return "\(time) Uhr"
        }
        return time
    }

    /// What the speaker button under an answer says. Twelve-hour answers use the
    /// everyday reading («halb fünf», «половина пятого»); 24-hour answers are read
    /// as written, which the voices pronounce as «sechzehn Uhr dreißig».
    public func readAloudText(language: LearningLanguage) -> String {
        guard dayHour != nil else { return spokenText(language: language) }
        return digitalText(language: language, includesSuffix: language == .german)
    }

    /// Child-friendly natural speech used by VoiceOver, hints and the speaker button.
    public func spokenText(language: LearningLanguage) -> String {
        switch language {
        case .german:
            germanSpokenText
        case .english:
            englishSpokenText
        case .russian:
            russianSpokenText
        }
    }

    private var germanSpokenText: String {
        switch minute {
        case 0:
            return "\(Self.germanHour(hour, afterPreposition: false)) Uhr"
        case 15:
            return "Viertel nach \(Self.germanHour(hour, afterPreposition: true))"
        case 30:
            return "Halb \(Self.germanHour(nextHour, afterPreposition: true))"
        case 45:
            return "Viertel vor \(Self.germanHour(nextHour, afterPreposition: true))"
        case 1...29:
            return "\(Self.germanNumber(minute)) nach \(Self.germanHour(hour, afterPreposition: true))"
        default:
            return "\(Self.germanNumber(60 - minute)) vor \(Self.germanHour(nextHour, afterPreposition: true))"
        }
    }

    private var englishSpokenText: String {
        switch minute {
        case 0:
            return "\(Self.englishHour(hour)) o'clock"
        case 15:
            return "quarter past \(Self.englishHour(hour))"
        case 30:
            return "half past \(Self.englishHour(hour))"
        case 45:
            return "quarter to \(Self.englishHour(nextHour))"
        case 1...29:
            return "\(Self.englishNumber(minute)) past \(Self.englishHour(hour))"
        default:
            return "\(Self.englishNumber(60 - minute)) to \(Self.englishHour(nextHour))"
        }
    }

    /// Everyday Russian clock reading: minutes before the half hour are counted
    /// into the NEXT hour (4:05 = «пять минут пятого»), after it they count down
    /// to the next hour (4:40 = «без двадцати пять»).
    private var russianSpokenText: String {
        switch minute {
        case 0:
            return Self.russianHourNominative(hour, withUnit: true)
        case 15:
            return "четверть \(Self.russianOrdinalGenitive(nextHour))"
        case 30:
            return "половина \(Self.russianOrdinalGenitive(nextHour))"
        case 45:
            return "без четверти \(Self.russianHourNominative(nextHour, withUnit: false))"
        case 1...29:
            let unit = RussianPlural.form(minute, one: "минута", few: "минуты", many: "минут")
            return "\(Self.russianFeminineNumber(minute)) \(unit) \(Self.russianOrdinalGenitive(nextHour))"
        default:
            let remaining = 60 - minute
            // «без пяти», «без двадцати» sound natural without the noun;
            // other counts keep it: «без трёх минут», «без одной минуты».
            let unit = remaining % 5 == 0 ? ""
                : " " + (remaining % 10 == 1 && remaining != 11 ? "минуты" : "минут")
            return "без \(Self.russianGenitiveNumber(remaining))\(unit) \(Self.russianHourNominative(nextHour, withUnit: false))"
        }
    }

    /// «час», «два часа», «пять часов»; without the unit 1 o'clock stays «час».
    static func russianHourNominative(_ hour: Int, withUnit: Bool) -> String {
        if hour == 1 { return "час" }
        let words = ["", "один", "два", "три", "четыре", "пять", "шесть", "семь",
                     "восемь", "девять", "десять", "одиннадцать", "двенадцать"]
        guard withUnit else { return words[hour] }
        return "\(words[hour]) \(RussianPlural.form(hour, one: "час", few: "часа", many: "часов"))"
    }

    static func russianOrdinalGenitive(_ hour: Int) -> String {
        ["", "первого", "второго", "третьего", "четвёртого", "пятого", "шестого",
         "седьмого", "восьмого", "девятого", "десятого", "одиннадцатого", "двенадцатого"][hour]
    }

    private static let russianUnitsFeminine = ["", "одна", "две", "три", "четыре", "пять", "шесть",
        "семь", "восемь", "девять", "десять", "одиннадцать", "двенадцать", "тринадцать",
        "четырнадцать", "пятнадцать", "шестнадцать", "семнадцать", "восемнадцать", "девятнадцать"]
    private static let russianUnitsGenitive = ["", "одной", "двух", "трёх", "четырёх", "пяти", "шести",
        "семи", "восьми", "девяти", "десяти", "одиннадцати", "двенадцати", "тринадцати",
        "четырнадцати", "пятнадцати", "шестнадцати", "семнадцати", "восемнадцати", "девятнадцати"]

    /// 1...29 in the feminine form used with «минута».
    static func russianFeminineNumber(_ number: Int) -> String {
        if number < 20 { return russianUnitsFeminine[number] }
        let rest = number - 20
        return rest == 0 ? "двадцать" : "двадцать \(russianUnitsFeminine[rest])"
    }

    /// 1...29 in the genitive used after «без».
    static func russianGenitiveNumber(_ number: Int) -> String {
        if number < 20 { return russianUnitsGenitive[number] }
        let rest = number - 20
        return rest == 0 ? "двадцати" : "двадцати \(russianUnitsGenitive[rest])"
    }

    private static func positiveModulo(_ value: Int, _ modulus: Int) -> Int {
        let remainder = value % modulus
        return remainder >= 0 ? remainder : remainder + modulus
    }

    private static func germanHour(_ hour: Int, afterPreposition: Bool) -> String {
        if hour == 1 {
            return afterPreposition ? "eins" : "ein"
        }
        return germanNumber(hour)
    }

    private static func englishHour(_ hour: Int) -> String {
        englishNumber(hour)
    }

    private static func germanNumber(_ number: Int) -> String {
        let words = [
            "null", "eins", "zwei", "drei", "vier", "fünf", "sechs", "sieben",
            "acht", "neun", "zehn", "elf", "zwölf", "dreizehn", "vierzehn",
            "fünfzehn", "sechzehn", "siebzehn", "achtzehn", "neunzehn", "zwanzig",
            "einundzwanzig", "zweiundzwanzig", "dreiundzwanzig", "vierundzwanzig",
            "fünfundzwanzig", "sechsundzwanzig", "siebenundzwanzig", "achtundzwanzig",
            "neunundzwanzig", "dreißig"
        ]
        return words[number]
    }

    private static func englishNumber(_ number: Int) -> String {
        let words = [
            "zero", "one", "two", "three", "four", "five", "six", "seven", "eight",
            "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen",
            "sixteen", "seventeen", "eighteen", "nineteen", "twenty", "twenty-one",
            "twenty-two", "twenty-three", "twenty-four", "twenty-five", "twenty-six",
            "twenty-seven", "twenty-eight", "twenty-nine", "thirty"
        ]
        return words[number]
    }
}
