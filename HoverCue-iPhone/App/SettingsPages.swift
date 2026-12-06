import SwiftUI

struct SettingsPage: View {
    @EnvironmentObject private var model: MobileModel
    let open: (MobileRoute) -> Void

    var body: some View {
        MobilePage("Settings") {
            MobileGroup("Translation") {
                row("Translation model", value: model.l(model.preferences.mode.titleKey), route: .mode, id: "mode")
                row("Reading and voice", route: .voice, id: "voice")
                row("Offline languages", value: model.l(model.resourcesReady ? "Ready" : "Check resources"), route: .resources, id: "resources")
                row("Terminology", value: model.preferences.termDraft.parsed.rules.count.formatted(.number.locale(model.preferences.appLanguage.locale)), route: .terminology, id: "terms")
            }
            MobileGroup("History and privacy") {
                row("AI summaries and history", route: .history, id: "history")
            }
            MobileGroup("General") {
                row("App language", value: model.preferences.appLanguage.displayName(in: model.preferences.appLanguage), route: .language, id: "language")
                row("Caption appearance", route: .appearance, id: "appearance")
                row("Menu theme color", value: model.l(model.preferences.theme.title), route: .theme, id: "theme")
            }
        }
        .accessibilityIdentifier("settings.page")
    }

    private func row(_ key: String, value: String? = nil, route: MobileRoute, id: String) -> some View {
        Button { open(route) } label: {
            MobileRow(model.l(key), value: value, icon: "chevron.right")
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings." + id)
    }
}

struct MobilePage<Content: View>: View {
    @EnvironmentObject private var model: MobileModel
    let title: String
    let localizedTitle: Bool
    @ViewBuilder let content: () -> Content

    init(_ title: String, localizedTitle: Bool = true, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.localizedTitle = localizedTitle
        self.content = content
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                Text(localizedTitle ? model.l(title) : title)
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("page.title")
                content()
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 15)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(uiColor: .systemBackground))
    }
}

struct MobileGroup<Content: View>: View {
    @EnvironmentObject private var model: MobileModel
    let title: String
    @ViewBuilder let content: () -> Content

    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(model.l(title)).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 3)
            content()
        }
    }
}

struct MobileRow: View {
    let title: String
    let value: String?
    let icon: String?

    init(_ title: String, value: String? = nil, icon: String? = nil) {
        self.title = title
        self.value = value
        self.icon = icon
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Text(title).fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 8)
                        if let value { detail(value).fixedSize(horizontal: true, vertical: false) }
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).fixedSize(horizontal: false, vertical: true)
                        if let value { detail(value).fixedSize(horizontal: false, vertical: true) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let icon {
                    Image(systemName: icon).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 5)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            Divider().accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private func detail(_ value: String) -> some View {
        Text(value).font(.subheadline).foregroundStyle(.secondary)
    }
}

struct MobileChoice<Value: Hashable>: Identifiable {
    let value: Value
    let title: String
    var id: Value { value }
}

struct MobileChoiceMenu<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let choices: [MobileChoice<Value>]

    var body: some View {
        Menu {
            ForEach(choices) { choice in
                Button {
                    selection = choice.value
                } label: {
                    if choice.value == selection {
                        Label(choice.title, systemImage: "checkmark")
                    } else {
                        Text(choice.title)
                    }
                }
            }
        } label: {
            MobileRow(title, value: choices.first { $0.value == selection }?.title,
                      icon: "chevron.up.chevron.down")
        }
        .buttonStyle(.plain)
    }
}

struct MobileNote: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.footnote).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct LanguagePage: View {
    @EnvironmentObject private var model: MobileModel

