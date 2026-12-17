import Foundation
import UIKit
import WidgetKit

final class SharedStore {
    static let shared = SharedStore()
    static let appGroupID = "group.com.glassschedule.app"

    private let scheduleFile = "schedule.json"
    private let configFile = "config.json"
    private let bgFile = "background.jpg"

    private var baseURL: URL {
        if let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupID) {
            return groupURL
        }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    }

    func loadSchedule() -> ScheduleData {
        let url = baseURL.appendingPathComponent(scheduleFile)
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(ScheduleData.self, from: data) else {
            return ScheduleData.sample
        }
        return decoded
    }

    func saveSchedule(_ schedule: ScheduleData) {
        let url = baseURL.appendingPathComponent(scheduleFile)
        if let data = try? JSONEncoder().encode(schedule) {
            try? data.write(to: url, options: .atomic)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    func loadConfig() -> AppConfig {
        let url = baseURL.appendingPathComponent(configFile)
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(AppConfig.self, from: data) else {
            return AppConfig()
        }
        return decoded
    }

    func saveConfig(_ config: AppConfig) {
        let url = baseURL.appendingPathComponent(configFile)
        if let data = try? JSONEncoder().encode(config) {
            try? data.write(to: url, options: .atomic)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    func loadBackgroundImage() -> UIImage? {
        let url = baseURL.appendingPathComponent(bgFile)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    func saveBackgroundImage(_ image: UIImage) {
        let url = baseURL.appendingPathComponent(bgFile)
        if let data = image.jpegData(compressionQuality: 0.88) {
            try? data.write(to: url, options: .atomic)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    func deleteBackgroundImage() {
        let url = baseURL.appendingPathComponent(bgFile)
        try? FileManager.default.removeItem(at: url)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
