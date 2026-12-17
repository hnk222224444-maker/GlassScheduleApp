import Foundation
import UIKit

enum GeminiScannerError: LocalizedError {
    case missingApiKey
    case invalidImage
    case apiError(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .missingApiKey: return "Сначала введи свой бесплатный API-ключ Gemini."
        case .invalidImage: return "Не удалось обработать фото."
        case .apiError(let msg): return msg
        case .invalidResponse: return "Нейросеть вернула неверный формат расписания."
        }
    }
}

enum GeminiScanner {
    static let models = [
        "gemini-3.5-flash-lite",
        "gemini-3.5-flash",
        "gemini-3.0-flash",
        "gemini-2.5-flash-lite",
    ]

    struct ParsedPayload: Codable {
        var days: [String: [Lesson]]
    }

    static func scan(image: UIImage, apiKey: String, mode: String, currentSchedule: ScheduleData) async throws -> ScheduleData {
        let cleanKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else { throw GeminiScannerError.missingApiKey }
        guard let jpegData = ImageBlur.downscaleForAPI(image) else { throw GeminiScannerError.invalidImage }
        let b64 = jpegData.base64EncodedString()

        let prompt: String
        if mode == "bells" {
            let existingJSON = (try? String(data: JSONEncoder().encode(currentSchedule.days), encoding: .utf8)) ?? "{}"
            prompt = """
            На фото расписание звонков школы. Извлеки время начала и конца каждого урока (1, 2, 3, ...) в формате HH:MM и примени его к существующему расписанию:
            \(existingJSON)
            Верни ТОЛЬКО обновлённый JSON в формате {"days":{"1":[{"subject":"...","room":"...","start":"HH:MM","end":"HH:MM"}]}}.
            """
        } else {
            prompt = """
            Ты — точный парсер школьного расписания. На фото — расписание уроков.
            Извлеки все учебные дни и уроки в строгий JSON формата:
            {"days":{"1":[{"subject":"Название предмета","room":"номер кабинета или пустая строка","start":"08:30","end":"09:15"}]}}
            Правила:
            - Ключи дней: "1"=Понедельник, "2"=Вторник, "3"=Среда, "4"=Четверг, "5"=Пятница, "6"=Суббота.
            - Если на фото указано время звонков — используй его.
            - Если время звонков НЕ указано — подставь стандартные звонки:
              1: 08:30-09:15, 2: 09:25-10:10, 3: 10:25-11:10, 4: 11:25-12:10, 5: 12:20-13:05, 6: 13:15-14:00, 7: 14:10-14:55, 8: 15:05-15:50.
            - В поле "room" пиши только номер/название кабинета без слова "каб.".
            - Верни ТОЛЬКО валидный JSON.
            """
        }

        let bodyObj: [String: Any] = [
            "contents": [
                [
                    "parts": [
                        ["text": prompt],
                        ["inlineData": ["mimeType": "image/jpeg", "data": b64]]
                    ]
                ]
            ],
            "generationConfig": [
                "responseMimeType": "application/json",
                "temperature": 0.1
            ]
        ]

        let bodyData = try JSONSerialization.data(withJSONObject: bodyObj)
        var lastError = "Неизвестная ошибка Gemini API"

        for model in models {
            guard let encodedKey = cleanKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                  let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent?key=\(encodedKey)") else {
                continue
            }

            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.timeoutInterval = 45
            req.httpBody = bodyData

            do {
                let (data, _) = try await URLSession.shared.data(for: req)
                guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    lastError = "Пустой ответ от сервера"
                    continue
                }

                if let errObj = json["error"] as? [String: Any] {
                    let msg = (errObj["message"] as? String) ?? "Ошибка Gemini API"
                    let code = (errObj["code"] as? Int) ?? 0
                    lastError = msg
                    if code == 503 || code == 429 || code == 404 ||
                        msg.localizedCaseInsensitiveContains("high demand") ||
                        msg.localizedCaseInsensitiveContains("no longer available") ||
                        msg.localizedCaseInsensitiveContains("overloaded") {
                        continue
                    }
                    throw GeminiScannerError.apiError(msg)
                }

                if let candidates = json["candidates"] as? [[String: Any]],
                   let content = candidates.first?["content"] as? [String: Any],
                   let parts = content["parts"] as? [[String: Any]],
                   let rawText = parts.first?["text"] as? String {
                    let cleaned = rawText
                        .replacingOccurrences(of: "```json", with: "")
                        .replacingOccurrences(of: "```", with: "")
                        .trimmingCharacters(in: .whitespacesAndNewlines)

                    if let payloadData = cleaned.data(using: .utf8),
                       let parsed = try? JSONDecoder().decode(ParsedPayload.self, from: payloadData) {
                        var updated = currentSchedule
                        updated.days = parsed.days
                        return updated
                    }
                }
                lastError = "Не удалось разобрать JSON ответа"
            } catch let err as GeminiScannerError {
                throw err
            } catch {
                lastError = error.localizedDescription
            }
        }

        throw GeminiScannerError.apiError(lastError)
    }
}