    var body: some View {
        MobilePage("Caption languages") {
            MobileGroup("Source language") {
                languagePicker("Source language", selection: $model.preferences.source, excluding: model.preferences.target)
                if model.preferences.source == .chinese { scriptPicker($model.preferences.sourceScript) }
                if model.preferences.speechVariants.count > 1 {
                    MobileChoiceMenu(title: model.l("Speech region"), selection: Binding(
                        get: { model.preferences.speechLocale },
                        set: { model.preferences.speechRegions[model.preferences.sourceCode] = $0 }
                    ), choices: model.preferences.speechVariants.map {
                        .init(value: $0.id, title: $0.displayName(in: model.preferences.appLanguage))
                    })
                    .accessibilityIdentifier("languages.region")
                }
            }
            MobileGroup("Target language") {
                languagePicker("Target language", selection: $model.preferences.target, excluding: model.preferences.source)
                if model.preferences.target == .chinese { scriptPicker($model.preferences.targetScript) }
            }
            Button {
                model.preferences.swapLanguages()
            } label: {
                Label(model.l("Swap languages"), systemImage: "arrow.up.arrow.down")
                    .frame(minHeight: 44)
            }
            .accessibilityIdentifier("languages.swap")
        }
        .disabled(model.busy || model.translationDownload != nil || model.downloadingSpeech)
    }

    private func languagePicker(_ title: String, selection: Binding<CaptionLanguage>, excluding: CaptionLanguage) -> some View {
        MobileChoiceMenu(title: model.l(title), selection: selection,
                         choices: CaptionLanguage.allCases.filter { $0 != excluding }.map {
            .init(value: $0, title: $0.displayName(in: model.preferences.appLanguage))
        })
    }

    private func scriptPicker(_ selection: Binding<ChineseScript>) -> some View {
        MobileChoiceMenu(title: model.l("Chinese script"), selection: selection,
                         choices: ChineseScript.allCases.map { .init(value: $0, title: model.l($0.localizationKey)) })
    }
}

struct ResourcesPage: View {
    @EnvironmentObject private var model: MobileModel

    var body: some View {
        MobilePage("Offline languages") {
            MobileNote(model.languagePair)
            MobileGroup("Speech recognition") {
                MobileRow(model.l("Speech model"), value: model.l(status(model.speechState, busy: model.downloadingSpeech)))
                if model.speechState == .downloadable {
                    Button(model.l("Download speech model")) { Task { await model.prepareSpeech() } }
                        .frame(minHeight: 44)
                        .disabled(model.busy || model.downloadingSpeech)
                }
            }
            MobileGroup("Translation") {
                MobileRow(model.l("Translation model"), value: model.l(status(model.translationState, busy: model.translationDownload != nil)))
                if model.translationState == .downloadable {
                    Button(model.l("Download translation model")) { model.prepareTranslation() }
                        .frame(minHeight: 44)
                        .disabled(model.busy || model.translationDownload != nil)
                }
            }
            MobileNote(model.l("Once language resources are ready, you can use captions offline."))
            if model.resourcesReady {
                Label(model.l("Ready"), systemImage: "checkmark.circle").foregroundStyle(.secondary)
            } else {
                Button(model.l("Check resources")) { Task { await model.refreshResources() } }
                    .frame(minHeight: 44)
                    .disabled(model.downloadingSpeech || model.translationDownload != nil)
            }
        }
    }

    private func status(_ state: ModelState, busy: Bool) -> String {
        if busy { return "Downloading…" }
        return switch state {
        case .checking: "Checking…"
        case .installed: "Ready"
        case .unsupported: "Unavailable"
        case .downloadable: "Download required"
        case .downloading: "Downloading…"
        case .error: "Unavailable"
        }
    }
}

struct ModePage: View {
    @EnvironmentObject private var model: MobileModel

