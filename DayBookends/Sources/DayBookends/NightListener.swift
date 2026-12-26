import AVFoundation
import Speech

/// Listens for a short sentence after the moon button is pressed.
///
/// Privacy rules built in:
/// - The microphone is on only between `start` and `stop`, never in the background.
/// - Recognition must run on the Mac itself (`requiresOnDeviceRecognition`).
///   If the language can't be recognized on-device, it stops with an error
///   instead of sending audio to a server.
///
/// macOS 26 adds SpeechAnalyzer; SFSpeechRecognizer still works there and on
/// macOS 14-15, so this file uses it for one code path. Moving to SpeechAnalyzer
/// later only touches `begin(localeID:)`.
@MainActor
final class NightListener: NightListening {
    enum ListenError: LocalizedError {
        case missingUsageDescription
        case speechDenied
        case microphoneDenied
        case recognizerUnavailable(String)
        case onDeviceUnsupported(String)
        case audio(String)
        case noMicrophone
        case microphoneChanged
        case recognition(String)

        var errorDescription: String? {
            switch self {
            case .missingUsageDescription:
                return "앱의 Info.plist에 마이크·음성 인식 설명이 없어요. README의 HostApp 설정을 확인해 주세요."
            case .speechDenied:
                return "음성 인식이 꺼져 있어요. 시스템 설정 > 개인정보 보호 및 보안 > 음성 인식에서 켜 주세요."
            case .microphoneDenied:
                return "마이크가 꺼져 있어요. 시스템 설정 > 개인정보 보호 및 보안 > 마이크에서 켜 주세요."
            case .recognizerUnavailable(let id):
                return "\(Self.languageName(id)) 음성 인식을 지금 쓸 수 없어요."
            case .onDeviceUnsupported(let id):
                return "\(Self.languageName(id))는 이 맥에서 기기 내 인식을 지원하지 않아요. 설정에서 다른 언어를 골라 주세요."
            case .audio(let detail):
                return "마이크를 시작하지 못했어요. \(detail)"
            case .noMicrophone:
                return "연결된 마이크가 없어요. 마이크나 이어폰을 연결해 주세요."
            case .microphoneChanged:
                return "듣는 중에 마이크가 바뀌었어요. 다시 눌러 주세요."
            case .recognition(let detail):
                return "음성을 알아듣는 중에 문제가 생겼어요. \(detail)"
            }
        }

        /// "ko-KR" means nothing to most people; "한국어" does.
        private static func languageName(_ id: String) -> String {
            guard let code = Locale(identifier: id).language.languageCode?.identifier else { return id }
            return Locale(identifier: "ko").localizedString(forLanguageCode: code) ?? id
        }
    }

    /// Made fresh for each session: a reused engine keeps the format of the
    /// microphone it first saw, and crashes after headphones are swapped.
    private var engine: AVAudioEngine?
    private var engineObserver: NSObjectProtocol?
    /// Changes on every `stop`, so late callbacks from an earlier session
    /// (a permission dialog, a cancelled recognition) can't touch a new one.
    private var session = 0
    /// Held while listening: nothing promises that the task keeps it alive.
    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var timeoutTask: Task<Void, Never>?
    private var onTranscript: ((String) -> Void)?
    private var onFinish: ((Error?) -> Void)?
    private(set) var isListening = false

    /// Calls `onTranscript` with each partial transcript and `onFinish` once
    /// when listening ends without `stop()` (timeout, error or final result).
    func start(localeID: String,
               hints: [String],
               timeout: TimeInterval,
               onTranscript: @escaping (String) -> Void,
               onFinish: @escaping (Error?) -> Void) {
        stop()
        let session = self.session
        isListening = true
        self.onTranscript = onTranscript
        self.onFinish = onFinish

        let info = Bundle.main.infoDictionary ?? [:]
        guard info["NSMicrophoneUsageDescription"] != nil, info["NSSpeechRecognitionUsageDescription"] != nil else {
            finish(ListenError.missingUsageDescription, session: session)
            return
        }

        Task { [weak self] in
            guard await NightListener.requestSpeechAuthorization() else {
                self?.finish(ListenError.speechDenied, session: session)
                return
            }
            guard await AVCaptureDevice.requestAccess(for: .audio) else {
                self?.finish(ListenError.microphoneDenied, session: session)
                return
            }
            guard let self, self.isListening, self.session == session else { return }
            do {
                try self.begin(localeID: localeID, hints: hints)
                self.timeoutTask = Task { [weak self] in
                    try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                    guard !Task.isCancelled else { return }
                    self?.finish(nil, session: session)
                }
            } catch {
                self.finish(error, session: session)
            }
        }
    }

