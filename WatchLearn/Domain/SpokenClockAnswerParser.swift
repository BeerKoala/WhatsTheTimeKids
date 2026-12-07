import Foundation

/// Fast path for a complete, unambiguous time expression. This deliberately has
/// no access to the target clock: an incorrect answer must stay incorrect.
/// Questions, mixed alternatives and unfamiliar phrasing use the normal fallback.
enum SpokenClockAnswerParser {
    /// This only decides whether to request extraction, never whether an answer
    /// is correct. The extractor still rejects questions and unclear alternatives.
    static func mayContainTimeExpression(_ text: String) -> Bool {
        let text = text.lowercased()
        return text.contains("uhr") || text.contains("halb ") || text.contains("half past ")
            || text.contains("o'clock") || text.contains("o’clock")
            || text.contains("час") || text.contains("половин") || text.contains("четверт")
            || text.contains("без ") || text.contains("минут")
            || text.range(of: "[0-9]{1,2}:[0-9]{2}", options: .regularExpression) != nil
    }

    /// Automatic grading requires a time expression. A bare number may answer
    /// a teaching question about a clock numeral, so it still needs delegation.
    static func parseExplicitTime(_ text: String, language: RealtimeCoachLanguage) -> ClockAnswerReport? {
        guard let answer = parse(text, language: language) else { return nil }
        let words = text.lowercased()
        guard answer.minute != 0 || words.contains(":") || words.contains("uhr")
            || words.contains("o'clock") || words.contains("o’clock")
            || words.contains("час") || words.contains("ровно") else { return nil }
        return answer
    }

    static func parse(_ text: String, language: RealtimeCoachLanguage) -> ClockAnswerReport? {
        guard text.utf8.count <= 3000 else { return nil }
        if language == .russian { return RussianClockAnswerParser.parse(text) }
        let normalized = text.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "ß", with: "ss")
            .replacingOccurrences(of: "ü", with: "ue")
            .replacingOccurrences(of: "ö", with: "oe")
            .replacingOccurrences(of: "ä", with: "ae")
        // Only explicit self-corrections can replace an earlier complete answer.
        for separator in [", nein ", ". nein ", ", ich meine ", ", no ", ", i mean "] {
            let parts = normalized.components(separatedBy: separator)
            if parts.count == 2 {
                guard parse(parts[0], language: language) != nil else { return nil }
                return parse(parts[1], language: language)
            }
        }
        var phrase = normalized.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".!?")))
        let prefixes = ["ich glaube, es ist ", "ich glaube es ist ", "ich denke es ist ",
                        "meine antwort ist ", "es ist ", "ist es ", "ich sage ",
                        "i think it is ", "i think it's ", "my answer is ", "it is ", "it's ", "is it "]
        if let prefix = prefixes.first(where: { phrase.hasPrefix($0) }) { phrase.removeFirst(prefix.count) }
        phrase = phrase.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let german = language != .english
        let words = german
            ? ["null", "eins", "zwei", "drei", "vier", "fuenf", "sechs", "sieben", "acht", "neun", "zehn", "elf", "zwoelf", "dreizehn", "vierzehn", "fuenfzehn", "sechzehn", "siebzehn", "achtzehn", "neunzehn", "zwanzig", "einundzwanzig", "zweiundzwanzig", "dreiundzwanzig", "vierundzwanzig", "fuenfundzwanzig", "sechsundzwanzig", "siebenundzwanzig", "achtundzwanzig", "neunundzwanzig", "dreissig"]
            : ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty", "twenty-one", "twenty-two", "twenty-three", "twenty-four", "twenty-five", "twenty-six", "twenty-seven", "twenty-eight", "twenty-nine", "thirty"]
        func number(_ value: String) -> Int? {
            if german, ["ein", "eine"].contains(value) { return 1 }
            return words.firstIndex(of: value) ?? Int(value)
        }
        func answer(_ hour: Int?, _ minute: Int) -> ClockAnswerReport? {
            guard let hour, (0...23).contains(hour), (0...59).contains(minute) else { return nil }
            return .init(hour: hour, minute: minute, unknown: false)
        }
        // Digital text is commonly emitted by Live for spoken numeric times.
        let digital = phrase.hasSuffix(" uhr") ? String(phrase.dropLast(4)) : phrase
        let fields = digital.split(separator: ":", omittingEmptySubsequences: false)
        if fields.count == 2, let hour = Int(fields[0]), let minute = Int(fields[1]) {
            return answer(hour, minute)
        }
        if german, phrase.hasPrefix("halb "), let next = number(String(phrase.dropFirst(5))), (1...12).contains(next) {
            return answer(next == 1 ? 12 : next - 1, 30)
        }
        if !german, phrase.hasPrefix("half past ") { return answer(number(String(phrase.dropFirst(10))), 30) }
        let relations = german ? [(" nach ", false), (" vor ", true)] : [(" past ", false), (" to ", true)]
        for (separator, before) in relations {
            let parts = phrase.components(separatedBy: separator)
            guard parts.count == 2 else { continue }
            let amount = parts[0] == (german ? "viertel" : "quarter") ? 15 : number(parts[0])
            guard let amount, (1...30).contains(amount), let hour = number(parts[1]), (1...12).contains(hour) else { return nil }
            return answer(before ? (hour == 1 ? 12 : hour - 1) : hour, before ? 60 - amount : amount)
        }
        let hourSeparator = german ? " uhr" : " o'clock"
        let parts = phrase.components(separatedBy: hourSeparator)
        if parts.count == 2 {
            let remainder = parts[1].trimmingCharacters(in: .whitespaces)
            guard let minute = remainder.isEmpty ? 0 : number(remainder) else { return nil }
            return answer(number(parts[0]), minute)
        }
        let tokens = phrase.split(separator: " ").map(String.init)
        if tokens.count == 2, let minute = number(tokens[1]) { return answer(number(tokens[0]), minute) }
        // A lone hour is a valid clock attempt only in this delegation path.
        return answer(number(phrase), 0)
    }
}