    var body: some View {
        MobilePage("Translation model") {
            VStack(spacing: 0) {
                ForEach(TranslationModelPreference.allCases) { mode in
                    Button { model.preferences.mode = mode } label: {
                        MobileRow(model.l(mode.titleKey), icon: model.preferences.mode == mode ? "checkmark" : nil)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(model.preferences.mode == mode ? .isSelected : [])
                }
            }
            .disabled(model.busy)
            MobileNote(model.l(model.preferences.mode.descriptionKey))
            if model.preferences.mode == .contextual,
               let key = ContextualModelAvailability.current(source: model.preferences.sourceSelection,
                                                             target: model.preferences.targetSelection).messageKey {
                MobileNote(model.l(key))
            }
        }
    }
}

struct VoicePage: View {
    @EnvironmentObject private var model: MobileModel

    var body: some View {
        MobilePage("Reading and voice") {
            MobileNote(model.l("Reads every stable translation in order and gradually speeds up when playback falls behind."))
            MobileNote(model.l("Each timbre uses its highest-quality installed version for the target language."))
            if model.loadingVoices && model.voices.isEmpty {
                ProgressView(model.l("Checking…"))
            } else if model.voices.isEmpty {
                MobileNote(model.l("No installed system voice is available for the target language."))
            } else {
                MobileGroup("Voice") {
                    ForEach(model.voices) { voice in
                        Button { model.selectVoice(voice.id) } label: {
                            MobileRow(voice.name, value: model.l(voice.qualityLocalizationKey),
                                      icon: model.selectedVoice == voice.id ? "checkmark" : nil)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(model.selectedVoice == voice.id ? .isSelected : [])
                    }
                }
            }
        }
    }
}

struct AppLanguagePage: View {
    @EnvironmentObject private var model: MobileModel

    var body: some View {
        MobilePage("App language") {
            MobileNote(model.l("Changes the language of menus and settings."))
            VStack(spacing: 0) {
                ForEach(AppLanguage.allCases) { language in
                    Button { model.preferences.appLanguage = language } label: {
                        MobileRow(language.displayName(in: language),
                                  icon: model.preferences.appLanguage == language ? "checkmark" : nil)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("appLanguage." + language.rawValue)
                    .accessibilityAddTraits(model.preferences.appLanguage == language ? .isSelected : [])
                }
            }
        }
    }
}

struct ThemePage: View {
    @EnvironmentObject private var model: MobileModel

    var body: some View {
        MobilePage("Menu theme color") {
            VStack(spacing: 0) {
                ForEach(MobileTheme.allCases) { theme in
                    Button { model.preferences.theme = theme } label: {
                        HStack(spacing: 12) {
                            Circle().fill(theme.color).frame(width: 15, height: 15)
                                .accessibilityHidden(true)
                            MobileRow(model.l(theme.title), icon: model.preferences.theme == theme ? "checkmark" : nil)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("theme." + theme.rawValue)
                    .accessibilityAddTraits(model.preferences.theme == theme ? .isSelected : [])
                }
            }
        }
    }
}

struct AppearancePage: View {
    @EnvironmentObject private var model: MobileModel

    var body: some View {
        MobilePage("Caption appearance") {
            MobileNote(model.l("Adjust the original and translated captions separately."))
            MobileGroup("Original") {
                controls(size: $model.preferences.originalSize, range: 13...24,
                         ink: $model.preferences.originalInk, sizeTitle: "Original caption font size", id: "original")
            }
            MobileGroup("Translation") {
                controls(size: $model.preferences.translatedSize, range: 16...34,
                         ink: $model.preferences.translatedInk, sizeTitle: "Translated caption font size", id: "translation")
            }
        }
    }

    private func controls(size: Binding<Double>, range: ClosedRange<Double>, ink: Binding<CaptionInk>, sizeTitle: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            MobileRow(model.l("Text size"), value: "\(Int(size.wrappedValue)) pt")
            Slider(value: size, in: range, step: 1)
                .accessibilityLabel(model.l(sizeTitle))
                .accessibilityIdentifier("appearance." + id + ".size")
            MobileChoiceMenu(title: model.l("Color"), selection: ink,
                             choices: CaptionInk.allCases.map { .init(value: $0, title: model.l($0.title)) })
            .accessibilityIdentifier("appearance." + id + ".color")
        }
    }
}
