import Foundation
import SwiftUI

// MARK: - Data Models

struct Lesson: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var subject: String
    var room: String
    var start: String // "HH:MM"
    var end: String   // "HH:MM"

    enum CodingKeys: String, CodingKey {
        case id, subject, room, start, end
    }

    init(id: UUID = UUID(), subject: String, room: String, start: String, end: String) {
        self.id = id
        self.subject = subject
        self.room = room
        self.start = start
        self.end = end
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        self.subject = try c.decode(String.self, forKey: .subject)
        self.room = (try? c.decode(String.self, forKey: .room)) ?? ""
        self.start = try c.decode(String.self, forKey: .start)
        self.end = try c.decode(String.self, forKey: .end)
    }
}

struct BellSlot: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var start: String
    var end: String

    enum CodingKeys: String, CodingKey {
        case id, start, end
    }

    init(id: UUID = UUID(), start: String, end: String) {
        self.id = id
        self.start = start
        self.end = end
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        self.start = try c.decode(String.self, forKey: .start)
        self.end = try c.decode(String.self, forKey: .end)
    }
}

struct ScheduleData: Codable, Equatable {
    var bells: [BellSlot]
    var days: [String: [Lesson]] // "1" = Пн ... "6" = Сб

    static let defaultBells: [BellSlot] = [
        BellSlot(start: "08:30", end: "09:15"),
        BellSlot(start: "09:25", end: "10:10"),
        BellSlot(start: "10:25", end: "11:10"),
        BellSlot(start: "11:25", end: "12:10"),
        BellSlot(start: "12:20", end: "13:05"),
        BellSlot(start: "13:15", end: "14:00"),
        BellSlot(start: "14:10", end: "14:55"),
        BellSlot(start: "15:05", end: "15:50"),
    ]

    static let sample = ScheduleData(
        bells: defaultBells,
        days: [
            "1": [
                Lesson(subject: "Разговоры о важном", room: "12", start: "08:30", end: "09:15"),
                Lesson(subject: "Алгебра", room: "24", start: "09:25", end: "10:10"),
                Lesson(subject: "Русский язык", room: "15", start: "10:25", end: "11:10"),
                Lesson(subject: "Физика", room: "31", start: "11:25", end: "12:10"),
                Lesson(subject: "Английский язык", room: "18", start: "12:20", end: "13:05"),
                Lesson(subject: "Обществознание", room: "29", start: "13:15", end: "14:00"),
            ],
            "2": [
                Lesson(subject: "Геометрия", room: "24", start: "08:30", end: "09:15"),
                Lesson(subject: "Литература", room: "4", start: "09:25", end: "10:10"),
                Lesson(subject: "Информатика", room: "30", start: "10:25", end: "11:10"),
                Lesson(subject: "Химия", room: "33", start: "11:25", end: "12:10"),
                Lesson(subject: "Физкультура", room: "зал", start: "12:20", end: "13:05"),
            ],
            "3": [
                Lesson(subject: "Русский язык", room: "15", start: "08:30", end: "09:15"),
                Lesson(subject: "Алгебра", room: "24", start: "09:25", end: "10:10"),
                Lesson(subject: "Биология", room: "21", start: "10:25", end: "11:10"),
                Lesson(subject: "География", room: "19", start: "11:25", end: "12:10"),
            ],
            "4": [
                Lesson(subject: "Физика", room: "31", start: "08:30", end: "09:15"),
                Lesson(subject: "История", room: "8", start: "09:25", end: "10:10"),
                Lesson(subject: "Геометрия", room: "24", start: "10:25", end: "11:10"),
                Lesson(subject: "Обществознание", room: "29", start: "11:25", end: "12:10"),
            ],
            "5": [
                Lesson(subject: "География", room: "", start: "08:30", end: "09:10"),
                Lesson(subject: "Алгебра", room: "401", start: "09:30", end: "10:10"),
                Lesson(subject: "Биология", room: "", start: "10:30", end: "11:10"),
                Lesson(subject: "Физика", room: "", start: "11:30", end: "12:10"),
            ],
        ]
    )
}

enum WidgetStyleMode: String, Codable, CaseIterable, Identifiable {
    case photo = "photo"
    case dark = "dark"
    case clear = "clear"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .photo: return "Своё размытое фото"
        case .dark: return "Тёмное стекло"
        case .clear: return "Liquid Glass"
        }
    }
}

enum AccentPreset: String, Codable, CaseIterable, Identifiable {
    case red, cyan, blue, pink, purple, green, orange, yellow, white

