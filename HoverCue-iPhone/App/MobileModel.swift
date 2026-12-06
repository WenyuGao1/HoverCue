@preconcurrency import AVFoundation
import Combine
import Foundation
import Translation

@MainActor
final class MobileModel: ObservableObject {
    enum Phase { case idle, starting, live, stopping }

    @Published var preferences: MobilePreferences {
        didSet {
            preferences.save(to: defaults)
            history.interfaceLanguage = preferences.appLanguage.rawValue
        }
    }
    @Published private(set) var phase = Phase.idle
    @Published private(set) var segments: [CaptionSegment] = []
    @Published private(set) var interim = ""
    @Published private(set) var failedSegments = Set<String>()
    @Published private(set) var microphoneSelected = false
    @Published private(set) var headphones = false
    @Published private(set) var voices: [TranslationSpeechVoiceOption] = []
    @Published private(set) var loadingVoices = false
    @Published private(set) var interpretation = false
    @Published private(set) var speechState = ModelState.checking
    @Published private(set) var translationState = ModelState.checking
    @Published private var checkedResourceKey: String?
    @Published private(set) var downloadingSpeech = false
    @Published private(set) var translationDownload: TranslationSession.Configuration?
    @Published private(set) var notice: String?
    @Published private(set) var modeNotice: String?

    let history: TranslationHistoryStore
    let fixtureMode: Bool
    private let defaults: UserDefaults
    private let speech = MobileSpeech()
    private let microphone = MobileMicrophone()
    private let translation = OnDeviceTranslationService()
    private let playback = OnDeviceTranslationSpeechService()
    private var pipeline = CaptionPipelineState()
    private var queue = OrderedTranslationQueue(capacity: 128)
    private var context = TranslationContextWindow()
    private var rules: [TranslationTermRule] = []
    private var startTask: Task<Void, Never>?
    private var stopTask: Task<Void, Never>?
    private var worker: Task<Void, Never>?
    private var audioObservers: Set<AnyCancellable> = []
    private var isInBackground = false
    private var resourceCheck = 0
    private var voiceLoad: Task<Void, Never>?
    private var voiceLocale: String?

    init(defaults: UserDefaults = .standard, history: TranslationHistoryStore? = nil, fixtureMode: Bool = false) {
        self.defaults = defaults
        self.history = history ?? TranslationHistoryStore()
        self.fixtureMode = fixtureMode
        preferences = .load(from: defaults)
        self.history.interfaceLanguage = preferences.appLanguage.rawValue
        refreshHeadphones()
        if !fixtureMode { observeAudio() }
    }

    var busy: Bool { phase != .idle }
    var resourcesReady: Bool {
        checkedResourceKey == resourceKey && speechState == .installed && translationState == .installed
    }
    var resourceKey: String { preferences.speechLocale + ">" + preferences.targetCode }
    var selectedVoice: String {
        let saved = preferences.voices[preferences.targetCode]
        return voices.first(where: { $0.id == saved })?.id ?? voices.first?.id ?? ""
    }

    func selectVoice(_ identifier: String) {
        if selectedVoice != identifier { playback.stop() }
        if identifier.isEmpty { preferences.voices.removeValue(forKey: preferences.targetCode) }
        else { preferences.voices[preferences.targetCode] = identifier }
    }

    func refreshResources() async {
        refreshVoices()
        let key = resourceKey
        resourceCheck &+= 1
        let check = resourceCheck
        if fixtureMode {
            speechState = .installed
            translationState = .installed
            checkedResourceKey = key
            return
        }
        let current = preferences
        if !downloadingSpeech { speechState = .checking }
        if translationDownload == nil { translationState = .checking }
        async let speechStatus = MobileSpeechModule.state(locale: current.speechLocale)
        async let translationStatus = TranslationModelManager.state(source: current.sourceSelection,
                                                                    target: current.targetSelection,
                                                                    preference: .lowLatency)
        let (recognition, translating) = await (speechStatus, translationStatus)
        guard !Task.isCancelled, check == resourceCheck, key == resourceKey else { return }
        if !downloadingSpeech { speechState = recognition }
        if translationDownload == nil { translationState = translating }
        checkedResourceKey = key
    }

    func refreshVoices() {
        let locale = preferences.targetSelection.speechSynthesisLocaleIdentifier
        #if DEBUG
        if fixtureMode {
            voices = [.init(id: "fixture.voice", name: "Sample voice", languageCode: locale, qualityRawValue: 1)]
            return
        }
        #endif
        if voiceLocale != locale { voices = [] }
        guard voiceLoad == nil else { return }
        loadingVoices = true
        voiceLoad = Task { [weak self] in
            let installed = await Task.detached(priority: .utility) {
                TranslationSpeechVoiceCatalog.highestQualityOptions(for: locale)
            }.value
            guard let self else { return }
            self.voiceLoad = nil
            self.loadingVoices = false
            if locale == self.preferences.targetSelection.speechSynthesisLocaleIdentifier {
                self.voices = installed
                self.voiceLocale = locale
            } else {
                self.refreshVoices()
            }
        }
    }