/// Russian clock phrases: «половина пятого» = 4:30, «четверть пятого» = 4:15,
/// «без четверти пять» = 4:45, «пять минут пятого» = 4:05,
/// «без двадцати пять» = 4:40, «четыре часа», «четыре тридцать», «16:30».
enum RussianClockAnswerParser {
    private static let ordinalsGenitive = ["первого": 1, "второго": 2, "третьего": 3, "четвертого": 4,
        "пятого": 5, "шестого": 6, "седьмого": 7, "восьмого": 8, "девятого": 9, "десятого": 10,
        "одиннадцатого": 11, "двенадцатого": 12]
    private static let units = ["ноль": 0, "один": 1, "одна": 1, "одну": 1, "два": 2, "две": 2,
        "три": 3, "четыре": 4, "пять": 5, "шесть": 6, "семь": 7, "восемь": 8, "девять": 9,
        "десять": 10, "одиннадцать": 11, "двенадцать": 12, "тринадцать": 13, "четырнадцать": 14,
        "пятнадцать": 15, "шестнадцать": 16, "семнадцать": 17, "восемнадцать": 18,
        "девятнадцать": 19, "час": 1]
    private static let tens = ["двадцать": 20, "тридцать": 30, "сорок": 40, "пятьдесят": 50]
    private static let unitsGenitive = ["одной": 1, "одного": 1, "двух": 2, "трех": 3, "четырех": 4,
        "пяти": 5, "шести": 6, "семи": 7, "восьми": 8, "девяти": 9, "десяти": 10,
        "одиннадцати": 11, "двенадцати": 12, "тринадцати": 13, "четырнадцати": 14,
        "пятнадцати": 15, "шестнадцати": 16, "семнадцати": 17, "восемнадцати": 18,
        "девятнадцати": 19, "минуты": 1]
    private static let tensGenitive = ["двадцати": 20]
    private static let fillers: Set<String> = ["минута", "минуты", "минут", "часа", "часов", "ровно", "дня", "утра", "вечера", "ночи"]

