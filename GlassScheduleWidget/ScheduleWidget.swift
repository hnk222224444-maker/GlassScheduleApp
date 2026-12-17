import AppIntents
import SwiftUI
import WidgetKit

struct ScheduleEntry: TimelineEntry {
    let date: Date
    let schedule: ScheduleData
    let config: AppConfig
    let bgImage: UIImage?
}

struct ScheduleProvider: TimelineProvider {
    func placeholder(in context: Context) -> ScheduleEntry {
        ScheduleEntry(date: Date(), schedule: .sample, config: AppConfig(), bgImage: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (ScheduleEntry) -> Void) {
        let entry = ScheduleEntry(
            date: Date(),
            schedule: SharedStore.shared.loadSchedule(),
            config: SharedStore.shared.loadConfig(),
            bgImage: SharedStore.shared.loadBackgroundImage()
        )
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ScheduleEntry>) -> Void) {
        let now = Date()
        let schedule = SharedStore.shared.loadSchedule()
        let config = SharedStore.shared.loadConfig()
        let bg = SharedStore.shared.loadBackgroundImage()

        var dates: [Date] = [now]

        // Добавляем точные точки обновления на сегодня:
        // за 3 мин до каждого урока ("СКОРО УРОК"), начало урока, конец урока (начало перемены)
        let todayNum = ScheduleEngine.weekdayNumber(for: now)
        let todayLessons = ScheduleEngine.sortedLessons(in: schedule, day: todayNum, onlyBefore15: config.onlyBefore15)

        for lesson in todayLessons {
            if let start = ScheduleEngine.dateForToday(lesson.start, relativeTo: now) {
                let soon = start.addingTimeInterval(-3 * 60)
                if soon > now { dates.append(soon) }
                if start > now { dates.append(start) }
            }
            if let end = ScheduleEngine.dateForToday(lesson.end, relativeTo: now), end > now {
                dates.append(end)
            }
        }

        // Обновление в начале следующего дня (00:01)
        if let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now)) {
            dates.append(tomorrow.addingTimeInterval(60))
        }

        let uniqueSorted = Array(Set(dates)).sorted()
        let entries = uniqueSorted.map {
            ScheduleEntry(date: $0, schedule: schedule, config: config, bgImage: bg)
        }

        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct ScheduleWidget: Widget {
    let kind: String = "GlassScheduleWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ScheduleProvider()) { entry in
            ScheduleWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("GlassSchedule")
        .description("Школьное расписание с переменами, Glow и размытым фоном.")
        .supportedFamilies([
            .systemMedium,
            .systemSmall,
            .accessoryRectangular,
            .accessoryInline
        ])
        .contentMarginsDisabled()
    }
}

struct ScheduleWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    let entry: ScheduleEntry

    var body: some View {
        switch family {
        case .accessoryRectangular:
            LockScreenRectangularView(entry: entry)
        case .accessoryInline:
            LockScreenInlineView(entry: entry)
        case .systemSmall:
            HomeWidgetView(entry: entry, isSmall: true)
        default:
            HomeWidgetView(entry: entry, isSmall: false)
        }
    }
}

// MARK: - Home Screen Widget (4x2 & 2x2) with Full-Color Photo in Clear Mode

struct HomeWidgetView: View {
    let entry: ScheduleEntry
    let isSmall: Bool