    func prepareSpeech() async {
        guard !downloadingSpeech, !busy, !fixtureMode else { return }
        downloadingSpeech = true
        defer { downloadingSpeech = false }
        let locale = preferences.speechLocale
        do {
            try await MobileSpeechModule.download(locale: locale)
            if preferences.speechLocale == locale { speechState = .installed }
        } catch {
            if preferences.speechLocale == locale { speechState = await MobileSpeechModule.state(locale: locale) }
            if !Task.isCancelled { notice = "Offline speech resources could not be prepared." }
        }
    }

    func prepareTranslation() {
        guard translationDownload == nil, !busy, !fixtureMode, preferences.source != preferences.target else { return }
        translationDownload = .init(source: preferences.sourceSelection.translationLanguage,
                                    target: preferences.targetSelection.translationLanguage,
                                    preferredStrategy: .lowLatency)
    }

    func prepareTranslation(using session: TranslationSession) async {
        guard let configuration = translationDownload else { return }
        do { try await translation.prepareAndUse(session, expectedTarget: preferences.targetSelection) }
        catch {
            if !Task.isCancelled { notice = "Offline translation resources could not be prepared." }
        }
        guard translationDownload == configuration else { return }
        translationDownload = nil
        // This callback is attached to the configuration being cleared. Use a
        // fresh UI task to refresh rather than relying on its cancellation state.
        Task { await refreshResources() }
    }

    func chooseMicrophoneAndStart() {
        microphoneSelected = true
        start()
    }

    func start() {
        guard phase == .idle, !isInBackground, microphoneSelected, resourcesReady else { return }
        phase = .starting
        notice = nil
        modeNotice = nil
        pipeline.start()
        let generation = pipeline.generation
        let settings = preferences
        context.reset()
        rules = settings.termDraft.parsed.rules
        history.setCaptionsActive(true)
        startTask = Task { [weak self] in
            guard let self else { return }
            #if DEBUG
            if self.fixtureMode {
                self.beginFixtures(generation: generation)
                return
            }
            #endif
            do {
                guard await AVAudioApplication.requestRecordPermission() else {
                    if self.pipeline.generation == generation { self.stop(message: "Microphone permission is not granted.") }
                    return
                }
                try Task.checkCancellation()
                try self.translation.activateInstalledSession(source: settings.sourceSelection, target: settings.targetSelection,
                                                              preference: settings.mode)
                self.modeNotice = self.translation.contextualStatusKey
                let prepared = try await self.speech.prepare(locale: settings.speechLocale, vocabulary: self.rules.map(\.source)) { [weak self] event in
                    self?.receive(event, generation: generation)
                } onError: { [weak self] in
                    if self?.pipeline.generation == generation { self?.stop(message: "On-device speech recognition stopped.") }
                }
                try Task.checkCancellation()
                guard self.pipeline.generation == generation else { return }
                try self.microphone.start(format: prepared.0, continuation: prepared.1)
                self.refreshHeadphones()
                self.phase = .live
                self.beginHistory()
            } catch {
                if !Task.isCancelled && self.pipeline.generation == generation {
                    self.stop(message: "Could not start offline captions. Check the microphone and language resources.")
                }
            }
        }
    }

    func stop(message: String? = nil) {
        guard phase == .starting || phase == .live else { return }
        phase = .stopping
        if let message { notice = message }
        pipeline.stop()
        publishCaptions()
        failedSegments.removeAll()
        modeNotice = nil
        context.reset()
        rules = []
        queue.cancelAll()
        worker?.cancel()
        worker = nil
        translation.cancel()
        playback.stop()
        if !fixtureMode { microphone.stop() }
        let starting = startTask
        starting?.cancel()
        startTask = nil
        history.finishSession()
        stopTask = Task { [weak self] in
            await starting?.value
            guard let self else { return }
            await self.speech.stop()
            self.history.setCaptionsActive(false)
            self.phase = .idle
            self.stopTask = nil
        }
    }

    func setInterpretation(_ enabled: Bool) {
        interpretation = enabled
        if !enabled {
            playback.stop()
            stopIfNeededInBackground()
        }
    }

    func setInBackground(_ value: Bool) {
        isInBackground = value
        if value { refreshHeadphones() }
    }

    func dismissNotice() { notice = nil }

    func enableHistory() {
        history.enable()
        if phase == .live { beginHistory() }
    }

    private func beginHistory() {
        history.beginSession(source: preferences.sourceCode, target: preferences.targetCode,
                             generation: pipeline.generation, titleLanguage: preferences.appLanguage.rawValue,
                             summaryLevel: preferences.summaryLevel)
    }