    var id: String { rawValue }

    var title: String {
        switch self {
        case .red: return "Красный"
        case .cyan: return "Бирюзовый"
        case .blue: return "Синий"
        case .pink: return "Розовый"
        case .purple: return "Фиолетовый"
        case .green: return "Изумрудный"
        case .orange: return "Оранжевый"
        case .yellow: return "Жёлтый"
        case .white: return "Белый"
        }
    }

    var color: Color {
        switch self {
        case .red: return Color(hex: 0xFF4B4B)
        case .cyan: return Color(hex: 0x38E8FF)
        case .blue: return Color(hex: 0x4DA3FF)
        case .pink: return Color(hex: 0xFF4D8D)
        case .purple: return Color(hex: 0xB36BFF)
        case .green: return Color(hex: 0x34E89E)
        case .orange: return Color(hex: 0xFF9F43)
        case .yellow: return Color(hex: 0xFFD84D)
        case .white: return .white
        }
    }
}

enum GlowLevel: String, Codable, CaseIterable, Identifiable {
    case off, soft, medium, strong

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: return "Выкл"
        case .soft: return "Слабый"
        case .medium: return "Средний"
        case .strong: return "Сильный"
        }
    }

    var radius: CGFloat {
        switch self {
        case .off: return 0
        case .soft: return 3
        case .medium: return 5
        case .strong: return 8
        }
    }

    var opacity: Double {
        switch self {
        case .off: return 0
        case .soft: return 0.5
        case .medium: return 0.78
        case .strong: return 0.95
        }
    }
}

struct AppConfig: Codable, Equatable {
    var apiKey: String = ""
    var userName: String = ""
    var userClass: String = ""
    var cloudEmail: String = ""
    var cloudAccessToken: String = ""
    var style: WidgetStyleMode = .dark
    var accent: AccentPreset = .red
    var glowLevel: GlowLevel = .medium
    var onlyBefore15: Bool = false
    var widgetDayOffset: Int = 0 // 0 = сегодня/авто, +1..+5 = просмотр других дней кнопками < >
    var widgetShowFullSchedule: Bool = false // true = раскрыто всё расписание дня прямо на виджете
}

// MARK: - Share Preset Bundle (Дизайн + Расписание без личного API-ключа)

struct SharePresetBundle: Codable {
    var author: String
    var schedule: ScheduleData?
    var style: WidgetStyleMode?
    var accent: AccentPreset?
    var glowLevel: GlowLevel?
    var onlyBefore15: Bool?

    static let prefix = "GLASS1:"

    func encodeToShareCode() -> String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return Self.prefix + data.base64EncodedString()
    }

    static func decode(from raw: String) -> SharePresetBundle? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let payload = trimmed.hasPrefix(Self.prefix) ? String(trimmed.dropFirst(Self.prefix.count)) : trimmed
        guard let data = Data(base64Encoded: payload) else { return nil }
        return try? JSONDecoder().decode(SharePresetBundle.self, from: data)
    }
}

// MARK: - Schedule Engine (Уроки, Перемены, "Скоро урок" за 3 мин)

struct WidgetDisplayState {
    let header: String
    let dateLabel: String
    let lesson: Lesson
    let timeDisplay: String
    let countdownPrefix: String
    let targetDate: Date?
    let fallbackSubtitle: String
    let totalCount: Int
    let activeIndex: Int
    let upcoming: [Lesson]
    let isBreak: Bool
    let isSoon: Bool
    let isManualDayPreview: Bool
}

enum ScheduleEngine {
    static let dayNames: [Int: String] = [
        1: "ПОНЕДЕЛЬНИК",
        2: "ВТОРНИК",
        3: "СРЕДА",
        4: "ЧЕТВЕРГ",
        5: "ПЯТНИЦА",
        6: "СУББОТА",
        7: "ВОСКРЕСЕНЬЕ",
    ]

    static let shortDays: [Int: String] = [
        1: "ПН", 2: "ВТ", 3: "СР", 4: "ЧТ", 5: "ПТ", 6: "СБ", 7: "ВС"
    ]

    static let monthsGen = [
        "янв", "фев", "мар", "апр", "мая", "июн",
        "июл", "авг", "сен", "окт", "ноя", "дек"
    ]

