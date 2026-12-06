import Foundation

enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case english = "en"
    case simplifiedChinese = "zh-Hans"
    case traditionalChinese = "zh-Hant"
    case german = "de"
    case spanish = "es"
    case french = "fr"
    case italian = "it"
    case japanese = "ja"
    case korean = "ko"
    case portuguese = "pt"

    var id: String { rawValue }
    var locale: Locale { Locale(identifier: rawValue) }

    func displayName(in interfaceLanguage: AppLanguage) -> String {
        interfaceLanguage.locale.localizedString(forIdentifier: rawValue)
            ?? locale.localizedString(forIdentifier: rawValue)
            ?? rawValue
    }

    func localized(_ key: String) -> String {
        guard self != .english,
              let localizationPath = Bundle.main.path(forResource: rawValue, ofType: "lproj"),
              let localizationBundle = Bundle(path: localizationPath) else {
            return key
        }
        return localizationBundle.localizedString(forKey: key, value: key, table: "Localizable")
    }
}
