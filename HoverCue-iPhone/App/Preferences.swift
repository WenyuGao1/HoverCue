import Foundation
import SwiftUI

enum MobileTheme: String, CaseIterable, Identifiable, Codable {
    case system, blue, purple, red, lightPink, orange, yellow, green, graphite

    var id: Self { self }
    var title: String {
        switch self {
        case .system: "Follow System"
        case .blue: "Blue"
        case .purple: "Purple"
        case .red: "Red"
        case .lightPink: "Light Pink"
        case .orange: "Orange"
        case .yellow: "Yellow"
        case .green: "Green"
        case .graphite: "Graphite"
        }
    }

    var color: Color {
        switch self {
        case .system: .accentColor
        case .blue: .blue
        case .purple: .purple
        case .red: .red
        case .lightPink: .pink
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .graphite: .gray
        }
    }
}

enum CaptionInk: String, CaseIterable, Identifiable, Codable {
    case automatic, graphite, gold, blue
    var id: Self { self }

    var title: String {
        switch self {
        case .automatic: "Automatic"
        case .graphite: "Graphite"
        case .gold: "Gold"
        case .blue: "Blue"
        }
    }

    func color(dark: Bool, original: Bool) -> Color {
        switch self {
        case .automatic: original ? .secondary : .primary
        case .graphite: dark ? Color(white: 0.78) : Color(white: 0.28)
        case .gold: dark ? Color(red: 1, green: 0.83, blue: 0.46) : Color(red: 0.42, green: 0.28, blue: 0.02)
        case .blue: dark ? Color(red: 0.66, green: 0.82, blue: 1) : Color(red: 0.13, green: 0.31, blue: 0.59)
        }
    }
}

struct MobilePreferences: Codable, Equatable {
    var appLanguage: AppLanguage
    var source: CaptionLanguage = .english
    var target: CaptionLanguage = .chinese
    var sourceScript: ChineseScript = .simplified
    var targetScript: ChineseScript = .simplified
    var speechRegions: [String: String] = [:]
    var voices: [String: String] = [:]
    var mode: TranslationModelPreference = .lowLatency
    var summaryLevel: HistorySummaryLevel = .standard
    var theme: MobileTheme = .system
    var originalInk: CaptionInk = .automatic
    var translatedInk: CaptionInk = .automatic
    var originalSize: Double = 15
    var translatedSize: Double = 21
    var terminology: [String: TranslationTermDraft] = [:]

    init(appLanguage: AppLanguage = Self.systemLanguage) {
        self.appLanguage = appLanguage
    }

    static var systemLanguage: AppLanguage {
        let preferred = Locale.preferredLanguages.first ?? "en"
        if preferred.hasPrefix("zh") {
            return preferred.contains("Hant") || preferred.hasSuffix("-TW") || preferred.hasSuffix("-HK")
                ? .traditionalChinese : .simplifiedChinese
        }
        return AppLanguage(rawValue: String(preferred.prefix(2))) ?? .english
    }

    var sourceSelection: CaptionLanguageSelection { .init(language: source, chineseScript: sourceScript) }
    var targetSelection: CaptionLanguageSelection { .init(language: target, chineseScript: targetScript) }
    var sourceCode: String { source == .chinese ? sourceScript.translationIdentifier : source.languageCode }
    var targetCode: String { target == .chinese ? targetScript.translationIdentifier : target.languageCode }
    var speechVariants: [SpeechVariant] { source.speechVariants(chineseScript: sourceScript) }
    var speechLocale: String {
        let chosen = speechRegions[sourceCode]
        return speechVariants.first(where: { $0.id == chosen })?.id ?? speechVariants[0].id
    }

    var termDraft: TranslationTermDraft {
        get { terminology[pairKey] ?? .init() }
        set { terminology[pairKey] = newValue }
    }

    private var pairKey: String { sourceCode + ">" + targetCode }

    mutating func swapLanguages() {
        swap(&source, &target)
        swap(&sourceScript, &targetScript)
    }

    static func load(from defaults: UserDefaults) -> Self {
        guard let data = defaults.data(forKey: key),
              var stored = try? JSONDecoder().decode(Self.self, from: data) else { return .init() }
        if stored.source == stored.target { stored.target = stored.source == .english ? .chinese : .english }
        stored.originalSize = min(24, max(13, stored.originalSize))
        stored.translatedSize = min(34, max(16, stored.translatedSize))
        return stored
    }

    func save(to defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }

    private static let key = "iphone.preferences.v1"
}