    var body: some View {
        let state = ScheduleEngine.computeState(schedule: entry.schedule, config: entry.config, now: entry.date)
        let accent = entry.config.accent.color
        let isWhite = entry.config.accent == .white
        let glowR = entry.config.glowLevel.radius
        let glowO = entry.config.glowLevel.opacity

        ZStack {
            if !isSmall && entry.config.widgetShowFullSchedule {
                FullDayWidgetView(entry: entry, state: state, accent: accent, isWhite: isWhite, glowR: glowR, glowO: glowO)
            } else if let s = state {
                VStack(alignment: .leading, spacing: 6) {
                    // Верхняя строка + интерактивные кнопки (<, >, сброс на Сегодня, смена цвета Glow)
                    HStack(spacing: 4) {
                        Text(isSmall ? s.dateLabel : s.header)
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(isSmall ? .white.opacity(0.9) : (isWhite ? .white.opacity(0.85) : accent))
                            .shadow(color: accent.opacity(glowO * 0.65), radius: glowR * 0.5)
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        if !isSmall {
                            Button(intent: ChangeDayOffsetIntent(delta: 0)) {
                                Text(entry.config.widgetDayOffset == 0 ? s.dateLabel : "↩ \(s.dateLabel)")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.92))
                                    .lineLimit(1)
                            }
                            .buttonStyle(.plain)

                            Button(intent: CycleAccentIntent()) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(isWhite ? .white : accent)
                                    .frame(width: 18, height: 18)
                                    .background(accent.opacity(0.2))
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)

                            Button(intent: ChangeDayOffsetIntent(delta: -1)) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.88))
                                    .frame(width: 18, height: 18)
                                    .background(Color.white.opacity(0.15))
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)

                            Button(intent: ChangeDayOffsetIntent(delta: 1)) {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.88))
                                    .frame(width: 18, height: 18)
                                    .background(Color.white.opacity(0.15))
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(alignment: .top, spacing: 10) {
                        // Левая колонка
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: isSmall ? 9 : 10)
                                        .fill(accent.opacity(isWhite ? 0.16 : 0.22))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: isSmall ? 9 : 10)
                                                .stroke(accent.opacity(0.75), lineWidth: 1)
                                        )
                                    Image(systemName: ScheduleEngine.sfSymbol(for: s.lesson.subject))
                                        .font(.system(size: isSmall ? 15 : 18, weight: .semibold))
                                        .foregroundStyle(isWhite ? .white : accent)
                                }
                                .frame(width: isSmall ? 32 : 36, height: isSmall ? 32 : 36)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.lesson.subject.uppercased())
                                        .font(.system(size: isSmall ? 11.5 : 13, weight: .heavy))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.65)
                                        .shadow(color: accent.opacity(glowO * 0.65), radius: glowR)

                                    if !s.lesson.room.isEmpty {
                                        Text("каб. \(s.lesson.room)")
                                            .font(.system(size: 9.5, weight: .semibold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 1.5)
                                            .background(accent.opacity(0.24))
                                            .overlay(Capsule().stroke(accent.opacity(0.68), lineWidth: 0.8))
                                            .clipShape(Capsule())
                                    }
                                }
                            }

                            Text(s.timeDisplay)
                                .font(.system(size: isSmall ? 19 : 25, weight: .heavy))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                                .shadow(color: accent.opacity(glowO * 0.6), radius: glowR)

                            // Живой системный обратный отсчёт iOS
                            if let target = s.targetDate {
                                HStack(spacing: 3) {
                                    Text(s.countdownPrefix)
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.9))
                                    Text(target, style: .relative)
                                        .font(.system(size: 11.5, weight: .bold))
                                        .foregroundStyle(isWhite ? .white : accent)
                                        .shadow(color: accent.opacity(glowO * 0.6), radius: glowR * 0.5)
                                }
                                .lineLimit(1)
                            } else {
                                Text(s.fallbackSubtitle)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.88))
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 0)

                            // Точки прогресса дня
                            if s.totalCount > 0 {
                                HStack(spacing: 5) {
                                    ForEach(0..<min(s.totalCount, 10), id: \.self) { idx in
                                        Circle()
                                            .fill(idx == s.activeIndex ? accent : Color.white.opacity(idx < s.activeIndex ? 0.72 : 0.28))
                                            .frame(width: idx == s.activeIndex ? 8 : 6.5, height: idx == s.activeIndex ? 8 : 6.5)
                                    }
                                }
                            }
                        }

                        // Правая интерактивная карточка «ПОТОМ» — тап разворачивает всё расписание дня!
                        if !isSmall {
                            Spacer(minLength: 0)

                            Button(intent: ToggleFullScheduleIntent()) {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text("ПОТОМ")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(.white.opacity(0.88))
                                        Spacer()
                                        Image(systemName: "list.bullet")
                                            .font(.system(size: 9, weight: .bold))
                                            .foregroundStyle(isWhite ? .white.opacity(0.75) : accent)
                                    }

                                    if s.upcoming.isEmpty {
                                        Text("Это последний урок на сегодня")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(.white.opacity(0.88))
                                            .multilineTextAlignment(.leading)
                                    } else {
                                        ForEach(Array(s.upcoming.prefix(3).enumerated()), id: \.offset) { idx, item in
                                            HStack(spacing: 5) {
                                                if idx == 0 {
                                                    RoundedRectangle(cornerRadius: 1.5)
                                                        .fill(accent)
                                                        .frame(width: 3, height: 22)
                                                }
                                                VStack(alignment: .leading, spacing: 1) {
                                                    Text(item.subject)
                                                        .font(.system(size: idx == 0 ? 11.5 : 10.5, weight: idx == 0 ? .bold : .semibold))
                                                        .foregroundStyle(.white)
                                                        .lineLimit(1)
                                                    Text(item.room.isEmpty ? item.start : "\(item.start) · каб. \(item.room)")
                                                        .font(.system(size: idx == 0 ? 10.5 : 10, weight: .semibold))
                                                        .foregroundStyle(idx == 0 ? (isWhite ? .white : accent) : .white.opacity(0.88))
                                                        .lineLimit(1)
                                                }
                                            }
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .frame(width: 120, alignment: .leading)
                                .padding(9)
                                .background(Color.black.opacity(0.32))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(accent.opacity(0.45), lineWidth: 1))
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(14)
            } else {
                Text("Открой GlassSchedule,\nчтобы добавить уроки")
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding()
            }
        }
        .containerBackground(for: .widget) {
            WidgetBackgroundLayer(config: entry.config, bgImage: entry.bgImage)
        }
    }
}

