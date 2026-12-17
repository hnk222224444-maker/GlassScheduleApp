import AppIntents
import WidgetKit

struct ChangeDayOffsetIntent: AppIntent {
    static var title: LocalizedStringResource = "Переключить день"
    static var description = IntentDescription("Перелистывает день расписания на виджете")

    @Parameter(title: "Сдвиг")
    var delta: Int

    init() {
        self.delta = 0
    }

    init(delta: Int) {
        self.delta = delta
    }

    func perform() async throws -> some IntentResult {
        var cfg = SharedStore.shared.loadConfig()
        if delta == 0 {
            cfg.widgetDayOffset = 0
        } else {
            let next = cfg.widgetDayOffset + delta
            cfg.widgetDayOffset = max(-2, min(6, next))
        }
        SharedStore.shared.saveConfig(cfg)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct ToggleFullScheduleIntent: AppIntent {
    static var title: LocalizedStringResource = "Показать всё расписание"
    static var description = IntentDescription("Разворачивает или сворачивает полный список уроков на виджете")

    func perform() async throws -> some IntentResult {
        var cfg = SharedStore.shared.loadConfig()
        cfg.widgetShowFullSchedule.toggle()
        SharedStore.shared.saveConfig(cfg)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct CycleAccentIntent: AppIntent {
    static var title: LocalizedStringResource = "Сменить цвет подсветки"
    static var description = IntentDescription("Переключает цвет Glow прямо на виджете")

    func perform() async throws -> some IntentResult {
        var cfg = SharedStore.shared.loadConfig()
        let all = AccentPreset.allCases
        if let idx = all.firstIndex(of: cfg.accent) {
            cfg.accent = all[(idx + 1) % all.count]
        } else {
            cfg.accent = .red
        }
        SharedStore.shared.saveConfig(cfg)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct ToggleBefore15Intent: AppIntent {
    static var title: LocalizedStringResource = "Фильтр до 15:00"
    static var description = IntentDescription("Скрывает или показывает внеурочки после 15:00 прямо на виджете")

    func perform() async throws -> some IntentResult {
        var cfg = SharedStore.shared.loadConfig()
        cfg.onlyBefore15.toggle()
        SharedStore.shared.saveConfig(cfg)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
