import ActivityKit
import SwiftUI
import WidgetKit

struct ScheduleLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ScheduleActivityAttributes.self) { context in
            // Экран блокировки и Always-On Display (AOD)
            let accent = AccentPreset(rawValue: context.state.accentRaw)?.color ?? Color(hex: 0xFF4B4B)
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(context.state.header)
                        .font(.caption2.bold())
                        .foregroundStyle(accent)

                    HStack(spacing: 6) {
                        Text(context.state.subject.uppercased())
                            .font(.headline.bold())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if !context.state.room.isEmpty {
                            Text("каб. \(context.state.room)")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(accent.opacity(0.25))
                                .clipShape(Capsule())
                                .foregroundStyle(.white)
                        }
                    }

                    HStack(spacing: 6) {
                        Text(context.state.timeDisplay)
                            .font(.subheadline.bold())
                            .foregroundStyle(.white.opacity(0.92))
                        if let target = context.state.targetDate {
                            Text("·")
                                .foregroundStyle(.secondary)
                            Text(target, style: .relative)
                                .font(.subheadline.bold())
                                .foregroundStyle(accent)
                        }
                    }
                }

                Spacer()

                if !context.state.nextSubject.isEmpty {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("ДАЛЕЕ")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)
                        Text(context.state.nextSubject)
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if !context.state.nextRoom.isEmpty {
                            Text("каб. \(context.state.nextRoom)")
                                .font(.caption2)
                                .foregroundStyle(accent)
                        }
                    }
                }
            }
            .padding(14)
            .activityBackgroundTint(Color.black.opacity(0.75))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let accent = AccentPreset(rawValue: context.state.accentRaw)?.color ?? Color(hex: 0xFF4B4B)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.header)
                            .font(.caption2.bold())
                            .foregroundStyle(accent)
                        Text(context.state.subject)
                            .font(.headline.bold())
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if !context.state.room.isEmpty {
                        Text("каб. \(context.state.room)")
                            .font(.caption.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(accent.opacity(0.25))
                            .clipShape(Capsule())
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.state.timeDisplay)
                            .font(.subheadline.bold())
                        Spacer()
                        if let target = context.state.targetDate {
                            Text(target, style: .relative)
                                .font(.subheadline.bold())
                                .foregroundStyle(accent)
                        }
                    }
                }
            } compactLeading: {
                Text(context.state.subject.prefix(8))
                    .font(.caption2.bold())
                    .foregroundStyle(accent)
            } compactTrailing: {
                if let target = context.state.targetDate {
                    Text(target, style: .timer)
                        .font(.caption2.monospacedDigit().bold())
                        .frame(width: 44)
                } else {
                    Text(context.state.room.isEmpty ? "—" : context.state.room)
                        .font(.caption2.bold())
                }
            } minimal: {
                Image(systemName: "calendar")
                    .foregroundStyle(accent)
            }
        }
    }
}