// MARK: - Interactive Full Day Schedule View (opens when tapping "ПОТОМ" on widget)

struct FullDayWidgetView: View {
    let entry: ScheduleEntry
    let state: WidgetDisplayState?
    let accent: Color
    let isWhite: Bool
    let glowR: CGFloat
    let glowO: Double

    var body: some View {
        let targetDate = Calendar.current.date(byAdding: .day, value: entry.config.widgetDayOffset, to: entry.date) ?? entry.date
        let dayNum = ScheduleEngine.weekdayNumber(for: targetDate)
        let lessons = ScheduleEngine.sortedLessons(in: entry.schedule, day: dayNum, onlyBefore15: entry.config.onlyBefore15)
        let dateLabel = ScheduleEngine.formattedDate(for: targetDate)
        let activeID = entry.config.widgetDayOffset == 0 ? state?.lesson.id : nil

        VStack(alignment: .leading, spacing: 6) {
            // Шапка с интерактивными кнопками: Назад, День, Фильтр до 15:00, < >
            HStack(spacing: 5) {
                Button(intent: ToggleFullScheduleIntent()) {
                    HStack(spacing: 3) {
                        Image(systemName: "chevron.backward")
                            .font(.system(size: 9, weight: .bold))
                        Text("Назад")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(accent.opacity(0.28))
                    .overlay(Capsule().stroke(accent.opacity(0.75), lineWidth: 0.8))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Text(dateLabel)
                    .font(.system(size: 10.5, weight: .heavy))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Spacer(minLength: 2)

                Button(intent: ToggleBefore15Intent()) {
                    Text(entry.config.onlyBefore15 ? "до 15:00" : "все")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(entry.config.onlyBefore15 ? (isWhite ? .white : accent) : .white.opacity(0.8))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.14))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button(intent: ChangeDayOffsetIntent(delta: -1)) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 18, height: 18)
                        .background(Color.white.opacity(0.15))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)

                Button(intent: ChangeDayOffsetIntent(delta: 1)) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 18, height: 18)
                        .background(Color.white.opacity(0.15))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            if lessons.isEmpty {
                Spacer()
                HStack {
                    Spacer()
                    Text("На этот день уроков нет")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white.opacity(0.8))
                    Spacer()
                }
                Spacer()
            } else {
                // 2 аккуратные колонки до 8 уроков
                let leftCol = Array(lessons.prefix(4))
                let rightCol = Array(lessons.dropFirst(4).prefix(4))

                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(Array(leftCol.enumerated()), id: \.element.id) { idx, l in
                            FullDayLessonRow(index: idx + 1, lesson: l, isActive: l.id == activeID, accent: accent, isWhite: isWhite, glowR: glowR, glowO: glowO)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if !rightCol.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(Array(rightCol.enumerated()), id: \.element.id) { idx, l in
                                FullDayLessonRow(index: idx + 5, lesson: l, isActive: l.id == activeID, accent: accent, isWhite: isWhite, glowR: glowR, glowO: glowO)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(8)
                .background(Color.black.opacity(0.28))
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(accent.opacity(0.35), lineWidth: 0.8))
                .clipShape(RoundedRectangle(cornerRadius: 13))
            }
        }
        .padding(12)
    }
}