    static func parse(_ text: String) -> ClockAnswerReport? {
        let normalized = text.lowercased().replacingOccurrences(of: "ё", with: "е")
        // Only explicit self-corrections can replace an earlier complete answer.
        for separator in [", нет, ", ", нет ", ". нет ", ", то есть ", ", я имею в виду "] {
            let parts = normalized.components(separatedBy: separator)
            if parts.count == 2 {
                guard parse(parts[0]) != nil else { return nil }
                return parse(parts[1])
            }
        }
        var phrase = normalized.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".!?")))
            .replacingOccurrences(of: ",", with: " ")
        for prefix in ["я думаю что ", "я думаю ", "мне кажется что ", "мне кажется ", "мой ответ ",
                       "сейчас ", "это ", "наверное "] where phrase.hasPrefix(prefix) {
            phrase.removeFirst(prefix.count)
            break
        }
        let tokens = phrase.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !tokens.isEmpty else { return nil }

        // Digital text such as «16:30» or «4:30 часа».
        if let first = tokens.first, first.contains(":") {
            let fields = first.split(separator: ":", omittingEmptySubsequences: false)
            guard fields.count == 2, let hour = Int(fields[0]), let minute = Int(fields[1]),
                  tokens.dropFirst().allSatisfy({ fillers.contains($0) }) else { return nil }
            return answer(hour, minute)
        }

        // «половина пятого», «пол пятого», «полпятого», «четверть пятого»
        if tokens.count == 2, ["половина", "пол"].contains(tokens[0]), let next = ordinalsGenitive[tokens[1]] {
            return answer(previous(next), 30)
        }
        if tokens.count == 1, tokens[0].hasPrefix("пол"), let next = ordinalsGenitive[String(tokens[0].dropFirst(3))] {
            return answer(previous(next), 30)
        }
        if tokens.count == 2, tokens[0] == "четверть", let next = ordinalsGenitive[tokens[1]] {
            return answer(previous(next), 15)
        }

        // «без четверти пять», «без пяти пять», «без двадцати пяти минут пять», «без минуты час»
        if tokens[0] == "без" {
            var rest = Array(tokens.dropFirst())
            let amount: Int?
            if rest.first == "четверти" { amount = 15; rest.removeFirst() } else { amount = number(&rest, genitive: true) }
            rest.removeAll { $0 == "минут" || $0 == "минуты" }
            guard let amount, (1...30).contains(amount), rest.count == 1,
                  let hour = number(rest[0]), (1...12).contains(hour) else { return nil }
            return answer(previous(hour), 60 - amount)
        }

        // «пять минут пятого», «двадцать одна минута пятого»
        if let last = tokens.last, let next = ordinalsGenitive[last] {
            var rest = Array(tokens.dropLast())
            rest.removeAll { $0 == "минут" || $0 == "минуты" || $0 == "минута" }
            guard let amount = number(&rest, genitive: false), rest.isEmpty, (1...29).contains(amount) else { return nil }
            return answer(previous(next), amount)
        }

        // «четыре часа», «час», «ровно четыре», «четыре тридцать», «шестнадцать часов тридцать минут»
        var rest = tokens.filter { $0 != "ровно" }
        guard let hour = number(&rest, genitive: false) else { return nil }
        // «двадцать минут» names minutes without an hour; it is not 20:00.
        let namesMinutes = rest.first.map { ["минута", "минуты", "минут"].contains($0) } ?? false
        rest.removeAll { fillers.contains($0) }
        if rest.isEmpty { return namesMinutes ? nil : answer(hour, 0) }
        guard let minute = number(&rest, genitive: false), rest.isEmpty else { return nil }
        return answer(hour, minute)
    }

    private static func previous(_ hour: Int) -> Int { hour == 1 ? 12 : hour - 1 }

    private static func answer(_ hour: Int, _ minute: Int) -> ClockAnswerReport? {
        guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        return .init(hour: hour, minute: minute, unknown: false)
    }

    private static func number(_ token: String) -> Int? {
        units[token] ?? Int(token)
    }

    /// Reads «двадцать пять», «сорок», «7» or the genitive «двадцати пяти» from the front.
    private static func number(_ tokens: inout [String], genitive: Bool) -> Int? {
        guard let first = tokens.first else { return nil }
        let tensTable = genitive ? tensGenitive : tens
        let unitsTable = genitive ? unitsGenitive : units
        if let value = Int(first) { tokens.removeFirst(); return value }
        if let ten = tensTable[first] {
            tokens.removeFirst()
            if let next = tokens.first, let unit = unitsTable[next], (1...9).contains(unit), next != "час", next != "минуты" {
                tokens.removeFirst()
                return ten + unit
            }
            return ten
        }
        if let unit = unitsTable[first] { tokens.removeFirst(); return unit }
        return nil
    }
}

/// Both automatic parsing and delegated work claim the same transient text.
/// Claiming consumes it before asynchronous work, preventing duplicate grading.
struct LiveClockTranscriptBuffer {
    private(set) var text = ""
    private(set) var changedAt: TimeInterval = -.infinity
    private var lastInputEndMS: Double?
    private var coachReply: (start: Double, end: Double)?

    mutating func observeCoachTranscript(startMS: Double?, endMS: Double?) {
        guard let startMS, let endMS, startMS.isFinite, endMS.isFinite, endMS >= startMS else { return }
        if endMS > (coachReply?.end ?? -.infinity) { coachReply = (startMS, endMS) }
    }

    mutating func append(_ fragment: String, at time: TimeInterval, startMS: Double? = nil, endMS: Double? = nil) {
        // A new reply after the coach's response is not a continuation of the
        // earlier request for help. Only discard recognizable help requests:
        // duplex coach speech may fall between fragments of the SAME time.
        let previous = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let helpRequest = ["kannst du", "hilf mir", "erklär", "erklaer", "ich verstehe", "was bedeutet", "wie lese",
                           "can you", "help me", "please explain", "i don't understand", "what does", "how do i read"]
            .contains { previous.hasPrefix($0) }
        if helpRequest, let startMS, let lastInputEndMS, let coachReply,
           startMS >= coachReply.end, lastInputEndMS <= coachReply.start {
            text = ""
        }
        if let endMS, endMS.isFinite { lastInputEndMS = max(lastInputEndMS ?? 0, endMS) }
        text = String((text + fragment).suffix(3000)); changedAt = time
    }
    var settlingSeconds: TimeInterval {
        // A punctuated complete time can be delivered promptly. Unfinished
        // fragments retain the longer window for minutes and self-corrections.
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.last.map { ".!?".contains($0) } == true && !trimmed.hasSuffix("...") ? 0.4 : 1
    }
    func isSettled(at time: TimeInterval) -> Bool { time - changedAt >= settlingSeconds }
    func localAnswer(language: RealtimeCoachLanguage, at time: TimeInterval) -> ClockAnswerReport? {
        guard isSettled(at: time) else { return nil }
        return SpokenClockAnswerParser.parseExplicitTime(text, language: language)
    }
    mutating func take() -> String { let value = text; text = ""; return value }
    mutating func reset() { text = ""; changedAt = -.infinity; lastInputEndMS = nil; coachReply = nil }
}
