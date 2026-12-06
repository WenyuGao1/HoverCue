@preconcurrency import AVFoundation
import Foundation
import Speech

enum MobileSpeechModule {
    case speech(SpeechTranscriber)
    case dictation(DictationTranscriber)

    static func select(locale identifier: String) async -> Self? {
        let requested = Locale(identifier: identifier)
        if SpeechTranscriber.isAvailable,
           let locale = await SpeechTranscriber.supportedLocale(equivalentTo: requested) {
            return .speech(SpeechTranscriber(locale: locale, preset: .timeIndexedProgressiveTranscription))
        }
        guard let locale = await DictationTranscriber.supportedLocale(equivalentTo: requested) else { return nil }
        var preset = DictationTranscriber.Preset.progressiveLongDictation
        preset.attributeOptions.insert(.audioTimeRange)
        return .dictation(DictationTranscriber(locale: locale, preset: preset))
    }

    var module: any SpeechModule {
        switch self {
        case .speech(let module): module
        case .dictation(let module): module
        }
    }

    static func state(locale: String) async -> ModelState {
        guard let selected = await select(locale: locale) else { return .unsupported }
        return switch await AssetInventory.status(forModules: [selected.module]) {
        case .unsupported: .unsupported
        case .supported: .downloadable
        case .downloading: .downloading
        case .installed: .installed
        @unknown default: .error
        }
    }

    static func download(locale: String) async throws {
        guard let selected = await select(locale: locale) else { throw MobileAudioError.speechUnavailable }
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [selected.module]) {
            try await request.downloadAndInstall()
        }
        guard await AssetInventory.status(forModules: [selected.module]) == .installed else {
            throw MobileAudioError.speechUnavailable
        }
    }
}

enum MobileAudioError: Error {
    case speechUnavailable, noInput, notPrepared
}

@MainActor
final class MobileSpeech {
    private var analyzer: SpeechAnalyzer?
    private var continuation: AsyncStream<AnalyzerInput>.Continuation?
    private var analysisTask: Task<Void, Never>?
    private var resultTask: Task<Void, Never>?

    func prepare(
        locale: String,
        vocabulary: [String],
        onEvent: @escaping @MainActor (RecognitionEvent) -> Void,
        onError: @escaping @MainActor () -> Void
    ) async throws -> (AVAudioFormat, AsyncStream<AnalyzerInput>.Continuation) {
        guard let selected = await MobileSpeechModule.select(locale: locale) else {
            throw MobileAudioError.speechUnavailable
        }
        let modules = [selected.module]
        guard await AssetInventory.status(forModules: modules) == .installed else { throw MobileAudioError.notPrepared }
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: modules) else {
            throw MobileAudioError.speechUnavailable
        }
        let analyzer = SpeechAnalyzer(modules: modules, options: .init(priority: .userInitiated, modelRetention: .whileInUse))
        try await analyzer.setContext(SpeechContextManager.makeContext(vocabulary: vocabulary))
        try await analyzer.prepareToAnalyze(in: format)
        if Task.isCancelled {
            await analyzer.cancelAndFinishNow()
            throw CancellationError()
        }

        let (stream, continuation) = AsyncStream.makeStream(of: AnalyzerInput.self, bufferingPolicy: .bufferingNewest(24))
        self.analyzer = analyzer
        self.continuation = continuation
        resultTask = Task {
            do {
                switch selected {
                case .speech(let transcriber):
                    for try await result in transcriber.results {
                        try Task.checkCancellation()
                        onEvent(Self.event(result, text: result.text))
                    }
                case .dictation(let transcriber):
                    for try await result in transcriber.results {
                        try Task.checkCancellation()
                        onEvent(Self.event(result, text: result.text))
                    }
                }
            } catch {
                if !Task.isCancelled { onError() }
            }
        }
        analysisTask = Task {
            do { try await analyzer.start(inputSequence: stream) }
            catch { if !Task.isCancelled { onError() } }
        }
        return (format, continuation)
    }

    func stop() async {
        continuation?.finish()
        continuation = nil
        analysisTask?.cancel()
        resultTask?.cancel()
        analysisTask = nil
        resultTask = nil
        let old = analyzer
        analyzer = nil
        await old?.cancelAndFinishNow()
    }

    private static func event(_ result: any SpeechModuleResult, text: AttributedString) -> RecognitionEvent {
        let start = result.range.start
        return RecognitionEvent(id: "\(start.value)/\(start.timescale)", text: String(text.characters), isFinal: result.isFinal)
    }
}

/// The audio callback copies at most three buffers into the conversion queue.
/// It never schedules main-actor work and never retains input past stop.
private final class MobileAudioBridge: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.wenyugao.hovercue.iphone.audio", qos: .userInitiated)
    private let slots = DispatchSemaphore(value: 3)
    private let converter: AudioBufferConverter
    private let continuation: AsyncStream<AnalyzerInput>.Continuation

    init(format: AVAudioFormat, continuation: AsyncStream<AnalyzerInput>.Continuation) {
        converter = AudioBufferConverter(targetFormat: format)
        self.continuation = continuation
    }

    func push(_ buffer: AVAudioPCMBuffer) {
        guard slots.wait(timeout: .now()) == .success else { return }
        guard let buffer = AudioBufferConverter.copyPCMBuffer(buffer) else {
            slots.signal()
            return
        }
        queue.async { [self] in
            defer { slots.signal() }
            if let input = converter.convert(buffer) { continuation.yield(input) }
        }
    }

    func stop() { continuation.finish() }
}

@MainActor
final class MobileMicrophone {
    private var engine: AVAudioEngine?
    private var bridge: MobileAudioBridge?
    private let session = AVAudioSession.sharedInstance()
    private var sessionActive = false

    static var hasHeadphones: Bool {
        AVAudioSession.sharedInstance().currentRoute.outputs.contains { output in
            switch output.portType {
            case .headphones, .bluetoothA2DP, .bluetoothLE, .bluetoothHFP: true
            default: false
            }
        }
    }

    func start(format: AVAudioFormat, continuation: AsyncStream<AnalyzerInput>.Continuation) throws {
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.allowBluetoothA2DP])
            try session.setActive(true)
            sessionActive = true
            let engine = AVAudioEngine()
            let input = engine.inputNode
            let native = input.outputFormat(forBus: 0)
            guard native.channelCount > 0, native.sampleRate > 0 else { throw MobileAudioError.noInput }
            let bridge = MobileAudioBridge(format: format, continuation: continuation)
            // AVAudioEngine delivers buffers off the main actor.
            input.installTap(onBus: 0, bufferSize: 4096, format: native) { @Sendable buffer, _ in
                bridge.push(buffer)
            }
            self.engine = engine
            self.bridge = bridge
            engine.prepare()
            try engine.start()
        } catch {
            stop()
            throw error
        }
    }

    func stop() {
        bridge?.stop()
        bridge = nil
        if let engine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
            self.engine = nil
        }
        if sessionActive {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            sessionActive = false
        }
    }

    var isRunning: Bool { engine?.isRunning == true }
}