struct FullDayLessonRow: View {
    let index: Int
    let lesson: Lesson
    let isActive: Bool
    let accent: Color
    let isWhite: Bool
    let glowR: CGFloat
    let glowO: Double

    var body: some View {
        HStack(spacing: 5) {
            if isActive {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(accent)
                    .frame(width: 2.5, height: 18)
            }
            Text("\(index).")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(isActive ? (isWhite ? .white : accent) : .white.opacity(0.65))
            Text(lesson.subject)
                .font(.system(size: 10.5, weight: isActive ? .heavy : .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .shadow(color: isActive ? accent.opacity(glowO * 0.6) : .clear, radius: glowR * 0.5)
            Spacer(minLength: 2)
            Text(lesson.room.isEmpty ? lesson.start : lesson.room)
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(isActive ? (isWhite ? .white : accent) : .white.opacity(0.75))
                .lineLimit(1)
        }
    }
}

struct WidgetBackgroundLayer: View {
    let config: AppConfig
    let bgImage: UIImage?

    var body: some View {
        if config.style == .photo, let img = bgImage {
            if #available(iOS 18.0, *) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .widgetAccentedRenderingMode(.fullColor)
            } else {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            }
        } else if config.style == .clear {
            Color.clear
        } else {
            LinearGradient(
                colors: [Color(hex: 0x24222E), Color(hex: 0x131219)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

// MARK: - Lock Screen / Always-On Display (AOD) Widgets

struct LockScreenRectangularView: View {
    let entry: ScheduleEntry

    var body: some View {
        let state = ScheduleEngine.computeState(schedule: entry.schedule, config: entry.config, now: entry.date)
        VStack(alignment: .leading, spacing: 2) {
            if let s = state {
                Text(s.header)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Text(s.lesson.subject)
                        .font(.system(size: 14, weight: .heavy))
                        .lineLimit(1)
                    if !s.lesson.room.isEmpty {
                        Text("(\(s.lesson.room))")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }

                if let target = s.targetDate {
                    HStack(spacing: 3) {
                        Text(s.timeDisplay)
                        Text("·")
                        Text(target, style: .relative)
                    }
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                } else {
                    Text("\(s.timeDisplay) · \(s.fallbackSubtitle)")
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                }
            } else {
                Text("GlassSchedule")
                    .font(.headline)
                Text("Нет уроков")
                    .font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(for: .widget) { Color.clear }
    }
}

struct LockScreenInlineView: View {
    let entry: ScheduleEntry

    var body: some View {
        let state = ScheduleEngine.computeState(schedule: entry.schedule, config: entry.config, now: entry.date)
        if let s = state {
            let room = s.lesson.room.isEmpty ? "" : " (\(s.lesson.room))"
            Text("\(s.lesson.subject)\(room) · \(s.lesson.start)")
        } else {
            Text("Нет уроков")
        }
    }
}