    private func receive(_ event: RecognitionEvent, generation: Int) {
        guard phase == .live, generation == pipeline.generation else { return }
        let normalized = CaptionTextNormalizer.normalizeSource(String(event.text.prefix(4_000)), selection: preferences.sourceSelection)
        let work = pipeline.ingest(.init(id: event.id, text: normalized, isFinal: event.isFinal))
        publishCaptions()
        guard var work else { return }
        if translation.usesContextualMode {
            work.context = context.snapshotAndAppend(work, now: ProcessInfo.processInfo.systemUptime)
        }
        history.record(work)
        guard queue.enqueue(work) else {
            stop(message: "Translation fell behind. Captions stopped to keep the session responsive.")
            return
        }
        translateNext()
    }

    private func translateNext() {
        guard worker == nil else { return }
        let generation = pipeline.generation
        worker = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled, let work = self.queue.popFirst() {
                guard work.generation == self.pipeline.generation else { break }
                do {
                    let text = try await self.translated(work)
                    try Task.checkCancellation()
                    guard work.generation == self.pipeline.generation else { break }
                    self.history.complete(work, translation: text)
                    self.pipeline.applyTranslation(text, to: work.segmentID, generation: work.generation)
                    self.modeNotice = self.translation.contextualStatusKey
                    self.publishCaptions()
                    self.read(text, work: work)
                } catch {
                    guard !Task.isCancelled, work.generation == self.pipeline.generation else { break }
                    self.history.complete(work, translation: nil)
                    if self.segments.contains(where: { $0.id == work.segmentID }) {
                        self.failedSegments.insert(work.segmentID)
                    }
                    self.modeNotice = self.translation.contextualStatusKey
                }
            }
            if generation == self.pipeline.generation { self.worker = nil }
        }
    }

    private func translated(_ work: TranslationWorkItem) async throws -> String {
        #if DEBUG
        if fixtureMode { return Self.fixtureTranslations[work.sequence % Self.fixtureTranslations.count] }
        #endif
        return try await translation.translate(work, rules: rules, queuedCount: queue.items.count)
    }

    private func read(_ text: String, work: TranslationWorkItem) {
        guard interpretation, !fixtureMode, MobileMicrophone.hasHeadphones else { return }
        let result = playback.enqueue(segmentID: work.segmentID, sequence: work.sequence, text: text,
                                      voiceIdentifier: selectedVoice, generation: work.generation)
        switch result {
        case .enqueued: break
        case .voiceUnavailable:
            setInterpretation(false)
            notice = "No installed system voice is available for the target language."
        case .backlogLimitReached:
            setInterpretation(false)
            notice = "Interpretation paused because playback fell behind."
        }
    }

    private func publishCaptions() {
        segments = pipeline.segments
        interim = pipeline.interimSourceText
        failedSegments.formIntersection(segments.map(\.id))
    }

    private func refreshHeadphones() {
        headphones = fixtureMode || MobileMicrophone.hasHeadphones
        if !headphones { playback.stop() }
        stopIfNeededInBackground()
    }

    private func stopIfNeededInBackground() {
        if isInBackground && (phase != .live || !interpretation || !headphones) { stop() }
    }

    private func observeAudio() {
        let center = NotificationCenter.default
        center.publisher(for: AVAudioSession.routeChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refreshHeadphones() }
            .store(in: &audioObservers)
        center.publisher(for: AVAudioSession.interruptionNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                if notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue {
                    self?.stop(message: "Audio was interrupted. Start captions again when ready.")
                }
            }
            .store(in: &audioObservers)
        center.publisher(for: .AVAudioEngineConfigurationChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self, self.phase == .live, !self.microphone.isRunning else { return }
                self.stop(message: "The audio route changed. Start captions again when ready.")
            }
            .store(in: &audioObservers)
    }

    #if DEBUG
    private func beginFixtures(generation: Int) {
        phase = .live
        beginHistory()
        startTask = Task { [weak self] in
            for index in Self.fixtureSources.indices {
                do { try await Task.sleep(for: .milliseconds(125)) } catch { return }
                self?.receive(.init(id: "fixture-\(index)", text: Self.fixtureSources[index], isFinal: true), generation: generation)
            }
        }
    }

    private static let fixtureSources = [
        "The rehearsal has moved to Friday.", "Use the small meeting room on the second floor.",
        "Bring the updated slides by ten.", "The room has a projector.", "Check the slide order before we start.",
        "We’ll run through the opening first.", "Leave five minutes for questions.", "Send any changes to the group.",
        "The room opens at nine thirty.", "Meet outside the room at ten."
    ]
    private static let fixtureTranslations = [
        "彩排改到周五。", "请使用二楼的小会议室。", "十点前带上新版演示稿。", "会议室里有投影仪。",
        "开始前请检查幻灯片顺序。", "我们先练习开场。", "预留五分钟提问。", "有改动请发到群里。",
        "会议室九点半开放。", "十点在会议室门口集合。"
    ]
    #endif
}
