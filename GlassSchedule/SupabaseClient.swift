import AuthenticationServices
import Foundation
import UIKit

enum SupabaseConfig {
    // Вставь данные из своего бесплатного проекта на https://supabase.com (Project Settings -> API)
    static let projectURL = "" // Например: "https://xxxxxxxxxxxx.supabase.co"
    static let anonKey = ""    // Например: "eyJhbGciOiJIUzI1NiIsInR5cCI6..."
    static let callbackScheme = "glassschedule"

    static var isConfigured: Bool {
        !projectURL.trimmingCharacters(in: .whitespaces).isEmpty &&
        !anonKey.trimmingCharacters(in: .whitespaces).isEmpty
    }
}

enum SupabaseError: LocalizedError {
    case notConfigured
    case cancelled
    case invalidResponse
    case serverError(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Облако Supabase ещё не подключено. Впиши SUPABASE URL и ANON KEY в SupabaseClient.swift (или пользуйся офлайн-кодом GLASS1 — он работает сразу!)."
        case .cancelled:
            return "Вход отменён."
        case .invalidResponse:
            return "Неверный ответ от сервера Supabase."
        case .serverError(let msg):
            return msg
        }
    }
}

@MainActor
final class SupabaseAuthPresenter: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = SupabaseAuthPresenter()
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow } ?? ASPresentationAnchor()
    }
}

enum SupabaseClient {
    /// Вход через Google (OAuth) с помощью встроенного ASWebAuthenticationSession
    @MainActor
    static func signInWithGoogle() async throws -> (email: String, accessToken: String) {
        guard SupabaseConfig.isConfigured else { throw SupabaseError.notConfigured }

        let redirect = "\(SupabaseConfig.callbackScheme)://auth-callback"
        guard let encodedRedirect = redirect.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let authURL = URL(string: "\(SupabaseConfig.projectURL)/auth/v1/authorize?provider=google&redirect_to=\(encodedRedirect)") else {
            throw SupabaseError.invalidResponse
        }

        let callbackURL: URL = try await withCheckedThrowingContinuation { cont in
            let session = ASWebAuthenticationSession(
                url: authURL,
                callbackURLScheme: SupabaseConfig.callbackScheme
            ) { url, err in
                if let err = err {
                    cont.resume(throwing: err)
                    return
                }
                guard let url = url else {
                    cont.resume(throwing: SupabaseError.cancelled)
                    return
                }
                cont.resume(returning: url)
            }
            session.presentationContextProvider = SupabaseAuthPresenter.shared
            session.prefersEphemeralWebBrowserSession = false
            session.start()
        }

        // Supabase возвращает #access_token=... в fragment URL
        let fragment = callbackURL.fragment ?? ""
        var params: [String: String] = [:]
        for pair in fragment.split(separator: "&") {
            let kv = pair.split(separator: "=", maxSplits: 1)
            if kv.count == 2 {
                params[String(kv[0])] = String(kv[1]).removingPercentEncoding ?? String(kv[1])
            }
        }

        guard let token = params["access_token"], !token.isEmpty else {
            throw SupabaseError.invalidResponse
        }

        // Получаем email пользователя
        let email = (try? await fetchUserEmail(accessToken: token)) ?? "Google-аккаунт"
        return (email: email, accessToken: token)
    }

    private static func fetchUserEmail(accessToken: String) async throws -> String {
        guard let url = URL(string: "\(SupabaseConfig.projectURL)/auth/v1/user") else {
            throw SupabaseError.invalidResponse
        }
        var req = URLRequest(url: url)
        req.setValue(SupabaseConfig.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        let (data, _) = try await URLSession.shared.data(for: req)
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let email = json["email"] as? String {
            return email
        }
        return "Google-аккаунт"
    }

    /// Публикует пресет (Виджет + Расписание) в Supabase и возвращает короткий 6-значный код (например, A7K9P2)
    static func publishPreset(shareCode: String, author: String, accessToken: String) async throws -> String {
        guard SupabaseConfig.isConfigured else { throw SupabaseError.notConfigured }

        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        let shortCode = String((0..<6).map { _ in chars.randomElement()! })

        guard let url = URL(string: "\(SupabaseConfig.projectURL)/rest/v1/presets") else {
            throw SupabaseError.invalidResponse
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue(SupabaseConfig.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(accessToken.isEmpty ? SupabaseConfig.anonKey : accessToken)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("return=minimal", forHTTPHeaderField: "Prefer")

        let payload: [String: Any] = [
            "code": shortCode,
            "author": author.isEmpty ? "Ученик" : author,
            "payload": shareCode
        ]
        req.body = try JSONSerialization.data(withJSONObject: payload)

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "Ошибка публикации"
            throw SupabaseError.serverError(msg)
        }
        return shortCode
    }

    /// Скачивает пресет друга по 6-значному облачному коду
    static func fetchPreset(shortCode: String) async throws -> String {
        guard SupabaseConfig.isConfigured else { throw SupabaseError.notConfigured }
        let clean = shortCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard let encoded = clean.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "\(SupabaseConfig.projectURL)/rest/v1/presets?code=eq.\(encoded)&select=payload") else {
            throw SupabaseError.invalidResponse
        }

        var req = URLRequest(url: url)
        req.setValue(SupabaseConfig.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(SupabaseConfig.anonKey)", forHTTPHeaderField: "Authorization")

        let (data, _) = try await URLSession.shared.data(for: req)
        if let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
           let payload = arr.first?["payload"] as? String {
            return payload
        }
        throw SupabaseError.serverError("Код «\(clean)» не найден.")
    }
}