    /// Stops without calling `onFinish`.
    func stop() {
        timeoutTask?.cancel()
        timeoutTask = nil
        session += 1
        if let engineObserver { NotificationCenter.default.removeObserver(engineObserver) }
        engineObserver = nil
        if let engine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        engine = nil
        request?.endAudio()
        request = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        recognizer = nil
        isListening = false
        onTranscript = nil
        onFinish = nil
    }

    private func finish(_ error: Error?, session: Int) {
        guard isListening, session == self.session else { return }
        let callback = onFinish
        stop()
        callback?(error)
    }

    private func begin(localeID: String, hints: [String]) throws {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeID)), recognizer.isAvailable else {
            throw ListenError.recognizerUnavailable(localeID)
        }
        guard recognizer.supportsOnDeviceRecognition else {
            throw ListenError.onDeviceUnsupported(localeID)
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        // Short sentences give the recognizer little to go on, so tell it what to expect.
        request.contextualStrings = Array(hints.prefix(100))
        self.request = request

        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        // A Mac mini or a closed MacBook with no headset has no input; installing a
        // tap with a 0 Hz format would crash, so stop with a clear message instead.
        guard format.sampleRate > 0, format.channelCount > 0 else {
            self.request = nil
            throw ListenError.noMicrophone
        }
        self.engine = engine
        input.installTap(onBus: 0, bufferSize: 1024, format: format, block: NightListener.makeTapBlock(request))
        engine.prepare()
        do {
            try engine.start()
        } catch {
            throw ListenError.audio(error.localizedDescription)
        }

        let session = self.session
        engineObserver = Self.observeStop(of: engine) { [weak self] in
            self?.finish(ListenError.microphoneChanged, session: session)
        }
        self.recognizer = recognizer
        recognitionTask = recognizer.recognitionTask(
            with: request,
            resultHandler: NightListener.makeResultHandler { [weak self] text, isDone, problem in
                Task { @MainActor in
                    guard let self, self.isListening, self.session == session else { return }
                    if let text, !text.isEmpty { self.onTranscript?(text) }
                    if isDone { self.finish(problem, session: session) }
                }
            })
    }

    /// Plugging in or removing a headset makes macOS stop the engine. Without this,
    /// listening would go on in silence until it timed out.
    static func observeStop(of engine: AVAudioEngine, _ action: @escaping @MainActor () -> Void) -> NSObjectProtocol {
        NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { note in
            // The change can also arrive while the engine keeps running; that is fine.
            guard (note.object as? AVAudioEngine)?.isRunning != true else { return }
            MainActor.assumeIsolated { action() }
        }
    }

    // These two are built outside the main actor because the audio and speech
    // frameworks call them on their own threads.

    private nonisolated static func makeTapBlock(_ request: SFSpeechAudioBufferRecognitionRequest) -> AVAudioNodeTapBlock {
        { buffer, _ in request.append(buffer) }
    }

    private nonisolated static func makeResultHandler(
        _ deliver: @escaping @Sendable (String?, Bool, ListenError?) -> Void
    ) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        { result, error in
            deliver(result?.bestTranscription.formattedString, error != nil || (result?.isFinal ?? false),
                    error.flatMap(problem(from:)))
        }
    }

    /// Nil for "heard nothing", which is an ordinary ending and not a fault.
    nonisolated static func problem(from error: Error) -> ListenError? {
        let error = error as NSError
        // Speech has no public constants for these: 1110 no speech, 203 empty result.
        if error.domain == "kAFAssistantErrorDomain", [1110, 203].contains(error.code) { return nil }
        return .recognition(error.localizedDescription)
    }

    private nonisolated static func requestSpeechAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }
}
