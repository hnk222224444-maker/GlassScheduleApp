import SwiftUI
import WidgetKit

@main
struct GlassScheduleWidgetBundle: WidgetBundle {
    var body: some Widget {
        ScheduleWidget()
        ScheduleLiveActivity()
    }
}