    static func toMinutes(_ hhmm: String) -> Int? {
        let parts = hhmm.trimmingCharacters(in: .whitespaces).split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]),
              (0...23).contains(h), (0...59).contains(m) else { return nil }
        return h * 60 + m
    }

    static func normalizeTime(_ raw: String) -> String? {
        let cleaned = raw.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: ".", with: ":")
            .replacingOccurrences(of: "-", with: ":")
            .replacingOccurrences(of: " ", with: ":")
        guard let mins = toMinutes(cleaned) else { return nil }
        return String(format: "%02d:%02d", mins / 60, mins % 60)
    }

    static func dateForToday(_ hhmm: String, relativeTo now: Date = Date()) -> Date? {
        guard let mins = toMinutes(hhmm) else { return nil }
        let cal = Calendar.current
        return cal.date(bySettingHour: mins / 60, minute: mins % 60, second: 0, of: now)
    }

    static func weekdayNumber(for date: Date) -> Int {
        let wd = Calendar.current.component(.weekday, from: date) // 1 = Sun, 2 = Mon...
        return wd == 1 ? 7 : wd - 1
    }

    static func formattedDate(for date: Date, short: Bool = false) -> String {
        let cal = Calendar.current
        let wd = weekdayNumber(for: date)
        let day = cal.component(.day, from: date)
        let monthIdx = max(0, min(11, cal.component(.month, from: date) - 1))
        let name = short ? (shortDays[wd] ?? "") : (dayNames[wd] ?? "")
        return "\(name), \(day) \(monthsGen[monthIdx])"
    }

    static func sortedLessons(in schedule: ScheduleData, day: Int, onlyBefore15: Bool) -> [Lesson] {
        let list = schedule.days[String(day)] ?? []
        return list.filter { lesson in
            guard !lesson.subject.isEmpty, let s = toMinutes(lesson.start), toMinutes(lesson.end) != nil else {
                return false
            }
            if onlyBefore15 && s >= 15 * 60 { return false }
            return true
        }.sorted { (toMinutes($0.start) ?? 0) < (toMinutes($1.start) ?? 0) }
    }

    static func sfSymbol(for subject: String) -> String {
        let s = subject.lowercased()
        let map: [([String], String)] = [
            (["обществ", "соц"], "person.3.fill"),
            (["истор", "право"], "building.columns.fill"),
            (["алгебр", "геометр", "матем", "вероятн"], "function"),
            (["русск", "родн"], "text.book.closed.fill"),
            (["литер", "чтен"], "book.fill"),
            (["англ", "немец", "франц", "иностр", "ин.яз"], "globe"),
            (["физик", "астрон"], "atom"),
            (["хим"], "flame.fill"),
            (["биолог", "эколог"], "leaf.fill"),
            (["географ"], "map.fill"),
            (["информ", "програм", "робот", "икт"], "desktopcomputer"),
            (["физк", "физ-р", "спорт"], "figure.run"),
            (["музык"], "music.note"),
            (["изо", "рисов", "искус", "мхк"], "paintbrush.fill"),
            (["технол", "труд"], "wrench.and.screwdriver.fill"),
            (["обж", "обзр"], "shield.fill"),
            (["разговор", "класс"], "bubble.left.and.bubble.right.fill"),
        ]
        for (keys, symbol) in map {
            if keys.contains(where: { s.contains($0) }) { return symbol }
        }
        return "book.closed.fill"
    }

    static func computeState(schedule: ScheduleData, config: AppConfig, now: Date = Date()) -> WidgetDisplayState? {
        let cal = Calendar.current
        let todayNum = weekdayNumber(for: now)

        // Если пользователь перелистнул день кнопками < > на виджете
        if config.widgetDayOffset != 0 {
            let targetDate = cal.date(byAdding: .day, value: config.widgetDayOffset, to: now) ?? now
            let targetDay = weekdayNumber(for: targetDate)
            let lessons = sortedLessons(in: schedule, day: targetDay, onlyBefore15: config.onlyBefore15)
            let label = formattedDate(for: targetDate)
            if let first = lessons.first {
                return WidgetDisplayState(
                    header: dayNames[targetDay] ?? "ДЕНЬ",
                    dateLabel: label,
                    lesson: first,
                    timeDisplay: "\(first.start) – \(first.end)",
                    countdownPrefix: "",
                    targetDate: nil,
                    fallbackSubtitle: "Всего уроков: \(lessons.count)",
                    totalCount: lessons.count,
                    activeIndex: 0,
                    upcoming: Array(lessons.dropFirst()),
                    isBreak: false,
                    isSoon: false,
                    isManualDayPreview: true
                )
            } else {
                let emptyLesson = Lesson(subject: "Выходной", room: "", start: "--:--", end: "--:--")
                return WidgetDisplayState(
                    header: dayNames[targetDay] ?? "ВЫХОДНОЙ",
                    dateLabel: label,
                    lesson: emptyLesson,
                    timeDisplay: "Нет уроков",
                    countdownPrefix: "",
                    targetDate: nil,
                    fallbackSubtitle: "Можно отдыхать",
                    totalCount: 0,
                    activeIndex: 0,
                    upcoming: [],
                    isBreak: false,
                    isSoon: false,
                    isManualDayPreview: true
                )
            }
        }

        let nowMin = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        let todayLessons = sortedLessons(in: schedule, day: todayNum, onlyBefore15: config.onlyBefore15)
        let todayLabel = formattedDate(for: now)

        for i in 0..<todayLessons.count {
            let l = todayLessons[i]
            guard let start = toMinutes(l.start), let end = toMinutes(l.end) else { continue }

            // 1) Идёт урок
            if nowMin >= start && nowMin < end {
                return WidgetDisplayState(
                    header: "СЕЙЧАС ИДЁТ",
                    dateLabel: todayLabel,
                    lesson: l,
                    timeDisplay: "\(l.start) – \(l.end)",
                    countdownPrefix: "осталось ",
                    targetDate: dateForToday(l.end, relativeTo: now),
                    fallbackSubtitle: "осталось \(end - nowMin) мин",
                    totalCount: todayLessons.count,
                    activeIndex: i,
                    upcoming: Array(todayLessons.dropFirst(i + 1)),
                    isBreak: false,
                    isSoon: false,
                    isManualDayPreview: false
                )
            }

            // 2) Перемена или ожидание до 1-го урока
            if nowMin < start {
                let minsLeft = start - nowMin
                let isSoon = minsLeft <= 3

                if i > 0 {
                    let prev = todayLessons[i - 1]
                    let prevEnd = toMinutes(prev.end) ?? start
                    let breakLen = max(1, start - prevEnd)
                    return WidgetDisplayState(
                        header: isSoon ? "🔔 СКОРО УРОК" : "ПЕРЕМЕНА · \(breakLen) МИН",
                        dateLabel: todayLabel,
                        lesson: l,
                        timeDisplay: "\(prev.end) – \(l.start)",
                        countdownPrefix: isSoon ? "скоро урок · " : "конец через ",
                        targetDate: dateForToday(l.start, relativeTo: now),
                        fallbackSubtitle: isSoon ? "скоро урок (\(minsLeft) мин)" : "конец через \(minsLeft) мин",
                        totalCount: todayLessons.count,
                        activeIndex: i,
                        upcoming: Array(todayLessons.dropFirst(i + 1)),
                        isBreak: true,
                        isSoon: isSoon,
                        isManualDayPreview: false
                    )
                }

                return WidgetDisplayState(
                    header: isSoon ? "🔔 СКОРО УРОК" : "СЛЕДУЮЩИЙ УРОК",
                    dateLabel: todayLabel,
                    lesson: l,
                    timeDisplay: "\(l.start) – \(l.end)",
                    countdownPrefix: isSoon ? "скоро урок · " : "через ",
                    targetDate: dateForToday(l.start, relativeTo: now),
                    fallbackSubtitle: isSoon ? "скоро урок (\(minsLeft) мин)" : "через \(minsLeft) мин",
                    totalCount: todayLessons.count,
                    activeIndex: i,
                    upcoming: Array(todayLessons.dropFirst(i + 1)),
                    isBreak: false,
                    isSoon: isSoon,
                    isManualDayPreview: false
                )
            }
        }

        // 3) Уроки закончились -> ближайший учебный день
        for offset in 1...7 {
            let nextDate = cal.date(byAdding: .day, value: offset, to: now) ?? now
            let nextDay = weekdayNumber(for: nextDate)
            let lessons = sortedLessons(in: schedule, day: nextDay, onlyBefore15: config.onlyBefore15)
            if let first = lessons.first {
                return WidgetDisplayState(
                    header: offset == 1 ? "ЗАВТРА" : (dayNames[nextDay] ?? "ДАЛЕЕ"),
                    dateLabel: formattedDate(for: nextDate),
                    lesson: first,
                    timeDisplay: "\(first.start) – \(first.end)",
                    countdownPrefix: "",
                    targetDate: nil,
                    fallbackSubtitle: "1-й урок",
                    totalCount: lessons.count,
                    activeIndex: 0,
                    upcoming: Array(lessons.dropFirst()),
                    isBreak: false,
                    isSoon: false,
                    isManualDayPreview: false
                )
            }
        }

        return nil
    }
}

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
