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
