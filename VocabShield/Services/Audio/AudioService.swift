import Foundation
import AVFoundation
import Speech
import Combine
import os
#if canImport(UIKit)
import UIKit
#endif

/// Giọng phát âm & phiên âm chuẩn ưu tiên (Anh - Mỹ / Anh - Anh)
public enum PronunciationAccent: String, CaseIterable, Codable, Sendable, Identifiable {
    case us = "us"
    case uk = "uk"

    public static let preferredAccentStorageKey = "preferredPronunciationAccent"

    public var id: String { rawValue }

    public var localeCode: String {
        switch self {
        case .us: return "en-US"
        case .uk: return "en-GB"
        }
    }

    public var shortLabel: String {
        switch self {
        case .us: return "US"
        case .uk: return "UK"
        }
    }

    public var voiceOverName: String {
        switch self {
        case .us: return "Anh - Mỹ"
        case .uk: return "Anh - Anh"
        }
    }

    public static var currentPreferred: PronunciationAccent {
        get {
            let raw = UserDefaults.standard.string(forKey: preferredAccentStorageKey) ?? PronunciationAccent.us.rawValue
            return PronunciationAccent(rawValue: raw) ?? .us
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: preferredAccentStorageKey)
        }
    }
}

/// Phân biệt audio của từ đơn lẻ, cụm từ hay cả câu ví dụ
public enum AudioPlaybackKind: String, Codable, Sendable {
    case word = "word"
    case phrase = "phrase"
    case sentence = "sentence"

    public var localizedLabel: String {
        switch self {
        case .word: return "Từ đơn"
        case .phrase: return "Cụm từ"
        case .sentence: return "Cả câu"
        }
    }

    public static func inferred(for text: String) -> AudioPlaybackKind {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let wordCount = trimmed.split(whereSeparator: { $0.isWhitespace }).count
        if trimmed.contains(".") || trimmed.contains("?") || trimmed.contains("!") || wordCount >= 6 {
            return .sentence
        }
        if wordCount > 1 {
            return .phrase
        }
        return .word
    }
}

/// Phản hồi minh bạch về giọng đọc thực tế (nhận biết fallback giọng dự phòng hoặc lỗi thiếu audio)
public struct AudioPlaybackFeedback: Equatable, Sendable {
    public let requestedAccent: PronunciationAccent
    public let actualAccent: PronunciationAccent
    public let isFallbackAccent: Bool
    public let fallbackNotice: String?
    public let kind: AudioPlaybackKind
    public let errorMessage: String?
    public let succeeded: Bool

    public init(
        requestedAccent: PronunciationAccent,
        actualAccent: PronunciationAccent,
        isFallbackAccent: Bool,
        fallbackNotice: String?,
        kind: AudioPlaybackKind,
        errorMessage: String? = nil,
        succeeded: Bool = true
    ) {
        self.requestedAccent = requestedAccent
        self.actualAccent = actualAccent
        self.isFallbackAccent = isFallbackAccent
        self.fallbackNotice = fallbackNotice
        self.kind = kind
        self.errorMessage = errorMessage
        self.succeeded = succeeded
    }
}

@MainActor
public protocol AudioPlaying: Sendable {
    func speak(text: String, language: String)
    func stop()
    var isSpeaking: Bool { get }
}

/// Quan sát từng từ được nhận dạng kèm độ tự tin âm học từ SFSpeechRecognizer
public struct SpeechRecognizedSegment: Codable, Equatable, Sendable {
    public let substring: String
    public let confidence: Double
    public let timestamp: Double
    public let duration: Double

    public init(substring: String, confidence: Double, timestamp: Double = 0, duration: Double = 0) {
        self.substring = substring
        self.confidence = confidence
        self.timestamp = timestamp
        self.duration = duration
    }
}
public enum SpeechAuthorizationState: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied(reason: String)
}

/// Hiệu ứng âm thanh phản hồi tức thì khi trả lời đúng/sai, hoàn thành bài học hoặc chạm nút tương tác
public enum SoundEffectType: String, CaseIterable, Sendable {
    case correct
    case incorrect
    case lessonComplete
    case uiTap
    case uiSelect
    case stepAdvance
    case bubblePop
    case mascotCheer

    /// Tên file WAV đóng gói trong Bundle của ứng dụng (không kèm phần mở rộng `.wav`)
    public var bundledResourceName: String? {
        switch self {
        case .correct:
            return "quiz_correct"
        case .incorrect:
            return "quiz_incorrect"
        case .lessonComplete, .uiTap, .uiSelect, .stepAdvance, .bubblePop, .mascotCheer:
            return nil
        }
    }
}

/// 6 mức tốc độ phát âm chuẩn cho trình phát luyện nghe & học từ mới (`0,5× – 2×`).
public enum AudioPlaybackSpeed: Float, CaseIterable, Codable, Sendable, Identifiable {
    case x0_5 = 0.5
    case x0_75 = 0.75
    case x1_0 = 1.0
    case x1_25 = 1.25
    case x1_5 = 1.5
    case x2_0 = 2.0

    public static let preferredSpeedStorageKey = "preferredAudioPlaybackSpeed"

    public var id: Float { rawValue }

    public var displayLabel: String {
        switch self {
        case .x0_5: return "0,5×"
        case .x0_75: return "0,75×"
        case .x1_0: return "1×"
        case .x1_25: return "1,25×"
        case .x1_5: return "1,5×"
        case .x2_0: return "2×"
        }
    }

    public var vietnameseTitle: String {
        switch self {
        case .x0_5: return "Rất chậm"
        case .x0_75: return "Chậm"
        case .x1_0: return "Bình thường"
        case .x1_25: return "Nhanh"
        case .x1_5: return "Nhanh hơn"
        case .x2_0: return "Rất nhanh"
        }
    }

    public var compactMenuTriggerTitle: String {
        "Tốc độ: \(displayLabel)"
    }

    public var menuOptionTitle: String {
        "\(displayLabel) — \(vietnameseTitle)"
    }

    public var badgeSummary: String {
        "\(displayLabel) · \(vietnameseTitle)"
    }

    public var voiceOverLabel: String {
        "Tốc độ \(displayLabel), \(vietnameseTitle)"
    }

    public static func nearest(to multiplier: Float) -> AudioPlaybackSpeed {
        let clamped = max(0.5, min(2.0, multiplier))
        return allCases.min(by: { abs($0.rawValue - clamped) < abs($1.rawValue - clamped) }) ?? .x1_0
    }
}

/// Trạng thái của quy trình thu âm phát âm IPA.
public enum PronunciationRecordingState: Equatable, Sendable {
    case idle
    case requestingPermission
    case permissionDenied(String)
    case ready
    case recording
    case processingSpeech
    case recordedReady
    case error(String)

    public var isRecording: Bool {
        if case .recording = self { return true }
        return false
    }

    public var hasRecordedAudio: Bool {
        if case .recordedReady = self { return true }
        return false
    }

    public var isPermissionDenied: Bool {
        if case .permissionDenied = self { return true }
        return false
    }

    public var failureMessage: String? {
        switch self {
        case .permissionDenied(let msg), .error(let msg):
            return msg
        default:
            return nil
        }
    }
}

public enum ComparisonPlaybackStep: String, Equatable, Sendable {
    case sample
    case user
}

public struct VoiceAcousticMetrics: Codable, Equatable, Sendable {
    public let rmsDB: Double
    public let peakDB: Double
    public let voicedDurationSeconds: Double
    public let speechFrameRatio: Double
    public let trailingConsonantEnergyRatio: Double
    public let isTooQuiet: Bool
    public let isClipped: Bool

    public init(
        rmsDB: Double,
        peakDB: Double,
        voicedDurationSeconds: Double,
        speechFrameRatio: Double,
        trailingConsonantEnergyRatio: Double,
        isTooQuiet: Bool,
        isClipped: Bool
    ) {
        self.rmsDB = rmsDB
        self.peakDB = peakDB
        self.voicedDurationSeconds = voicedDurationSeconds
        self.speechFrameRatio = speechFrameRatio
        self.trailingConsonantEnergyRatio = trailingConsonantEnergyRatio
        self.isTooQuiet = isTooQuiet
        self.isClipped = isClipped
    }
}

public struct MicPipelineDiagnosticReport: Codable, Equatable, Sendable {
    public let sessionCategory: String
    public let sessionMode: String
    public let isInputAvailable: Bool
    public let availableInputPorts: [String]
    public let hardwareSampleRate: Double
    public let hardwareChannelCount: UInt32
    public let micPermissionStatus: String
    public let speechPermissionStatus: String
    public let capturedFrames: Int64
    public let wavFileBytes: Int64
    public let succeeded: Bool
    public let note: String
}

/// Mốc thời gian liên tục cho từng từ trong clip đã tổng hợp.
public struct WordTimingSegment: Equatable, Sendable {
    public let range: NSRange
    public let startTime: Double
    public let endTime: Double

    public init(range: NSRange, startTime: Double, endTime: Double) {
        self.range = range
        self.startTime = startTime
        self.endTime = endTime
    }
}

/// Clip PCM/WAV đã tổng hợp phục vụ phát qua `AVAudioPlayer` với tua mượt từng mili-giây và đổi tốc độ tức thì.
public struct RenderedSpeechClip: Sendable {
    public let cacheKey: String
    public let fullText: String
    public let wavData: Data
    public let durationSeconds: Double
    public let wordSegments: [WordTimingSegment]

    public init(
        cacheKey: String,
        fullText: String,
        wavData: Data,
        durationSeconds: Double,
        wordSegments: [WordTimingSegment]
    ) {
        self.cacheKey = cacheKey
        self.fullText = fullText
        self.wavData = wavData
        self.durationSeconds = durationSeconds
        self.wordSegments = wordSegments
    }
}

/// Mô hình timeline tách biệt 60fps giúp thanh tua và đồng hồ mượt mà mà không buộc cả màn hình re-render.
@MainActor
public final class AudioTimelineModel: ObservableObject {
    @Published public var progress: Double = 0
    @Published public var elapsedSeconds: Double = 0
    @Published public var totalSeconds: Double = 0
    @Published public var isScrubbing: Bool = false
    @Published public var isPaused: Bool = false

    public init() {}
}

private final class SpeechPCMBufferCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var samples: [Int16] = []
    private var sampleRate: Double = 22_050
    private var finished = false

    func append(buffer: AVAudioPCMBuffer) {
        lock.lock()
        defer { lock.unlock() }
        guard !finished else { return }
        if buffer.format.sampleRate > 0 {
            sampleRate = buffer.format.sampleRate
        }
        let frames = Int(buffer.frameLength)
        guard frames > 0 else { return }

        if let floatChannels = buffer.floatChannelData {
            let ptr = floatChannels[0]
            samples.reserveCapacity(samples.count + frames)
            for idx in 0..<frames {
                let clamped = max(-0.98, min(0.98, ptr[idx]))
                samples.append(Int16((clamped * 32767.0).rounded()))
            }
        } else if let int16Channels = buffer.int16ChannelData {
            let ptr = int16Channels[0]
            samples.append(contentsOf: UnsafeBufferPointer(start: ptr, count: frames))
        } else if let int32Channels = buffer.int32ChannelData {
            let ptr = int32Channels[0]
            samples.reserveCapacity(samples.count + frames)
            for idx in 0..<frames {
                let scaled = Int16(max(-32767, min(32767, Int(ptr[idx] >> 16))))
                samples.append(scaled)
            }
        }
    }

    func finish() -> (samples: [Int16], sampleRate: Double)? {
        lock.lock()
        defer { lock.unlock() }
        if finished { return nil }
        finished = true
        return (samples, sampleRate)
    }
}

@MainActor
public final class AudioService: NSObject, AudioPlaying, ObservableObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    private enum AudioSessionMode {
        case unset
        case playbackMix
        case playbackSpeech
        case playAndRecord
    }

    public static let shared = AudioService()
    public static let soundEffectsStorageKey = "soundEffectsEnabled"
    public static let autoSpeakNewWordStorageKey = "autoSpeakNewWord"

    public let timeline = AudioTimelineModel()

    private let synthesizer = AVSpeechSynthesizer()
    @Published public private(set) var isSpeaking: Bool = false
    @Published public private(set) var isPaused: Bool = false
    @Published public private(set) var lastPlaybackFeedback: AudioPlaybackFeedback?
    @Published public private(set) var lastPlayedSoundEffect: SoundEffectType?
    @Published public private(set) var activePlaybackFullText: String = ""
    @Published public private(set) var activeSpokenRange: NSRange? = nil
    @Published public private(set) var hasVerifiedWordTiming: Bool = false
    @Published public private(set) var playbackElapsedSeconds: Double = 0
    @Published public private(set) var playbackTotalSeconds: Double = 0
    @Published public private(set) var activeSpeechRateMultiplier: Float = 1.0
    @Published public var playbackSpeed: AudioPlaybackSpeed = .x1_0

    /// Cờ hỗ trợ kiểm thử trạng thái đang đọc từ/câu hỏi để xác minh hiệu ứng không cắt ngang hoặc phát đè
    public var isSimulatingSpeechPlayback: Bool = false

    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.vocabshield.app",
        category: "AudioPipeline"
    )

    private var soundEffectPlayer: AVAudioPlayer?
    private var speechAudioPlayer: AVAudioPlayer?
    private var userVoicePlayer: AVAudioPlayer?
    private var effectPlayers: [SoundEffectType: AVAudioPlayer] = [:]
    private var cachedSoundData: [SoundEffectType: Data] = [:]
    private var onboardingAmbientPlayer: AVAudioPlayer?
    private var cachedOnboardingAmbientData: Data?
    private var audioSessionMode: AudioSessionMode = .unset

    private var renderedClipCache: [String: RenderedSpeechClip] = [:]
    private var renderedClipLRUKeys: [String] = []
    private var prewarmTasks: [String: Task<RenderedSpeechClip?, Never>] = [:]
    private var activeRenderedClip: RenderedSpeechClip? = nil
    private var playbackTickTimer: Timer? = nil
    private var fallbackSimulationStartDate: Date? = nil
    private var fallbackSimulationBaseElapsed: Double = 0

    private var playbackCharOffset: Int = 0
    private var lastPlaybackAccent: PronunciationAccent = .us
    private var lastPlaybackKind: AudioPlaybackKind = .word
    private var lastPlaybackStrict: Bool = false
    private var lastPlaybackVerifiedIPA: String? = nil

    // MARK: - Speech Recognition (Stage 3 — Speaking & Phoneme Pronunciation Evaluator)
    private let speechRecognizerUS = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let speechRecognizerUK = SFSpeechRecognizer(locale: Locale(identifier: "en-GB"))
    private var audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var activeRecordingSessionID = UUID()
    private var speechFinalizationTask: Task<Void, Never>?
    private var activeUtteranceID: ObjectIdentifier?
    private var tapCapture: WAVTapCapture?
    private var comparisonPlaybackTask: Task<Void, Never>?
    private var audioNotificationObservers: [NSObjectProtocol] = []

    nonisolated public static func isValidRecordingFormat(sampleRate: Double, channelCount: UInt32) -> Bool {
        sampleRate > 0 && sampleRate.isFinite && channelCount > 0
    }

    public static var temporaryUserRecordingURL: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("scrollingo_user_voice_preview.wav")
    }

    @Published public private(set) var isRecordingSpeech: Bool = false
    @Published public private(set) var recordingState: PronunciationRecordingState = .idle
    @Published public private(set) var lastVoiceAcousticMetrics: VoiceAcousticMetrics?
    @Published public private(set) var isLoopingPlayback: Bool = false
    @Published public private(set) var isPlayingUserRecording: Bool = false
    @Published public private(set) var hasUserRecordedAudio: Bool = false
    @Published public private(set) var userRecordingDurationSeconds: Double = 0
    @Published public private(set) var activeComparisonStep: ComparisonPlaybackStep? = nil
    @Published public var userPlaybackErrorMessage: String? = nil
    @Published public var recognizedTranscript: String = ""
    @Published public var recognizedSegments: [SpeechRecognizedSegment] = []
    @Published public var alternativeTranscripts: [String] = []
    @Published public var speechErrorMessage: String?
    @Published public private(set) var speechAuthState: SpeechAuthorizationState = .notDetermined

    public override init() {
        super.init()
        synthesizer.delegate = self
        if let saved = UserDefaults.standard.object(forKey: AudioPlaybackSpeed.preferredSpeedStorageKey) as? Double, saved > 0 {
            let speed = AudioPlaybackSpeed.nearest(to: Float(saved))
            playbackSpeed = speed
            activeSpeechRateMultiplier = speed.rawValue
        }
        refreshSpeechAuthorizationState()
        installAudioSessionLifecycleObservers()
    }

    /// Tìm giọng đọc phù hợp với giọng yêu cầu (`en-US` / `en-GB`), có thông báo rõ nếu phải dùng giọng dự phòng hoặc không có giọng tiếng Anh.
    public static func resolveVoice(
        for requested: PronunciationAccent,
        availableLanguageCodes: [String]? = nil
    ) -> (languageCode: String, actualAccent: PronunciationAccent, isFallback: Bool)? {
        let codes = availableLanguageCodes ?? AVSpeechSynthesisVoice.speechVoices().map(\.language)
        let normalizedCodes = codes.map { ($0, $0.lowercased()) }

        let targetPrefix = requested.localeCode.lowercased()
        if let exact = normalizedCodes.first(where: { $0.1 == targetPrefix || $0.1.hasPrefix(targetPrefix + "-") }) {
            return (exact.0, requested, false)
        }

        let alternate: PronunciationAccent = (requested == .uk) ? .us : .uk
        let altPrefix = alternate.localeCode.lowercased()
        if let altMatch = normalizedCodes.first(where: { $0.1 == altPrefix || $0.1.hasPrefix(altPrefix + "-") }) {
            return (altMatch.0, alternate, true)
        }

        if let anyEnglish = normalizedCodes.first(where: { $0.1.hasPrefix("en") }) {
            let inferred: PronunciationAccent = anyEnglish.1.contains("gb") ? .uk : .us
            return (anyEnglish.0, inferred, true)
        }
        return nil
    }

    /// Kiểm tra giọng đọc nghiêm ngặt cho từng biến thể (`en-US` cho US, `en-GB` cho UK).
    /// Tuyệt đối KHÔNG giả lập bằng giọng của biến thể kia khi biến thể được yêu cầu không khả dụng (§4).
    nonisolated public static func resolveStrictVoice(
        for requested: PronunciationAccent,
        availableLanguageCodes: [String]? = nil
    ) -> (languageCode: String, actualAccent: PronunciationAccent)? {
        let codes = availableLanguageCodes ?? AVSpeechSynthesisVoice.speechVoices().map(\.language)
        let targetPrefix = requested.localeCode.lowercased()
        if let exact = codes.first(where: {
            let low = $0.lowercased()
            return low == targetPrefix || low.hasPrefix(targetPrefix + "-") || low.hasPrefix(targetPrefix + "_")
        }) {
            return (exact, requested)
        }
        return nil
    }

    nonisolated public static func isStrictVariantVoiceAvailable(
        _ accent: PronunciationAccent,
        availableLanguageCodes: [String]? = nil
    ) -> Bool {
        resolveStrictVoice(for: accent, availableLanguageCodes: availableLanguageCodes) != nil
    }

    /// Phát âm đúng biến thể US hoặc UK đã gắn nhãn, đính kèm IPA đã xác minh cho từ đơn để phân biệt heteronym (§4).
    /// Nếu thiết bị không có giọng đúng biến thể yêu cầu, từ chối phát nhầm giọng kia và trả về trạng thái không khả dụng rõ ràng.
    @discardableResult
    public func speakStrictVariant(
        text: String,
        verifiedIPA: String? = nil,
        accent: PronunciationAccent,
        kind: AudioPlaybackKind? = nil,
        speechRateMultiplier: Float = 1.0,
        availableLanguageCodes: [String]? = nil
    ) -> AudioPlaybackFeedback {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedKind = kind ?? AudioPlaybackKind.inferred(for: trimmed)
        guard !trimmed.isEmpty else {
            let emptyFeedback = AudioPlaybackFeedback(
                requestedAccent: accent,
                actualAccent: accent,
                isFallbackAccent: false,
                fallbackNotice: nil,
                kind: resolvedKind,
                errorMessage: "Không có nội dung để phát âm.",
                succeeded: false
            )
            lastPlaybackFeedback = emptyFeedback
            return emptyFeedback
        }

        guard let strictResolution = Self.resolveStrictVoice(for: accent, availableLanguageCodes: availableLanguageCodes) else {
            let unavailableMsg = accent == .uk
                ? "Chưa có giọng đọc Anh–Anh (UK) khả dụng trên thiết bị này."
                : "Chưa có giọng đọc Anh–Mỹ (US) khả dụng trên thiết bị này."
            let unavailableFeedback = AudioPlaybackFeedback(
                requestedAccent: accent,
                actualAccent: accent,
                isFallbackAccent: false,
                fallbackNotice: nil,
                kind: resolvedKind,
                errorMessage: unavailableMsg,
                succeeded: false
            )
            lastPlaybackFeedback = unavailableFeedback
            isSpeaking = false
            return unavailableFeedback
        }

        guard let synthVoice = AVSpeechSynthesisVoice(language: strictResolution.languageCode)
            ?? AVSpeechSynthesisVoice(language: accent.localeCode) else {
            let errFeedback = AudioPlaybackFeedback(
                requestedAccent: accent,
                actualAccent: accent,
                isFallbackAccent: false,
                fallbackNotice: nil,
                kind: resolvedKind,
                errorMessage: accent == .uk
                    ? "Chưa có giọng đọc Anh–Anh (UK) khả dụng trên thiết bị này."
                    : "Chưa có giọng đọc Anh–Mỹ (US) khả dụng trên thiết bị này.",
                succeeded: false
            )
            lastPlaybackFeedback = errFeedback
            isSpeaking = false
            return errFeedback
        }

        if isRecordingSpeech {
            stopRecordingSpeech()
        }
        stopOnboardingAmbientLoop()
        stopUserRecordingPlaybackInternal(cancelComparison: true)

        if soundEffectPlayer?.isPlaying == true {
            soundEffectPlayer?.stop()
        }
        soundEffectPlayer = nil

        activeUtteranceID = nil
        stopPlaybackTickTimer()
        speechAudioPlayer?.stop()
        speechAudioPlayer = nil
        activeRenderedClip = nil
        isPaused = false
        timeline.isPaused = false
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        configureSpeechPlaybackSession()

        let utterance: AVSpeechUtterance
        if resolvedKind == .word,
           !trimmed.contains(" "),
           let rawIPA = verifiedIPA {
            let bareIPA = IPAFormatter.preserveSourceIPA(rawIPA, includeSlashes: false)
            if !bareIPA.isEmpty && !bareIPA.contains(" ") {
                let attributed = NSAttributedString(
                    string: trimmed,
                    attributes: [NSAttributedString.Key(rawValue: AVSpeechSynthesisIPANotationAttribute): bareIPA]
                )
                utterance = AVSpeechUtterance(attributedString: attributed)
            } else {
                utterance = AVSpeechUtterance(string: trimmed)
            }
        } else {
            utterance = AVSpeechUtterance(string: trimmed)
        }

        utterance.voice = synthVoice
        if resolvedKind == .word { utterance.preUtteranceDelay = 0.04 }
        let clampedMultiplier = max(0.5, min(2.0, speechRateMultiplier))
        utterance.rate = Self.avSpeechRate(forMultiplier: clampedMultiplier)
        utterance.pitchMultiplier = 1.0

        preparePlaybackTracking(
            fullText: trimmed,
            charOffset: 0,
            accent: accent,
            kind: resolvedKind,
            strict: true,
            verifiedIPA: verifiedIPA,
            rateMultiplier: clampedMultiplier
        )

        let feedback = AudioPlaybackFeedback(
            requestedAccent: accent,
            actualAccent: strictResolution.actualAccent,
            isFallbackAccent: false,
            fallbackNotice: nil,
            kind: resolvedKind,
            errorMessage: nil,
            succeeded: true
        )
        lastPlaybackFeedback = feedback
        activeUtteranceID = ObjectIdentifier(utterance)
        isSpeaking = true
        synthesizer.speak(utterance)
        return feedback
    }

    public func speak(text: String, language: String = "en-US") {
        let requested: PronunciationAccent
        if language.lowercased().hasPrefix("en-gb") {
            requested = .uk
        } else if language.lowercased().hasPrefix("en-us") {
            requested = PronunciationAccent.currentPreferred
        } else {
            requested = PronunciationAccent.currentPreferred
        }
        _ = speak(text: text, accent: requested, kind: nil)
    }

    @discardableResult
    public func speak(
        text: String,
        accent: PronunciationAccent,
        kind: AudioPlaybackKind? = nil,
        speechRateMultiplier: Float = 1.0
    ) -> AudioPlaybackFeedback {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedKind = kind ?? AudioPlaybackKind.inferred(for: trimmed)
        guard !trimmed.isEmpty else {
            let emptyFeedback = AudioPlaybackFeedback(
                requestedAccent: accent,
                actualAccent: accent,
                isFallbackAccent: false,
                fallbackNotice: nil,
                kind: resolvedKind,
                errorMessage: "Không có nội dung để phát âm.",
                succeeded: false
            )
            lastPlaybackFeedback = emptyFeedback
            return emptyFeedback
        }

        if isRecordingSpeech {
            stopRecordingSpeech()
        }
        stopOnboardingAmbientLoop()
        stopUserRecordingPlaybackInternal(cancelComparison: true)

        if soundEffectPlayer?.isPlaying == true {
            soundEffectPlayer?.stop()
        }
        soundEffectPlayer = nil

        activeUtteranceID = nil
        stopPlaybackTickTimer()
        speechAudioPlayer?.stop()
        speechAudioPlayer = nil
        activeRenderedClip = nil
        isPaused = false
        timeline.isPaused = false
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        guard let voiceResolution = Self.resolveVoice(for: accent),
              let synthVoice = AVSpeechSynthesisVoice(language: voiceResolution.languageCode)
                ?? AVSpeechSynthesisVoice(language: accent.localeCode)
                ?? AVSpeechSynthesisVoice(language: "en-US") else {
            let errFeedback = AudioPlaybackFeedback(
                requestedAccent: accent,
                actualAccent: accent,
                isFallbackAccent: false,
                fallbackNotice: nil,
                kind: resolvedKind,
                errorMessage: "Không tìm thấy giọng đọc tiếng Anh trên thiết bị.",
                succeeded: false
            )
            lastPlaybackFeedback = errFeedback
            isSpeaking = false
            return errFeedback
        }

        configureSpeechPlaybackSession()

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = synthVoice
        if resolvedKind == .word { utterance.preUtteranceDelay = 0.04 }
        let clampedMultiplier = max(0.5, min(2.0, speechRateMultiplier))
        utterance.rate = Self.avSpeechRate(forMultiplier: clampedMultiplier) // slightly clearer for learners
        utterance.pitchMultiplier = 1.0

        preparePlaybackTracking(
            fullText: trimmed,
            charOffset: 0,
            accent: voiceResolution.actualAccent,
            kind: resolvedKind,
            strict: false,
            verifiedIPA: nil,
            rateMultiplier: clampedMultiplier
        )

        let notice: String? = voiceResolution.isFallback
            ? "Đang phát giọng \(voiceResolution.actualAccent.shortLabel) (dự phòng)"
            : nil
        let feedback = AudioPlaybackFeedback(
            requestedAccent: accent,
            actualAccent: voiceResolution.actualAccent,
            isFallbackAccent: voiceResolution.isFallback,
            fallbackNotice: notice,
            kind: resolvedKind,
            errorMessage: nil,
            succeeded: true
        )
        lastPlaybackFeedback = feedback
        activeUtteranceID = ObjectIdentifier(utterance)
        isSpeaking = true
        synthesizer.speak(utterance)
        return feedback
    }

    public func stop() {
        activeUtteranceID = nil
        stopPlaybackTickTimer()
        if isRecordingSpeech {
            stopRecordingSpeech()
        }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        speechAudioPlayer?.stop()
        speechAudioPlayer = nil
        if soundEffectPlayer?.isPlaying == true {
            soundEffectPlayer?.stop()
        }
        soundEffectPlayer = nil
        stopUserRecordingPlaybackInternal(cancelComparison: true)
        isSpeaking = false
        isPaused = false
        activeSpokenRange = nil
        playbackElapsedSeconds = 0
        timeline.isPaused = false
        timeline.isScrubbing = false
        timeline.elapsedSeconds = 0
        timeline.progress = 0
        fallbackSimulationStartDate = nil
        fallbackSimulationBaseElapsed = 0
        if audioSessionMode == .playbackSpeech && onboardingAmbientPlayer?.isPlaying != true {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            audioSessionMode = .unset
        }
    }

    public func toggleLoopingPlayback() {
        isLoopingPlayback.toggle()
        Self.logger.info("Loop playback toggled: \(self.isLoopingPlayback)")
    }

    public func setLoopingPlayback(_ enabled: Bool) {
        isLoopingPlayback = enabled
    }

    public func restartActivePlayback() {
        guard !activePlaybackFullText.isEmpty else { return }
        stopUserRecordingPlaybackInternal(cancelComparison: true)
        if !isSpeaking && !isPaused {
            _ = toggleSeekablePlayPause(
                text: activePlaybackFullText,
                accent: lastPlaybackAccent,
                kind: lastPlaybackKind,
                rateMultiplier: activeSpeechRateMultiplier
            )
            seekActivePlayback(toProgress: 0.0)
        } else {
            seekActivePlayback(toProgress: 0.0)
        }
    }

    // MARK: - V57.0 / V60.0 Smooth Sample-Accurate Seekable Playback & 6 Speeds

    nonisolated public static func avSpeechRate(forMultiplier multiplier: Float) -> Float {
        let clamped = max(0.5, min(2.0, multiplier))
        let base = AVSpeechUtteranceDefaultSpeechRate * 0.9
        return min(AVSpeechUtteranceMaximumSpeechRate, max(AVSpeechUtteranceMinimumSpeechRate, base * clamped))
    }

    nonisolated public static func formatPlaybackClock(_ seconds: Double) -> String {
        let clamped = max(0, Int(seconds.rounded(.down)))
        let mins = clamped / 60
        let secs = clamped % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    nonisolated public static func estimateDurationSeconds(for text: String, rateMultiplier: Float) -> Double {
        let words = max(1, text.split(whereSeparator: { $0.isWhitespace }).count)
        let chars = max(1, text.count)
        let effectiveRate = max(0.5, min(2.0, Double(rateMultiplier)))
        let wordBased = (Double(words) / 2.35) / effectiveRate
        let charBased = (Double(chars) / 13.0) / effectiveRate
        return max(1.0, max(wordBased, charBased))
    }

    private func clipCacheKey(text: String, accent: PronunciationAccent) -> String {
        "\(accent.rawValue)|\(text.trimmingCharacters(in: .whitespacesAndNewlines))"
    }

    private func cachedRenderedClip(for text: String, accent: PronunciationAccent) -> RenderedSpeechClip? {
        let key = clipCacheKey(text: text, accent: accent)
        if let hit = renderedClipCache[key] {
            return hit
        }
        return renderedClipCache.values.first { $0.fullText == text.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    private func storeRenderedClip(_ clip: RenderedSpeechClip) {
        renderedClipCache[clip.cacheKey] = clip
        renderedClipLRUKeys.removeAll { $0 == clip.cacheKey }
        renderedClipLRUKeys.append(clip.cacheKey)
        if renderedClipLRUKeys.count > 24 {
            let oldest = renderedClipLRUKeys.removeFirst()
            renderedClipCache.removeValue(forKey: oldest)
        }
    }

    /// Tạo sẵn clip WAV tổng hợp cho kiểm thử tất định tua mượt mili-giây & 6 tốc độ.
    nonisolated public static func makeSyntheticSpeechClip(text: String, durationSeconds: Double = 4.0) -> RenderedSpeechClip {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let sampleRate = 22_050
        let totalSamples = max(sampleRate / 2, Int((max(0.5, durationSeconds) * Double(sampleRate)).rounded()))
        var pcm = [Int16](repeating: 0, count: totalSamples)
        let twoPi = 2.0 * Double.pi
        for idx in 0..<totalSamples {
            let t = Double(idx) / Double(sampleRate)
            pcm[idx] = Int16(sin(twoPi * 220.0 * t) * 2400.0)
        }
        let wav = encodeInt16PCMToWAV(samples: pcm, sampleRate: sampleRate)
        let duration = Double(totalSamples) / Double(sampleRate)
        let segments = buildWordTimingSegments(for: trimmed, samples: pcm, sampleRate: sampleRate, durationSeconds: duration)
        return RenderedSpeechClip(
            cacheKey: "us|\(trimmed)",
            fullText: trimmed,
            wavData: wav,
            durationSeconds: duration,
            wordSegments: segments
        )
    }

    /// Cài đặt clip đã tổng hợp vào cache để test đồng bộ không cần đợi `AVSpeechSynthesizer.write`.
    public func installRenderedClipForTesting(_ clip: RenderedSpeechClip, accent: PronunciationAccent = .us) {
        let keyedClip = RenderedSpeechClip(
            cacheKey: clipCacheKey(text: clip.fullText, accent: accent),
            fullText: clip.fullText,
            wavData: clip.wavData,
            durationSeconds: clip.durationSeconds,
            wordSegments: clip.wordSegments
        )
        storeRenderedClip(keyedClip)
        activeRenderedClip = keyedClip
        lastPlaybackAccent = accent
        activePlaybackFullText = keyedClip.fullText
        playbackTotalSeconds = keyedClip.durationSeconds / max(0.5, min(2.0, Double(activeSpeechRateMultiplier)))
        playbackElapsedSeconds = 0
        timeline.totalSeconds = playbackTotalSeconds
        timeline.elapsedSeconds = 0
        timeline.progress = 0
        timeline.isPaused = false
        isPaused = false
        hasVerifiedWordTiming = !keyedClip.wordSegments.isEmpty
    }

    /// Nạp sẵn clip âm thanh cho trình phát tua mượt để bấm Play hoặc kéo tua phản hồi tức thì `0ms`.
    public func prewarmSeekableAudio(
        text: String,
        accent: PronunciationAccent,
        kind: AudioPlaybackKind? = nil
    ) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let key = clipCacheKey(text: trimmed, accent: accent)
        if let existing = renderedClipCache[key] {
            if activePlaybackFullText == trimmed && !isSpeaking && !isPaused {
                activeRenderedClip = existing
                let effectiveTotal = existing.durationSeconds / max(0.5, min(2.0, Double(activeSpeechRateMultiplier)))
                playbackTotalSeconds = effectiveTotal
                timeline.totalSeconds = effectiveTotal
                hasVerifiedWordTiming = !existing.wordSegments.isEmpty
            }
            return
        }
        guard prewarmTasks[key] == nil else { return }

        let task = Task<RenderedSpeechClip?, Never> { [weak self] in
            guard let self else { return nil }
            let clip = await self.synthesizeClipIfPossible(text: trimmed, accent: accent)
            if !Task.isCancelled, let clip {
                self.storeRenderedClip(clip)
                if self.activePlaybackFullText == trimmed && !self.isSpeaking {
                    self.activeRenderedClip = clip
                    let effectiveTotal = clip.durationSeconds / max(0.5, min(2.0, Double(self.activeSpeechRateMultiplier)))
                    self.playbackTotalSeconds = effectiveTotal
                    self.timeline.totalSeconds = effectiveTotal
                    self.hasVerifiedWordTiming = !clip.wordSegments.isEmpty
                }
            }
            self.prewarmTasks.removeValue(forKey: key)
            return clip
        }
        prewarmTasks[key] = task
    }

    private func synthesizeClipIfPossible(text: String, accent: PronunciationAccent) async -> RenderedSpeechClip? {
        let voiceCode = Self.resolveVoice(for: accent)?.languageCode ?? accent.localeCode
        guard let synthVoice = AVSpeechSynthesisVoice(language: voiceCode)
                ?? AVSpeechSynthesisVoice(language: "en-US") else {
            return nil
        }

        let collector = SpeechPCMBufferCollector()
        let key = clipCacheKey(text: text, accent: accent)

        return await withCheckedContinuation { continuation in
            let localSynth = AVSpeechSynthesizer()
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = synthVoice
            utterance.rate = Self.avSpeechRate(forMultiplier: 1.0)
            utterance.pitchMultiplier = 1.0

            let finalize: @Sendable () -> Void = {
                guard let result = collector.finish() else { return }
                let (samples, sr) = result
                guard !samples.isEmpty, sr > 0 else {
                    continuation.resume(returning: nil)
                    return
                }
                let wav = Self.encodeInt16PCMToWAV(samples: samples, sampleRate: Int(sr.rounded()))
                let duration = Double(samples.count) / sr
                let segments = Self.buildWordTimingSegments(for: text, samples: samples, sampleRate: Int(sr.rounded()), durationSeconds: duration)
                continuation.resume(returning: RenderedSpeechClip(
                    cacheKey: key,
                    fullText: text,
                    wavData: wav,
                    durationSeconds: duration,
                    wordSegments: segments
                ))
            }

            localSynth.write(utterance) { buffer in
                withExtendedLifetime(localSynth) {
                    if let pcmBuffer = buffer as? AVAudioPCMBuffer, pcmBuffer.frameLength > 0 {
                        collector.append(buffer: pcmBuffer)
                    } else {
                        finalize()
                    }
                }
            }

            Task.detached(priority: .utility) {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                finalize()
            }
        }
    }

    nonisolated private static func encodeInt16PCMToWAV(samples: [Int16], sampleRate: Int) -> Data {
        let dataSize = UInt32(samples.count * MemoryLayout<Int16>.size)
        let chunkSize = UInt32(36) + dataSize
        var wav = Data(capacity: 44 + Int(dataSize))
        wav.append(contentsOf: "RIFF".utf8)
        var le32 = chunkSize.littleEndian
        withUnsafeBytes(of: &le32) { wav.append(contentsOf: $0) }
        wav.append(contentsOf: "WAVEfmt ".utf8)
        var fmtSize = UInt32(16).littleEndian
        withUnsafeBytes(of: &fmtSize) { wav.append(contentsOf: $0) }
        for val16 in [UInt16(1), UInt16(1)] {
            var le16 = val16.littleEndian
            withUnsafeBytes(of: &le16) { wav.append(contentsOf: $0) }
        }
        var sr32 = UInt32(sampleRate).littleEndian
        withUnsafeBytes(of: &sr32) { wav.append(contentsOf: $0) }
        var byteRate32 = UInt32(sampleRate * 2).littleEndian
        withUnsafeBytes(of: &byteRate32) { wav.append(contentsOf: $0) }
        for val16 in [UInt16(2), UInt16(16)] {
            var le16 = val16.littleEndian
            withUnsafeBytes(of: &le16) { wav.append(contentsOf: $0) }
        }
        wav.append(contentsOf: "data".utf8)
        var dataSize32 = dataSize.littleEndian
        withUnsafeBytes(of: &dataSize32) { wav.append(contentsOf: $0) }
        samples.withUnsafeBufferPointer { buf in
            if let base = buf.baseAddress {
                wav.append(UnsafeBufferPointer(start: UnsafeRawPointer(base).assumingMemoryBound(to: UInt8.self), count: Int(dataSize)))
            }
        }
        return wav
    }

    nonisolated private static func buildWordTimingSegments(
        for text: String,
        samples: [Int16],
        sampleRate: Int,
        durationSeconds: Double
    ) -> [WordTimingSegment] {
        let nsText = text as NSString
        guard nsText.length > 0, durationSeconds > 0 else { return [] }

        // Tìm vùng bắt đầu/kết thúc có tiếng nói thực tế để sync chữ khớp giọng đọc
        let threshold: Int16 = 180
        let firstNonSilent = samples.firstIndex { abs($0) > threshold } ?? 0
        let lastNonSilent = samples.lastIndex { abs($0) > threshold } ?? max(0, samples.count - 1)
        let sr = Double(max(1, sampleRate))
        let voiceStart = max(0.0, Double(firstNonSilent) / sr)
        let voiceEnd = max(voiceStart + 0.1, min(durationSeconds, Double(lastNonSilent + 1) / sr))

        var ranges: [NSRange] = []
        var cursor = 0
        while cursor < nsText.length {
            while cursor < nsText.length,
                  let sc = UnicodeScalar(nsText.character(at: cursor)),
                  CharacterSet.whitespacesAndNewlines.contains(sc) {
                cursor += 1
            }
            if cursor >= nsText.length { break }
            let start = cursor
            while cursor < nsText.length,
                  let sc = UnicodeScalar(nsText.character(at: cursor)),
                  !CharacterSet.whitespacesAndNewlines.contains(sc) {
                cursor += 1
            }
            ranges.append(NSRange(location: start, length: cursor - start))
        }
        guard !ranges.isEmpty else { return [] }

        let weights: [Double] = ranges.map { range in
            let token = nsText.substring(with: range)
            let pauseBonus: Double = (token.hasSuffix(".") || token.hasSuffix("?") || token.hasSuffix("!")) ? 3.5 : (token.hasSuffix(",") ? 2.0 : 0.0)
            return Double(max(2, token.count)) + pauseBonus
        }
        let totalWeight = max(1.0, weights.reduce(0, +))
        let voiceSpan = voiceEnd - voiceStart
        var acc = 0.0
        return zip(ranges, weights).map { range, weight in
            let st = voiceStart + (acc / totalWeight) * voiceSpan
            acc += weight
            let en = voiceStart + (acc / totalWeight) * voiceSpan
            return WordTimingSegment(range: range, startTime: st, endTime: en)
        }
    }

    /// Cập nhật tốc độ phát âm (6 mức `0.5x – 2.0x`), áp dụng trực tiếp theo thời gian thực nếu đang phát clip.
    public func setPlaybackSpeed(_ speed: AudioPlaybackSpeed) {
        setPlaybackRateMultiplier(speed.rawValue)
    }

    public func setPlaybackRateMultiplier(_ multiplier: Float) {
        let clamped = max(0.5, min(2.0, multiplier))
        let nearest = AudioPlaybackSpeed.nearest(to: clamped)
        playbackSpeed = nearest
        activeSpeechRateMultiplier = clamped
        UserDefaults.standard.set(Double(nearest.rawValue), forKey: AudioPlaybackSpeed.preferredSpeedStorageKey)

        if let player = speechAudioPlayer {
            let currentRatio = player.duration > 0 ? min(1.0, max(0.0, player.currentTime / player.duration)) : timeline.progress
            player.enableRate = true
            player.rate = clamped
            let totalScaled = max(0.2, player.duration / Double(clamped))
            playbackTotalSeconds = totalScaled
            timeline.totalSeconds = totalScaled
            playbackElapsedSeconds = totalScaled * currentRatio
            if !timeline.isScrubbing {
                timeline.elapsedSeconds = playbackElapsedSeconds
                timeline.progress = currentRatio
            }
        } else if let clip = activeRenderedClip, !activePlaybackFullText.isEmpty {
            let currentRatio = playbackTotalSeconds > 0 ? min(1.0, max(0.0, playbackElapsedSeconds / playbackTotalSeconds)) : timeline.progress
            let totalScaled = max(0.2, clip.durationSeconds / Double(clamped))
            playbackTotalSeconds = totalScaled
            timeline.totalSeconds = totalScaled
            playbackElapsedSeconds = totalScaled * currentRatio
            if !timeline.isScrubbing {
                timeline.elapsedSeconds = playbackElapsedSeconds
                timeline.progress = currentRatio
            }
        } else if !activePlaybackFullText.isEmpty {
            let currentRatio = playbackTotalSeconds > 0 ? min(1.0, max(0.0, playbackElapsedSeconds / playbackTotalSeconds)) : timeline.progress
            let totalScaled = Self.estimateDurationSeconds(for: activePlaybackFullText, rateMultiplier: clamped)
            playbackTotalSeconds = totalScaled
            timeline.totalSeconds = totalScaled
            playbackElapsedSeconds = totalScaled * currentRatio
            if !timeline.isScrubbing {
                timeline.elapsedSeconds = playbackElapsedSeconds
                timeline.progress = currentRatio
            }
        }
    }

    /// Bật/tạm dừng/tiếp tục trình phát tua mượt tại đúng vị trí mili-giây hiện tại (không reset về `00:00` khi Pause).
    @discardableResult
    public func toggleSeekablePlayPause(
        text: String,
        accent: PronunciationAccent,
        kind: AudioPlaybackKind? = nil,
        rateMultiplier: Float? = nil
    ) -> AudioPlaybackFeedback {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedKind = kind ?? AudioPlaybackKind.inferred(for: trimmed)
        let effectiveRate = max(0.5, min(2.0, rateMultiplier ?? playbackSpeed.rawValue))
        guard !trimmed.isEmpty else {
            return AudioPlaybackFeedback(
                requestedAccent: accent,
                actualAccent: accent,
                isFallbackAccent: false,
                fallbackNotice: nil,
                kind: resolvedKind,
                errorMessage: "Không có nội dung để phát âm.",
                succeeded: false
            )
        }

        if isSpeaking && activePlaybackFullText == trimmed {
            pauseActivePlayback()
            return lastPlaybackFeedback ?? AudioPlaybackFeedback(
                requestedAccent: accent,
                actualAccent: accent,
                isFallbackAccent: false,
                fallbackNotice: nil,
                kind: resolvedKind,
                succeeded: true
            )
        }

        if isPaused && activePlaybackFullText == trimmed {
            setPlaybackRateMultiplier(effectiveRate)
            resumeActivePlayback()
            return lastPlaybackFeedback ?? AudioPlaybackFeedback(
                requestedAccent: accent,
                actualAccent: accent,
                isFallbackAccent: false,
                fallbackNotice: nil,
                kind: resolvedKind,
                succeeded: true
            )
        }

        return startSeekablePlayback(text: trimmed, accent: accent, kind: resolvedKind, rateMultiplier: effectiveRate)
    }

    public func pauseActivePlayback() {
        stopPlaybackTickTimer()
        if let player = speechAudioPlayer {
            let current = player.currentTime
            let dur = max(0.01, player.duration)
            let ratio = min(1.0, max(0.0, current / dur))
            player.pause()
            let scaledTotal = max(0.2, dur / max(0.5, Double(activeSpeechRateMultiplier)))
            playbackTotalSeconds = scaledTotal
            playbackElapsedSeconds = scaledTotal * ratio
            timeline.totalSeconds = scaledTotal
            timeline.elapsedSeconds = playbackElapsedSeconds
            timeline.progress = ratio
            isSpeaking = false
            isPaused = true
            timeline.isPaused = true
            return
        }

        if isSpeaking {
            if let startDate = fallbackSimulationStartDate {
                let dt = Date().timeIntervalSince(startDate)
                playbackElapsedSeconds = min(playbackTotalSeconds, fallbackSimulationBaseElapsed + dt)
            }
            activeUtteranceID = nil
            if synthesizer.isSpeaking {
                synthesizer.stopSpeaking(at: .immediate)
            }
            let total = max(0.01, playbackTotalSeconds)
            timeline.elapsedSeconds = playbackElapsedSeconds
            timeline.progress = min(1.0, max(0.0, playbackElapsedSeconds / total))
            isSpeaking = false
            isPaused = true
            timeline.isPaused = true
        }
    }

    public func resumeActivePlayback() {
        guard isPaused else { return }
        configureSpeechPlaybackSession()

        if let player = speechAudioPlayer {
            player.enableRate = true
            player.rate = max(0.5, min(2.0, activeSpeechRateMultiplier))
            if player.currentTime >= max(0, player.duration - 0.02) {
                player.currentTime = 0
            }
            player.prepareToPlay()
            if player.play() {
                isPaused = false
                timeline.isPaused = false
                isSpeaking = true
                startPlaybackTickTimer()
                return
            }
        }

        // Fallback synthesizer tiếp tục từ vị trí gần nhất
        isPaused = false
        timeline.isPaused = false
        let total = max(0.01, playbackTotalSeconds)
        let ratio = min(1.0, max(0.0, playbackElapsedSeconds / total))
        isSpeaking = true
        seekActivePlayback(toProgress: ratio)
    }

    public func skipActivePlayback(bySeconds deltaSeconds: Double) {
        let total = max(0.2, playbackTotalSeconds > 0 ? playbackTotalSeconds : timeline.totalSeconds)
        let current = timeline.isScrubbing ? (timeline.progress * total) : playbackElapsedSeconds
        let targetSec = min(total, max(0.0, current + deltaSeconds))
        seekActivePlayback(toProgress: targetSec / total)
    }

    @discardableResult
    private func startSeekablePlayback(
        text: String,
        accent: PronunciationAccent,
        kind: AudioPlaybackKind,
        rateMultiplier: Float
    ) -> AudioPlaybackFeedback {
        let clampedRate = max(0.5, min(2.0, rateMultiplier))
        let startFraction: Double = (activePlaybackFullText == text && playbackTotalSeconds > 0)
            ? min(0.995, max(0.0, playbackElapsedSeconds / playbackTotalSeconds))
            : 0.0

        if let clip = cachedRenderedClip(for: text, accent: accent),
           configureSpeechAudioPlayer(with: clip, accent: accent, kind: kind, rateMultiplier: clampedRate, initialFraction: startFraction, autoPlay: true) {
            return lastPlaybackFeedback!
        }

        // Chưa có clip trong cache: phát ngay để không trễ cảm nhận + song song nạp cache cho lần tua
        prewarmSeekableAudio(text: text, accent: accent, kind: kind)
        return speak(text: text, accent: accent, kind: kind, speechRateMultiplier: clampedRate)
    }

    private func configureSpeechPlaybackSession() {
        guard audioSessionMode != .playbackSpeech || AVAudioSession.sharedInstance().mode != .spokenAudio else { return }
        let session = AVAudioSession.sharedInstance()
        let options: AVAudioSession.CategoryOptions = [.duckOthers, .mixWithOthers]
        do {
            try session.setCategory(.playback, mode: .spokenAudio, options: options)
        } catch {
            try? session.setCategory(.playback, mode: .default, options: options)
        }
        try? session.setActive(true)
        audioSessionMode = .playbackSpeech
    }

    @discardableResult
    private func configureSpeechAudioPlayer(
        with clip: RenderedSpeechClip,
        accent: PronunciationAccent,
        kind: AudioPlaybackKind,
        rateMultiplier: Float,
        initialFraction: Double,
        autoPlay: Bool
    ) -> Bool {
        if isRecordingSpeech { stopRecordingSpeech() }
        stopOnboardingAmbientLoop()
        if soundEffectPlayer?.isPlaying == true { soundEffectPlayer?.stop() }
        soundEffectPlayer = nil

        activeUtteranceID = nil
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        stopPlaybackTickTimer()
        speechAudioPlayer?.stop()
        speechAudioPlayer = nil

        configureSpeechPlaybackSession()

        do {
            let player = try AVAudioPlayer(data: clip.wavData)
            player.delegate = self
            player.enableRate = true
            let clampedRate = max(0.5, min(2.0, rateMultiplier))
            player.rate = clampedRate
            player.prepareToPlay()

            let clampedFrac = min(1.0, max(0.0, initialFraction))
            let rawTarget = clampedFrac * player.duration
            player.currentTime = min(max(0.0, rawTarget), max(0.0, player.duration - 0.002))

            speechAudioPlayer = player
            activeRenderedClip = clip
            activePlaybackFullText = clip.fullText
            lastPlaybackAccent = accent
            lastPlaybackKind = kind
            activeSpeechRateMultiplier = clampedRate
            playbackSpeed = AudioPlaybackSpeed.nearest(to: clampedRate)

            let scaledTotal = max(0.2, player.duration / Double(clampedRate))
            let scaledElapsed = scaledTotal * clampedFrac
            playbackTotalSeconds = scaledTotal
            playbackElapsedSeconds = scaledElapsed
            timeline.totalSeconds = scaledTotal
            timeline.elapsedSeconds = scaledElapsed
            timeline.progress = clampedFrac
            hasVerifiedWordTiming = !clip.wordSegments.isEmpty
            updateActiveWordHighlight(forRawTime: rawTarget, in: clip)

            let voiceRes = Self.resolveVoice(for: accent)
            let actualAccent = voiceRes?.actualAccent ?? accent
            let isFallback = voiceRes?.isFallback ?? false
            lastPlaybackFeedback = AudioPlaybackFeedback(
                requestedAccent: accent,
                actualAccent: actualAccent,
                isFallbackAccent: isFallback,
                fallbackNotice: isFallback ? "Đang phát giọng \(actualAccent.shortLabel) (dự phòng)" : nil,
                kind: kind,
                errorMessage: nil,
                succeeded: true
            )

            if autoPlay {
                guard player.play() else { return false }
                isSpeaking = true
                isPaused = false
                timeline.isPaused = false
                startPlaybackTickTimer()
            } else {
                isSpeaking = false
                isPaused = true
                timeline.isPaused = true
            }
            return true
        } catch {
            return false
        }
    }

    private func startPlaybackTickTimer() {
        stopPlaybackTickTimer()
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.handlePlaybackTick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        playbackTickTimer = timer
    }

    private func stopPlaybackTickTimer() {
        playbackTickTimer?.invalidate()
        playbackTickTimer = nil
    }

    private func handlePlaybackTick() {
        guard isSpeaking else {
            stopPlaybackTickTimer()
            return
        }
        if let player = speechAudioPlayer {
            let dur = max(0.01, player.duration)
            let rawTime = min(dur, max(0.0, player.currentTime))
            let ratio = min(1.0, max(0.0, rawTime / dur))
            let scaledTotal = max(0.2, dur / max(0.5, Double(activeSpeechRateMultiplier)))
            playbackTotalSeconds = scaledTotal
            playbackElapsedSeconds = scaledTotal * ratio
            if !timeline.isScrubbing {
                timeline.totalSeconds = scaledTotal
                timeline.elapsedSeconds = playbackElapsedSeconds
                timeline.progress = ratio
            }
            if let clip = activeRenderedClip {
                updateActiveWordHighlight(forRawTime: rawTime, in: clip)
            }
            if !player.isPlaying && isSpeaking && !isPaused {
                handleAudioPlayerFinished(successfully: true)
            }
        } else if let startDate = fallbackSimulationStartDate {
            let total = max(0.2, playbackTotalSeconds)
            let elapsed = min(total, fallbackSimulationBaseElapsed + Date().timeIntervalSince(startDate))
            playbackElapsedSeconds = elapsed
            if !timeline.isScrubbing {
                timeline.totalSeconds = total
                timeline.elapsedSeconds = elapsed
                timeline.progress = min(1.0, max(0.0, elapsed / total))
            }
        }
    }

    private func updateActiveWordHighlight(forRawTime rawTime: Double, in clip: RenderedSpeechClip) {
        guard !clip.wordSegments.isEmpty else { return }
        let matched = clip.wordSegments.first { rawTime >= $0.startTime && rawTime <= $0.endTime }
            ?? clip.wordSegments.last(where: { rawTime >= $0.startTime })
        let targetRange = matched?.range
        if activeSpokenRange != targetRange {
            activeSpokenRange = targetRange
        }
    }

    private func preparePlaybackTracking(
        fullText: String,
        charOffset: Int,
        accent: PronunciationAccent,
        kind: AudioPlaybackKind,
        strict: Bool,
        verifiedIPA: String?,
        rateMultiplier: Float
    ) {
        activePlaybackFullText = fullText
        playbackCharOffset = max(0, charOffset)
        activeSpokenRange = nil
        hasVerifiedWordTiming = false
        activeSpeechRateMultiplier = rateMultiplier
        playbackSpeed = AudioPlaybackSpeed.nearest(to: rateMultiplier)
        lastPlaybackAccent = accent
        lastPlaybackKind = kind
        lastPlaybackStrict = strict
        lastPlaybackVerifiedIPA = verifiedIPA

        let total = Self.estimateDurationSeconds(for: fullText, rateMultiplier: rateMultiplier)
        playbackTotalSeconds = total
        let nsLength = max(1, (fullText as NSString).length)
        let progress = min(1.0, max(0.0, Double(playbackCharOffset) / Double(nsLength)))
        playbackElapsedSeconds = min(total, max(0.0, total * progress))
        timeline.totalSeconds = total
        timeline.elapsedSeconds = playbackElapsedSeconds
        timeline.progress = progress
        timeline.isPaused = false
        fallbackSimulationStartDate = Date()
        fallbackSimulationBaseElapsed = playbackElapsedSeconds
        startPlaybackTickTimer()
    }

    public func configurePreviewMetadata(for text: String, rateMultiplier: Float) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let clampedRate = max(0.5, min(2.0, rateMultiplier))
        if activePlaybackFullText != trimmed || abs(activeSpeechRateMultiplier - clampedRate) > 0.01 {
            activePlaybackFullText = trimmed
            activeSpeechRateMultiplier = clampedRate
            playbackSpeed = AudioPlaybackSpeed.nearest(to: clampedRate)
            if let clip = cachedRenderedClip(for: trimmed, accent: lastPlaybackAccent) {
                activeRenderedClip = clip
                playbackTotalSeconds = max(0.2, clip.durationSeconds / Double(clampedRate))
            } else {
                playbackTotalSeconds = Self.estimateDurationSeconds(for: trimmed, rateMultiplier: clampedRate)
            }
            timeline.totalSeconds = playbackTotalSeconds
            if !isSpeaking && !isPaused {
                playbackElapsedSeconds = 0
                timeline.elapsedSeconds = 0
                timeline.progress = 0
                activeSpokenRange = nil
                hasVerifiedWordTiming = false
                playbackCharOffset = 0
            }
        }
    }

    /// Tua đến bất kỳ vị trí liên tục `fraction` (`0.0 ... 1.0`) theo thời gian thực mili-giây, không nhảy theo ranh giới từng từ.
    public func seekActivePlayback(toProgress fraction: Double) {
        let clamped = max(0.0, min(1.0, fraction))
        guard !activePlaybackFullText.isEmpty else { return }

        // 1. Đường ưu tiên: tua chính xác từng mili-giây trên AVAudioPlayer (hoặc chuẩn bị sẵn từ clip cache)
        if speechAudioPlayer == nil, let clip = activeRenderedClip ?? cachedRenderedClip(for: activePlaybackFullText, accent: lastPlaybackAccent) {
            _ = configureSpeechAudioPlayer(
                with: clip,
                accent: lastPlaybackAccent,
                kind: lastPlaybackKind,
                rateMultiplier: activeSpeechRateMultiplier,
                initialFraction: clamped,
                autoPlay: isSpeaking
            )
            return
        }

        if let player = speechAudioPlayer {
            let dur = max(0.01, player.duration)
            let rawTarget = min(max(0.0, clamped * dur), max(0.0, dur - 0.002))
            player.enableRate = true
            player.rate = max(0.5, min(2.0, activeSpeechRateMultiplier))
            player.currentTime = rawTarget

            let scaledTotal = max(0.2, dur / max(0.5, Double(activeSpeechRateMultiplier)))
            let scaledElapsed = scaledTotal * clamped
            playbackTotalSeconds = scaledTotal
            playbackElapsedSeconds = scaledElapsed
            timeline.totalSeconds = scaledTotal
            timeline.elapsedSeconds = scaledElapsed
            timeline.progress = clamped
            if let clip = activeRenderedClip {
                hasVerifiedWordTiming = !clip.wordSegments.isEmpty
                updateActiveWordHighlight(forRawTime: rawTarget, in: clip)
            }
            if isSpeaking && !player.isPlaying {
                player.prepareToPlay()
                _ = player.play()
                startPlaybackTickTimer()
            }
            return
        }

        // 2. Đường fallback (khi thiết bị/máy ảo chưa tổng hợp được PCM WAV): cập nhật thời gian liên tục, không giật đầu từ
        let total = Self.estimateDurationSeconds(for: activePlaybackFullText, rateMultiplier: activeSpeechRateMultiplier)
        playbackTotalSeconds = total
        playbackElapsedSeconds = total * clamped
        timeline.totalSeconds = total
        timeline.elapsedSeconds = playbackElapsedSeconds
        timeline.progress = clamped
        fallbackSimulationBaseElapsed = playbackElapsedSeconds
        fallbackSimulationStartDate = Date()

        let nsText = activePlaybackFullText as NSString
        guard nsText.length > 0 else { return }
        let approxCharIndex = min(max(0, Int((Double(nsText.length) * clamped).rounded())), nsText.length - 1)
        playbackCharOffset = approxCharIndex
        let tokenRange = nsText.rangeOfComposedCharacterSequence(at: approxCharIndex)
        activeSpokenRange = tokenRange

        if isSpeaking {
            var wordStart = approxCharIndex
            while wordStart > 0 {
                let prevChar = nsText.character(at: wordStart - 1)
                if let scalar = UnicodeScalar(prevChar), CharacterSet.whitespacesAndNewlines.contains(scalar) {
                    break
                }
                wordStart -= 1
            }
            let remainder = nsText.substring(from: wordStart)
            guard !remainder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

            activeUtteranceID = nil
            if synthesizer.isSpeaking {
                synthesizer.stopSpeaking(at: .immediate)
            }
            let synthVoice: AVSpeechSynthesisVoice?
            if lastPlaybackStrict {
                let strictRes = Self.resolveStrictVoice(for: lastPlaybackAccent)
                synthVoice = strictRes.flatMap { AVSpeechSynthesisVoice(language: $0.languageCode) }
            } else {
                let res = Self.resolveVoice(for: lastPlaybackAccent)
                synthVoice = res.flatMap { AVSpeechSynthesisVoice(language: $0.languageCode) }
                    ?? AVSpeechSynthesisVoice(language: lastPlaybackAccent.localeCode)
            }
            let utterance = AVSpeechUtterance(string: remainder)
            utterance.voice = synthVoice ?? AVSpeechSynthesisVoice(language: "en-US")
            let clampedMultiplier = max(0.5, min(2.0, activeSpeechRateMultiplier))
            utterance.rate = Self.avSpeechRate(forMultiplier: clampedMultiplier)
            utterance.pitchMultiplier = 1.0
            activeUtteranceID = ObjectIdentifier(utterance)
            isSpeaking = true
            isPaused = false
            timeline.isPaused = false
            hasVerifiedWordTiming = true
            synthesizer.speak(utterance)
            startPlaybackTickTimer()
        }
    }

    // MARK: - V41.0 Bundled & Synthesized Feedback Sound Effects (Correct / Incorrect)

    /// Tìm URL của file WAV hiệu ứng âm thanh (`quiz_correct.wav` / `quiz_incorrect.wav`) trong Bundle.
    public static func bundledSoundEffectURL(
        for effect: SoundEffectType,
        bundle: Bundle = .main
    ) -> URL? {
        guard let name = effect.bundledResourceName else { return nil }
        if let url = bundle.url(forResource: name, withExtension: "wav") {
            return url
        }
        if bundle == .main,
           let fallbackURL = Bundle(for: AudioService.self).url(forResource: name, withExtension: "wav") {
            return fallbackURL
        }
        return nil
    }

    /// Đọc và kiểm tra định dạng WAV PCM 16-bit mono 44.1 kHz từ Bundle cho hiệu ứng âm thanh.
    public static func loadBundledSoundEffectData(
        for effect: SoundEffectType,
        bundle: Bundle = .main
    ) -> Data? {
        guard let url = bundledSoundEffectURL(for: effect, bundle: bundle),
              let data = try? Data(contentsOf: url),
              data.count > 44,
              String(data: data.prefix(4), encoding: .ascii) == "RIFF",
              String(data: data.subdata(in: 8..<12), encoding: .ascii) == "WAVE" else {
            return nil
        }
        return data
    }

    private struct ToneSegment {
        let startFreqHz: Double
        let endFreqHz: Double
        let startTimeSeconds: Double
        let durationSeconds: Double
        let amplitude: Double
        let decayRate: Double
        let harmonic2Weight: Double
        let harmonic2DecayMultiplier: Double
    }

    private static func encodeMonoPCM16WAV(samples: [Double], sampleRate: Int = 44100) -> Data {
        let dataSize = UInt32(samples.count * MemoryLayout<Int16>.size)
        let chunkSize = UInt32(36) + dataSize

        var wav = Data(capacity: 44 + Int(dataSize))
        wav.append(contentsOf: "RIFF".utf8)
        var le32 = chunkSize.littleEndian
        withUnsafeBytes(of: &le32) { wav.append(contentsOf: $0) }
        wav.append(contentsOf: "WAVEfmt ".utf8)
        var fmtSize = UInt32(16).littleEndian
        withUnsafeBytes(of: &fmtSize) { wav.append(contentsOf: $0) }
        for val16 in [UInt16(1), UInt16(1)] { // PCM, Mono
            var le16 = val16.littleEndian
            withUnsafeBytes(of: &le16) { wav.append(contentsOf: $0) }
        }
        var sr32 = UInt32(sampleRate).littleEndian
        withUnsafeBytes(of: &sr32) { wav.append(contentsOf: $0) }
        var byteRate32 = UInt32(sampleRate * 2).littleEndian
        withUnsafeBytes(of: &byteRate32) { wav.append(contentsOf: $0) }
        for val16 in [UInt16(2), UInt16(16)] {
            var le16 = val16.littleEndian
            withUnsafeBytes(of: &le16) { wav.append(contentsOf: $0) }
        }
        wav.append(contentsOf: "data".utf8)
        var dataSize32 = dataSize.littleEndian
        withUnsafeBytes(of: &dataSize32) { wav.append(contentsOf: $0) }

        for sample in samples {
            let clamped = max(-0.95, min(0.95, sample))
            var pcm = Int16((clamped * 32767.0).rounded()).littleEndian
            withUnsafeBytes(of: &pcm) { wav.append(contentsOf: $0) }
        }
        return wav
    }

    private static func renderSegments(_ segments: [ToneSegment], duration: Double, sampleRate: Int = 44100) -> [Double] {
        let totalSamples = max(1, Int((duration * Double(sampleRate)).rounded()))
        var buffer = [Double](repeating: 0.0, count: totalSamples)
        let twoPi = 2.0 * Double.pi
        let fadeOutTail = 0.006

        for seg in segments {
            let startIdx = max(0, Int((seg.startTimeSeconds * Double(sampleRate)).rounded()))
            let endIdx = min(totalSamples, Int(((seg.startTimeSeconds + seg.durationSeconds) * Double(sampleRate)).rounded()))
            guard startIdx < endIdx else { continue }

            let attackSec = min(0.003, max(0.0012, seg.durationSeconds * 0.14))
            let tailStart = max(attackSec, seg.durationSeconds - fadeOutTail)
            let norm = 1.0 + seg.harmonic2Weight
            var phase = 0.0
            let dt = 1.0 / Double(sampleRate)

            for idx in startIdx..<endIdx {
                let localT = Double(idx - startIdx) * dt
                let progress = min(1.0, localT / seg.durationSeconds)
                // Pitch glide smooths over the first half of the transient for crisp tactile pops
                let pitchBlend = min(1.0, progress * 1.45)
                let freq = seg.startFreqHz + (seg.endFreqHz - seg.startFreqHz) * (1.0 - (1.0 - pitchBlend) * (1.0 - pitchBlend))
                phase += twoPi * freq * dt

                let attack = localT < attackSec ? 0.5 * (1.0 - cos(Double.pi * localT / attackSec)) : 1.0
                let tail = localT > tailStart ? max(0.0, 1.0 - (localT - tailStart) / fadeOutTail) : 1.0
                let env1 = exp(-seg.decayRate * localT)
                let env2 = exp(-seg.decayRate * seg.harmonic2DecayMultiplier * localT)

                let body = (sin(phase) * env1 + seg.harmonic2Weight * sin(2.0 * phase) * env2) / norm
                buffer[idx] += seg.amplitude * attack * tail * body
            }
        }
        return buffer
    }

    public static func synthesizeToneWAVData(for effect: SoundEffectType) -> Data {
        let segments: [ToneSegment]
        let totalDuration: Double
        switch effect {
        case .correct:
            // Marimba gỗ ấm 2 nhịp quãng trung (G4+D5 -> B4+G5) + ánh chuông nhẹ
            segments = [
                ToneSegment(startFreqHz: 392.00, endFreqHz: 392.00, startTimeSeconds: 0.000, durationSeconds: 0.140, amplitude: 0.28, decayRate: 22.0, harmonic2Weight: 0.18, harmonic2DecayMultiplier: 2.8),
                ToneSegment(startFreqHz: 587.33, endFreqHz: 587.33, startTimeSeconds: 0.006, durationSeconds: 0.125, amplitude: 0.18, decayRate: 26.0, harmonic2Weight: 0.12, harmonic2DecayMultiplier: 3.0),
                ToneSegment(startFreqHz: 493.88, endFreqHz: 493.88, startTimeSeconds: 0.082, durationSeconds: 0.215, amplitude: 0.30, decayRate: 15.5, harmonic2Weight: 0.16, harmonic2DecayMultiplier: 2.6),
                ToneSegment(startFreqHz: 783.99, endFreqHz: 783.99, startTimeSeconds: 0.086, durationSeconds: 0.210, amplitude: 0.24, decayRate: 16.5, harmonic2Weight: 0.10, harmonic2DecayMultiplier: 3.0),
                ToneSegment(startFreqHz: 1174.66, endFreqHz: 1174.66, startTimeSeconds: 0.090, durationSeconds: 0.110, amplitude: 0.06, decayRate: 34.0, harmonic2Weight: 0.0, harmonic2DecayMultiplier: 1.0)
            ]
            totalDuration = 0.300
        case .incorrect:
            // Gõ gỗ trầm tắt âm nhanh, êm tai (E4 -> B3)
            segments = [
                ToneSegment(startFreqHz: 329.63, endFreqHz: 318.00, startTimeSeconds: 0.000, durationSeconds: 0.105, amplitude: 0.28, decayRate: 26.0, harmonic2Weight: 0.10, harmonic2DecayMultiplier: 3.5),
                ToneSegment(startFreqHz: 246.94, endFreqHz: 236.00, startTimeSeconds: 0.082, durationSeconds: 0.175, amplitude: 0.30, decayRate: 17.0, harmonic2Weight: 0.08, harmonic2DecayMultiplier: 3.5)
            ]
            totalDuration = 0.260
        case .lessonComplete:
            // Khúc Marimba hoan hô 4 nhịp ấm áp (C5 -> E5 -> G5 -> Cmaj9)
            segments = [
                ToneSegment(startFreqHz: 523.25, endFreqHz: 523.25, startTimeSeconds: 0.000, durationSeconds: 0.160, amplitude: 0.26, decayRate: 18.0, harmonic2Weight: 0.16, harmonic2DecayMultiplier: 2.6),
                ToneSegment(startFreqHz: 659.25, endFreqHz: 659.25, startTimeSeconds: 0.095, durationSeconds: 0.170, amplitude: 0.26, decayRate: 17.0, harmonic2Weight: 0.16, harmonic2DecayMultiplier: 2.6),
                ToneSegment(startFreqHz: 783.99, endFreqHz: 783.99, startTimeSeconds: 0.190, durationSeconds: 0.190, amplitude: 0.28, decayRate: 15.0, harmonic2Weight: 0.14, harmonic2DecayMultiplier: 2.8),
                ToneSegment(startFreqHz: 523.25, endFreqHz: 523.25, startTimeSeconds: 0.285, durationSeconds: 0.365, amplitude: 0.24, decayRate: 8.5, harmonic2Weight: 0.10, harmonic2DecayMultiplier: 2.5),
                ToneSegment(startFreqHz: 659.25, endFreqHz: 659.25, startTimeSeconds: 0.290, durationSeconds: 0.360, amplitude: 0.20, decayRate: 9.0, harmonic2Weight: 0.08, harmonic2DecayMultiplier: 2.8),
                ToneSegment(startFreqHz: 783.99, endFreqHz: 783.99, startTimeSeconds: 0.295, durationSeconds: 0.355, amplitude: 0.22, decayRate: 9.5, harmonic2Weight: 0.08, harmonic2DecayMultiplier: 3.0),
                ToneSegment(startFreqHz: 1174.66, endFreqHz: 1174.66, startTimeSeconds: 0.300, durationSeconds: 0.260, amplitude: 0.11, decayRate: 15.0, harmonic2Weight: 0.0, harmonic2DecayMultiplier: 1.0)
            ]
            totalDuration = 0.660
        case .uiTap:
            // Tiếng "thock" phím mờ siêu gọn
            segments = [
                ToneSegment(startFreqHz: 410.0, endFreqHz: 175.0, startTimeSeconds: 0.000, durationSeconds: 0.026, amplitude: 0.22, decayRate: 135.0, harmonic2Weight: 0.10, harmonic2DecayMultiplier: 3.0)
            ]
            totalDuration = 0.028
        case .uiSelect:
            // Tiếng pop gỗ / giọt nước ấm hướng lên khi chọn đáp án
            segments = [
                ToneSegment(startFreqHz: 275.0, endFreqHz: 485.0, startTimeSeconds: 0.000, durationSeconds: 0.038, amplitude: 0.26, decayRate: 85.0, harmonic2Weight: 0.14, harmonic2DecayMultiplier: 3.0)
            ]
            totalDuration = 0.040
        case .stepAdvance:
            // Nút nổi 3D nhấn xuống: đệm trầm + pop gỗ ấm
            segments = [
                ToneSegment(startFreqHz: 190.0, endFreqHz: 135.0, startTimeSeconds: 0.000, durationSeconds: 0.032, amplitude: 0.22, decayRate: 95.0, harmonic2Weight: 0.08, harmonic2DecayMultiplier: 3.0),
                ToneSegment(startFreqHz: 360.0, endFreqHz: 510.0, startTimeSeconds: 0.012, durationSeconds: 0.056, amplitude: 0.25, decayRate: 58.0, harmonic2Weight: 0.14, harmonic2DecayMultiplier: 2.8)
            ]
            totalDuration = 0.072
        case .bubblePop:
            // 3 giọt bong bóng gỗ mềm khi khung thoại Mèo Cam xuất hiện
            segments = [
                ToneSegment(startFreqHz: 310.0, endFreqHz: 392.0, startTimeSeconds: 0.000, durationSeconds: 0.042, amplitude: 0.15, decayRate: 68.0, harmonic2Weight: 0.10, harmonic2DecayMultiplier: 3.0),
                ToneSegment(startFreqHz: 370.0, endFreqHz: 466.16, startTimeSeconds: 0.038, durationSeconds: 0.044, amplitude: 0.16, decayRate: 65.0, harmonic2Weight: 0.10, harmonic2DecayMultiplier: 3.0),
                ToneSegment(startFreqHz: 440.0, endFreqHz: 523.25, startTimeSeconds: 0.076, durationSeconds: 0.055, amplitude: 0.18, decayRate: 54.0, harmonic2Weight: 0.12, harmonic2DecayMultiplier: 2.8)
            ]
            totalDuration = 0.135
        case .mascotCheer:
            // Gẩy Kalimba 3 nốt ấm (F4 -> A4 -> C5 + F5 nhẹ)
            segments = [
                ToneSegment(startFreqHz: 349.23, endFreqHz: 349.23, startTimeSeconds: 0.000, durationSeconds: 0.125, amplitude: 0.22, decayRate: 20.0, harmonic2Weight: 0.16, harmonic2DecayMultiplier: 2.8),
                ToneSegment(startFreqHz: 440.00, endFreqHz: 440.00, startTimeSeconds: 0.068, durationSeconds: 0.140, amplitude: 0.24, decayRate: 18.0, harmonic2Weight: 0.15, harmonic2DecayMultiplier: 2.8),
                ToneSegment(startFreqHz: 523.25, endFreqHz: 523.25, startTimeSeconds: 0.136, durationSeconds: 0.150, amplitude: 0.25, decayRate: 14.5, harmonic2Weight: 0.12, harmonic2DecayMultiplier: 2.8),
                ToneSegment(startFreqHz: 698.46, endFreqHz: 698.46, startTimeSeconds: 0.142, durationSeconds: 0.145, amplitude: 0.12, decayRate: 18.0, harmonic2Weight: 0.06, harmonic2DecayMultiplier: 3.0)
            ]
            totalDuration = 0.290
        }

        let samples = renderSegments(segments, duration: totalDuration)
        return encodeMonoPCM16WAV(samples: samples)
    }

    /// Tổng hợp vòng nhạc nền Kalimba ấm áp dài 4.8 giây (100 BPM: Fmaj7 -> Dm7 -> Bbmaj7 -> C6) cho Onboarding
    public static func synthesizeOnboardingAmbientWAVData() -> Data {
        let loopDuration = 4.80
        // Bass notes (1 per 1.2s measure) + gentle kalimba plucks (0.30s eighth notes)
        let progression: [(bass: Double, plucks: [Double])] = [
            (174.61, [349.23, 440.00, 523.25, 440.00]), // Fmaj7: F3 + F4 A4 C5 A4
            (146.83, [293.66, 349.23, 440.00, 523.25]), // Dm7:   D3 + D4 F4 A4 C5
            (233.08, [349.23, 466.16, 587.33, 466.16]), // Bbmaj7: Bb3 + F4 Bb4 D5 Bb4
            (196.00, [329.63, 392.00, 440.00, 523.25])  // C6/G:  G3 + E4 G4 A4 C5
        ]

        var segments: [ToneSegment] = []
        for (barIndex, bar) in progression.enumerated() {
            let barStart = Double(barIndex) * 1.20
            segments.append(
                ToneSegment(
                    startFreqHz: bar.bass,
                    endFreqHz: bar.bass,
                    startTimeSeconds: barStart,
                    durationSeconds: 1.05,
                    amplitude: 0.16,
                    decayRate: 3.2,
                    harmonic2Weight: 0.05,
                    harmonic2DecayMultiplier: 2.5
                )
            )
            for (stepIndex, freq) in bar.plucks.enumerated() {
                let noteStart = barStart + Double(stepIndex) * 0.30
                segments.append(
                    ToneSegment(
                        startFreqHz: freq,
                        endFreqHz: freq,
                        startTimeSeconds: noteStart,
                        durationSeconds: 0.42,
                        amplitude: stepIndex == 0 ? 0.15 : 0.12,
                        decayRate: 7.5,
                        harmonic2Weight: 0.10,
                        harmonic2DecayMultiplier: 3.0
                    )
                )
            }
        }

        let sampleRate = 44100
        var samples = renderSegments(segments, duration: loopDuration, sampleRate: sampleRate)
        // Crossfade nhẹ đầu/cuối 12ms để vòng lặp hoàn toàn không có tiếng click
        let fadeSamples = Int(0.012 * Double(sampleRate))
        for i in 0..<min(fadeSamples, samples.count / 2) {
            let factor = Double(i) / Double(fadeSamples)
            samples[i] *= factor
            samples[samples.count - 1 - i] *= factor
        }
        return encodeMonoPCM16WAV(samples: samples, sampleRate: sampleRate)
    }

    private func ensurePlaybackMixSessionIfNeeded() {
        guard audioSessionMode != .playbackMix else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        audioSessionMode = .playbackMix
    }

    public func startOnboardingAmbientLoop(defaults: UserDefaults = .standard) {
        let isRunningXCTest = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let isEnabled = defaults.object(forKey: Self.soundEffectsStorageKey) as? Bool ?? true
        guard !isRunningXCTest, isEnabled, !isRecordingSpeech, !synthesizer.isSpeaking else {
            return
        }
        if onboardingAmbientPlayer?.isPlaying == true {
            return
        }

        ensurePlaybackMixSessionIfNeeded()
        let wavData = cachedOnboardingAmbientData ?? Self.synthesizeOnboardingAmbientWAVData()
        cachedOnboardingAmbientData = wavData

        if let existing = onboardingAmbientPlayer {
            existing.volume = 0.14
            existing.currentTime = 0
            existing.play()
            return
        }

        if let player = try? AVAudioPlayer(data: wavData) {
            player.numberOfLoops = -1
            player.volume = 0.14
            player.prepareToPlay()
            player.play()
            onboardingAmbientPlayer = player
        }
    }

    public func stopOnboardingAmbientLoop() {
        if onboardingAmbientPlayer?.isPlaying == true {
            onboardingAmbientPlayer?.stop()
        }
        onboardingAmbientPlayer = nil
    }

    @discardableResult
    public func playSoundEffect(
        _ effect: SoundEffectType,
        defaults: UserDefaults = .standard,
        bundle: Bundle = .main
    ) -> Bool {
        let isEnabled = defaults.object(forKey: Self.soundEffectsStorageKey) as? Bool ?? true
        if !synthesizer.isSpeaking && !isSimulatingSpeechPlayback && isSpeaking {
            isSpeaking = false
        }
        // Không cắt ngang hoặc phát đè lên audio đang đọc từ/câu hỏi hoặc khi đang thu âm giọng nói
        guard isEnabled, !isRecordingSpeech, !synthesizer.isSpeaking, !isSimulatingSpeechPlayback else {
            return false
        }

        if bundle == .main, let cachedPlayer = effectPlayers[effect] {
            ensurePlaybackMixSessionIfNeeded()
            cachedPlayer.currentTime = 0
            guard cachedPlayer.play() else { return false }
            soundEffectPlayer = cachedPlayer
            lastPlayedSoundEffect = effect
            return true
        }

        let wavData: Data
        if bundle == .main, let cached = cachedSoundData[effect] {
            wavData = cached
        } else if let bundledData = Self.loadBundledSoundEffectData(for: effect, bundle: bundle) {
            if bundle == .main {
                cachedSoundData[effect] = bundledData
            }
            wavData = bundledData
        } else if effect.bundledResourceName == nil && bundle == .main {
            let synthesized = Self.synthesizeToneWAVData(for: effect)
            cachedSoundData[effect] = synthesized
            wavData = synthesized
        } else {
            return false
        }
        guard !wavData.isEmpty else { return false }

        ensurePlaybackMixSessionIfNeeded()

        do {
            if soundEffectPlayer?.isPlaying == true && bundle != .main {
                soundEffectPlayer?.stop()
            }
            let player = try AVAudioPlayer(data: wavData)
            player.volume = (effect == .bubblePop || effect == .uiTap) ? 0.55 : 0.72
            player.prepareToPlay()
            if bundle == .main {
                effectPlayers[effect] = player
            }
            soundEffectPlayer = player
            guard player.play() else { return false }
            lastPlayedSoundEffect = effect
            return true
        } catch {
            return false
        }
    }

    /// Phát âm thanh nút tương tác kèm rung phản hồi nhẹ cho cảm giác bấm sống động (tự động tôn trọng cài đặt người dùng).
    public func playUISound(_ effect: SoundEffectType = .uiTap) {
        _ = playSoundEffect(effect)
        #if canImport(UIKit)
        let isRunningXCTest = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let hapticEnabled = UserDefaults.standard.object(forKey: "hapticFeedbackEnabled") as? Bool ?? true
        if !isRunningXCTest && hapticEnabled {
            let style: UIImpactFeedbackGenerator.FeedbackStyle = (effect == .uiTap) ? .soft : .light
            UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: 0.65)
        }
        #endif
    }

    // MARK: - Speech Recognition Permissions & Recording (§5 Stage 3 & TC13, TC14, TC22)

    public func refreshSpeechAuthorizationState() {
        let speechStatus = SFSpeechRecognizer.authorizationStatus()
        let micStatus = AVAudioApplication.shared.recordPermission

        if speechStatus == .authorized && micStatus == .granted {
            speechAuthState = .authorized
        } else if speechStatus == .denied || speechStatus == .restricted {
            speechAuthState = .denied(reason: "Quyền Nhận dạng giọng nói chưa được bật trong Cài đặt.")
        } else if micStatus == .denied {
            speechAuthState = .denied(reason: "Quyền Micro chưa được bật trong Cài đặt.")
        } else {
            speechAuthState = .notDetermined
        }
    }

    public func requestSpeechAndMicPermissions() async -> Bool {
        let sessionToken = activeRecordingSessionID
        guard !Task.isCancelled else { return false }
        recordingState = .requestingPermission
        defer {
            if Task.isCancelled, activeRecordingSessionID == sessionToken, recordingState == .requestingPermission {
                recordingState = hasUserRecordedAudio ? .recordedReady : .ready
            }
        }
        let micGranted = await AVAudioApplication.requestRecordPermission()
        guard activeRecordingSessionID == sessionToken, !Task.isCancelled else { return false }

        let speechStatus = await Self.requestSpeechRecognitionAuthorization()
        guard activeRecordingSessionID == sessionToken, !Task.isCancelled else { return false }
        refreshSpeechAuthorizationState()
        if micGranted && speechStatus == .authorized {
            recordingState = hasUserRecordedAudio ? .recordedReady : .ready
            return true
        } else {
            let reason: String = {
                if !micGranted && (speechStatus == .denied || speechStatus == .restricted) {
                    return "Scrollingo cần quyền Micro và Nhận dạng giọng nói để thu và chấm phát âm. Bạn có thể bật lại trong Cài đặt."
                }
                if !micGranted {
                    return "Quyền Micro đang bị tắt. Hãy mở Cài đặt > Scrollingo để cấp quyền Micro."
                }
                return "Quyền Nhận dạng giọng nói đang bị tắt. Hãy mở Cài đặt > Scrollingo để bật Nhận dạng giọng nói."
            }()
            recordingState = .permissionDenied(reason)
            return false
        }
    }

    private func installAudioSessionLifecycleObservers() {
        let nc = NotificationCenter.default
        let routeObserver = nc.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            let reasonRaw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            Task { @MainActor [weak self] in
                guard let self, self.isRecordingSpeech else { return }
                let reason = reasonRaw.flatMap(AVAudioSession.RouteChangeReason.init(rawValue:))
                if reason == .oldDeviceUnavailable {
                    Self.logger.warning("Audio input route removed during recording; stopping cleanly.")
                    self.stopRecordingSpeech()
                    if !self.hasUserRecordedAudio {
                        self.recordingState = .error("Thiết bị thu âm vừa ngắt kết nối. Hãy kiểm tra tai nghe hoặc Micro và thử lại.")
                    }
                }
            }
        }
        let interruptionObserver = nc.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            let typeRaw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            Task { @MainActor [weak self] in
                guard let self else { return }
                if typeRaw == AVAudioSession.InterruptionType.began.rawValue {
                    if self.isRecordingSpeech {
                        Self.logger.info("Audio session interrupted during recording; stopping cleanly.")
                        self.stopRecordingSpeech()
                    }
                    if self.isPlayingUserRecording {
                        self.stopUserRecordingPlaybackInternal(cancelComparison: true)
                    }
                }
            }
        }
        #if canImport(UIKit)
        let bgObserver = nc.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.isRecordingSpeech {
                    Self.logger.info("App resigned active during recording; stopping mic cleanly.")
                    self.stopRecordingSpeech()
                }
            }
        }
        audioNotificationObservers = [routeObserver, interruptionObserver, bgObserver]
        #else
        audioNotificationObservers = [routeObserver, interruptionObserver]
        #endif
    }

    private func stopAllAudioBeforeRecordingWithoutDeactivatingSession() {
        activeUtteranceID = nil
        stopPlaybackTickTimer()
        speechAudioPlayer?.stop()
        speechAudioPlayer = nil
        if soundEffectPlayer?.isPlaying == true {
            soundEffectPlayer?.stop()
        }
        soundEffectPlayer = nil
        stopOnboardingAmbientLoop()
        stopUserRecordingPlaybackInternal(cancelComparison: true)
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
        isPaused = false
        timeline.isPaused = false
        activeSpokenRange = nil
    }

    public func startRecordingSpeech(
        accent: PronunciationAccent = PronunciationAccent.currentPreferred,
        targetWord: String? = nil
    ) async {
        guard !Task.isCancelled else { return }
        cancelRecordingImmediately()
        stopAllAudioBeforeRecordingWithoutDeactivatingSession()

        let sessionToken = UUID()
        activeRecordingSessionID = sessionToken

        refreshSpeechAuthorizationState()
        let currentMicStatus = AVAudioApplication.shared.recordPermission
        let currentSpeechStatus = SFSpeechRecognizer.authorizationStatus()
        if currentMicStatus == .denied || currentSpeechStatus == .denied || currentSpeechStatus == .restricted {
            let msg: String = currentMicStatus == .denied
                ? "Quyền Micro đang bị tắt. Hãy mở Cài đặt > Scrollingo để cấp quyền Micro."
                : "Quyền Nhận dạng giọng nói đang bị tắt. Hãy mở Cài đặt > Scrollingo để bật Nhận dạng giọng nói."
            recordingState = .permissionDenied(msg)
            speechErrorMessage = msg
            Self.logger.warning("Mic permission denied before recording start (mic=\(currentMicStatus.rawValue), speech=\(currentSpeechStatus.rawValue)).")
            return
        }

        if speechAuthState != .authorized {
            let granted = await requestSpeechAndMicPermissions()
            guard canContinueRecordingStart(sessionToken) else { return }
            if !granted {
                let msg = recordingState.failureMessage ?? "Chưa có quyền Micro hoặc Nhận dạng giọng nói. Hãy mở Cài đặt để cấp quyền."
                recordingState = .permissionDenied(msg)
                speechErrorMessage = msg
                return
            }
        }

        let preferredRecognizer = (accent == .uk) ? speechRecognizerUK : speechRecognizerUS
        let fallbackRecognizer = (accent == .uk) ? speechRecognizerUS : speechRecognizerUK
        let activeRecognizer = (preferredRecognizer?.isAvailable == true) ? preferredRecognizer : fallbackRecognizer

        guard let recognizer = activeRecognizer, recognizer.isAvailable else {
            let msg = "Bộ nhận dạng giọng nói tiếng Anh hiện chưa sẵn sàng trên thiết bị. Hãy kiểm tra kết nối hoặc thử lại."
            recordingState = .error(msg)
            speechErrorMessage = msg
            Self.logger.error("SFSpeechRecognizer unavailable for accent=\(accent.rawValue).")
            return
        }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            do {
                try audioSession.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetoothHFP])
            } catch {
                Self.logger.warning("Failed measurement mode; falling back to default playAndRecord mode.")
                try audioSession.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
            }
            try? audioSession.setPreferredSampleRate(44_100)
            try? audioSession.setPreferredIOBufferDuration(0.02)
            try audioSession.setActive(true, options: [])
            audioSessionMode = .playAndRecord

            let availableInputs = audioSession.availableInputs ?? []
            Self.logger.info("AVAudioSession activated: inputAvailable=\(audioSession.isInputAvailable), inputs=\(availableInputs.count)")

            guard audioSession.isInputAvailable, !availableInputs.isEmpty else {
                let msg = "Chưa tìm thấy đầu vào Micro khả dụng. Hãy kiểm tra Micro hoặc ngắt tai nghe rồi thử lại."
                recordingState = .error(msg)
                speechErrorMessage = msg
                stopRecordingSpeech()
                return
            }

            // Rebuild fresh AVAudioEngine AFTER AVAudioSession transitions to .playAndRecord
            // so inputNode resolves active hardware format instead of stale 0 Hz / 0 ch from .playback.
            audioEngine = AVAudioEngine()
            var inputNode = audioEngine.inputNode
            var hwInputFormat = inputNode.inputFormat(forBus: 0)
            var hwOutputFormat = inputNode.outputFormat(forBus: 0)

            var hasValidFormat = Self.isValidRecordingFormat(sampleRate: hwInputFormat.sampleRate, channelCount: hwInputFormat.channelCount)
                || Self.isValidRecordingFormat(sampleRate: hwOutputFormat.sampleRate, channelCount: hwOutputFormat.channelCount)

            if !hasValidFormat {
                Self.logger.warning("Initial inputNode format invalid (in=\(hwInputFormat.sampleRate)Hz/\(hwInputFormat.channelCount)ch, out=\(hwOutputFormat.sampleRate)Hz/\(hwOutputFormat.channelCount)ch); retrying after 90ms route stabilization.")
                try? await Task.sleep(for: .milliseconds(90))
                guard canContinueRecordingStart(sessionToken) else { return }
                audioEngine.stop()
                audioEngine.reset()
                audioEngine = AVAudioEngine()
                inputNode = audioEngine.inputNode
                hwInputFormat = inputNode.inputFormat(forBus: 0)
                hwOutputFormat = inputNode.outputFormat(forBus: 0)
                hasValidFormat = Self.isValidRecordingFormat(sampleRate: hwInputFormat.sampleRate, channelCount: hwInputFormat.channelCount)
                    || Self.isValidRecordingFormat(sampleRate: hwOutputFormat.sampleRate, channelCount: hwOutputFormat.channelCount)
            }

            guard hasValidFormat else {
                Self.logger.error("Hardware input format still invalid after retry (in=\(hwInputFormat.sampleRate)Hz/\(hwInputFormat.channelCount)ch, out=\(hwOutputFormat.sampleRate)Hz/\(hwOutputFormat.channelCount)ch).")
                let msg = "Không thể khởi tạo đầu vào âm thanh trên thiết bị. Hãy kiểm tra Micro hoặc thử lại."
                recordingState = .error(msg)
                speechErrorMessage = msg
                stopRecordingSpeech()
                return
            }

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.addsPunctuation = false
            request.taskHint = .dictation
            request.contextualStrings = Self.recognitionContext(for: targetWord)
            self.recognitionRequest = request

            let writer = WAVTapCapture(outputURL: Self.temporaryUserRecordingURL)
            self.tapCapture = writer

            // Using format: nil uses the inputNode's true runtime hardware format, avoiding kAudioUnitErr_FormatNotSupported (-10868) on multi-mic/BT routes.
            Self.installRecognitionTap(on: inputNode, capture: writer, request: request)

            Self.logger.info("Starting AVAudioEngine mic tap (in=\(hwInputFormat.sampleRate)Hz/\(hwInputFormat.channelCount)ch, out=\(hwOutputFormat.sampleRate)Hz/\(hwOutputFormat.channelCount)ch).")
            audioEngine.prepare()
            try audioEngine.start()
            isRecordingSpeech = true
            recordingState = .recording

            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                let transcript = result?.bestTranscription.formattedString
                let segments = result?.bestTranscription.segments.map { segment in
                    SpeechRecognizedSegment(
                        substring: segment.substring,
                        confidence: Double(segment.confidence),
                        timestamp: segment.timestamp,
                        duration: segment.duration
                    )
                } ?? []
                let alternatives = result.map { Array($0.transcriptions.prefix(4).map(\.formattedString)) } ?? []
                let isFinal = result?.isFinal == true
                let errorCode = error.map { ($0 as NSError).code }

                Task { @MainActor in
                    guard let self, self.activeRecordingSessionID == sessionToken else { return }
                    if let transcript, !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        self.recognizedTranscript = transcript
                        self.recognizedSegments = segments
                    }
                    if !alternatives.isEmpty {
                        self.alternativeTranscripts = alternatives
                    }
                    if let errorCode {
                        Self.logger.warning("Speech recognition task finished with error code=\(errorCode).")
                        if self.recognizedTranscript.isEmpty && self.alternativeTranscripts.allSatisfy(\.isEmpty) {
                            let msg = "Chưa nghe rõ giọng đọc. Hãy đưa máy gần hơn và nhấn Micro để thử lại."
                            self.speechErrorMessage = msg
                            self.recordingState = .error(msg)
                        }
                    }
                    if isFinal || errorCode != nil {
                        self.stopRecordingSpeech()
                    }
                }
            }
        } catch {
            Self.logger.error("startRecordingSpeech failed: \((error as NSError).domain)/\((error as NSError).code)")
            let msg = "Không thể khởi động Micro lúc này. Hãy kiểm tra quyền Micro hoặc thử lại."
            recordingState = .error(msg)
            speechErrorMessage = msg
            stopRecordingSpeech()
        }
    }

    private func canContinueRecordingStart(_ sessionToken: UUID) -> Bool {
        guard activeRecordingSessionID == sessionToken else { return false }
        guard !Task.isCancelled else {
            cancelRecordingImmediately()
            return false
        }
        return true
    }

    nonisolated private static func requestSpeechRecognitionAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    nonisolated private static func installRecognitionTap(
        on inputNode: AVAudioInputNode,
        capture: WAVTapCapture,
        request: SFSpeechAudioBufferRecognitionRequest
    ) {
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: nil) { buffer, _ in
            guard buffer.frameLength > 0 else { return }
            capture.writeAndForward(buffer: buffer, to: request)
        }
    }

    private static func recognitionContext(for targetWord: String?) -> [String] {
        let phrase = targetWord?.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let tokens = phrase.split(whereSeparator: \.isWhitespace).map {
            $0.trimmingCharacters(in: .punctuationCharacters)
        }
        let distractors = [
            "think", "sink", "tink", "thing", "ship", "sheep", "sip", "three", "tree", "free",
            "sheet", "seat", "sit", "they", "day", "thank", "tank", "very", "berry",
            "fine", "vine", "wine", "light", "right", "night", "work", "walk", "world", "word"
        ]
        var seen: Set<String> = []
        return ([phrase] + tokens + distractors).filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    public func stopRecordingAndFinalizeSpeech(timeoutMilliseconds: UInt64 = 600) async {
        if let speechFinalizationTask {
            await speechFinalizationTask.value
            return
        }
        guard isRecordingSpeech else { return }
        let sessionToken = activeRecordingSessionID
        stopRecordingInput()
        recordingState = .processingSpeech

        // A final result, recognition error, or immediate cancellation also wakes any callers awaiting this task.
        let timeoutTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(Int64(clamping: timeoutMilliseconds)))
            } catch {
                return
            }
            guard let self, self.activeRecordingSessionID == sessionToken else { return }
            self.stopRecordingSpeech()
        }
        speechFinalizationTask = timeoutTask
        await timeoutTask.value
    }

    public func cancelRecordingImmediately() {
        stopRecordingSpeech()
        clearTemporaryUserRecording()
        recognizedTranscript = ""
        recognizedSegments = []
        alternativeTranscripts = []
        speechErrorMessage = nil
        userPlaybackErrorMessage = nil
    }

    public func stopRecordingSpeech() {
        let wasActive = isRecordingSpeech || tapCapture != nil || recordingState == .processingSpeech
            || recordingState == .requestingPermission
        activeRecordingSessionID = UUID()
        speechFinalizationTask?.cancel()
        speechFinalizationTask = nil
        stopRecordingInput()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil

        if audioSessionMode == .playAndRecord {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            audioSessionMode = .unset
        }

        if wasActive && recordingState.failureMessage == nil {
            recordingState = hasUserRecordedAudio ? .recordedReady : .ready
        }
    }

    private func stopRecordingInput() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        if let capture = tapCapture {
            audioEngine.inputNode.removeTap(onBus: 0)
            let captureResult = capture.finish()
            tapCapture = nil
            lastVoiceAcousticMetrics = captureResult.metrics

            let wavURL = Self.temporaryUserRecordingURL
            let fileSize = ((try? FileManager.default.attributesOfItem(atPath: wavURL.path)[.size] as? NSNumber)?.int64Value) ?? 0
            hasUserRecordedAudio = fileSize > 44 && captureResult.capturedFrames > 0
            if hasUserRecordedAudio {
                userRecordingDurationSeconds = (try? AVAudioPlayer(contentsOf: wavURL))?.duration ?? 0
                Self.logger.info("Recording stopped with WAV preview bytes=\(fileSize), frames=\(captureResult.capturedFrames).")
            } else {
                userRecordingDurationSeconds = 0
                try? FileManager.default.removeItem(at: wavURL)
            }
        }
        if isRecordingSpeech { recognitionRequest?.endAudio() }
        isRecordingSpeech = false
    }

    public func playUserRecording() {
        stopUserRecordingPlaybackInternal(cancelComparison: true)
        stopSpeakingOnlyForUserPlayback()

        let url = Self.temporaryUserRecordingURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            hasUserRecordedAudio = false
            userPlaybackErrorMessage = "Chưa có bản thu giọng của bạn. Hãy chạm Micro để thu âm lại."
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true)
            audioSessionMode = .playbackSpeech

            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.prepareToPlay()
            guard player.play() else {
                userPlaybackErrorMessage = "Không thể phát lại bản thu lúc này."
                isPlayingUserRecording = false
                return
            }
            userVoicePlayer = player
            isPlayingUserRecording = true
            userPlaybackErrorMessage = nil
            userRecordingDurationSeconds = player.duration
        } catch {
            Self.logger.error("playUserRecording failed: \((error as NSError).code)")
            isPlayingUserRecording = false
            userPlaybackErrorMessage = "Không thể phát lại bản thu lúc này."
        }
    }

    public func stopUserRecordingPlayback() {
        stopUserRecordingPlaybackInternal(cancelComparison: true)
    }

    private func stopUserRecordingPlaybackInternal(cancelComparison: Bool) {
        if cancelComparison {
            comparisonPlaybackTask?.cancel()
            comparisonPlaybackTask = nil
            activeComparisonStep = nil
        }
        if userVoicePlayer?.isPlaying == true {
            userVoicePlayer?.stop()
        }
        userVoicePlayer = nil
        isPlayingUserRecording = false
    }

    private func stopSpeakingOnlyForUserPlayback() {
        activeUtteranceID = nil
        stopPlaybackTickTimer()
        speechAudioPlayer?.stop()
        speechAudioPlayer = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
        isPaused = false
        timeline.isPaused = false
    }

    public func playComparisonSequence(
        targetWord: String,
        accent: PronunciationAccent,
        kind: AudioPlaybackKind? = nil,
        sampleRateMultiplier: Float = 1.0
    ) {
        if activeComparisonStep != nil {
            stopUserRecordingPlaybackInternal(cancelComparison: true)
            stopSpeakingOnlyForUserPlayback()
            return
        }
        guard hasUserRecordedAudio else {
            userPlaybackErrorMessage = "Hãy thu âm trước để so sánh với giọng mẫu."
            return
        }

        stopUserRecordingPlaybackInternal(cancelComparison: true)
        comparisonPlaybackTask = Task { @MainActor [weak self] in
            guard let self else { return }
            self.activeComparisonStep = .sample
            let fb = self.speak(text: targetWord, accent: accent, kind: kind, speechRateMultiplier: sampleRateMultiplier)
            if !fb.succeeded {
                self.activeComparisonStep = nil
                self.userPlaybackErrorMessage = fb.errorMessage
                return
            }
            // Wait up to 8s for sample playback to finish.
            let sampleDeadline = Date().addingTimeInterval(8.0)
            while !Task.isCancelled && self.isSpeaking && Date() < sampleDeadline {
                try? await Task.sleep(nanoseconds: 80_000_000)
            }
            if Task.isCancelled {
                self.activeComparisonStep = nil
                return
            }
            try? await Task.sleep(nanoseconds: 350_000_000)
            if Task.isCancelled {
                self.activeComparisonStep = nil
                return
            }
            self.activeComparisonStep = .user
            self.playUserRecordingInternalKeepingComparisonTask()
            let userDeadline = Date().addingTimeInterval(max(4.0, self.userRecordingDurationSeconds + 2.0))
            while !Task.isCancelled && self.isPlayingUserRecording && Date() < userDeadline {
                try? await Task.sleep(nanoseconds: 80_000_000)
            }
            self.activeComparisonStep = nil
            self.comparisonPlaybackTask = nil
        }
    }

    private func playUserRecordingInternalKeepingComparisonTask() {
        stopSpeakingOnlyForUserPlayback()
        if userVoicePlayer?.isPlaying == true {
            userVoicePlayer?.stop()
        }
        let url = Self.temporaryUserRecordingURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            isPlayingUserRecording = false
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true)
            audioSessionMode = .playbackSpeech
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.prepareToPlay()
            if player.play() {
                userVoicePlayer = player
                isPlayingUserRecording = true
                userPlaybackErrorMessage = nil
            }
        } catch {
            isPlayingUserRecording = false
        }
    }

    public func clearTemporaryUserRecording() {
        stopUserRecordingPlaybackInternal(cancelComparison: true)
        try? FileManager.default.removeItem(at: Self.temporaryUserRecordingURL)
        hasUserRecordedAudio = false
        userRecordingDurationSeconds = 0
        lastVoiceAcousticMetrics = nil
        if !isRecordingSpeech && recordingState != .processingSpeech {
            recordingState = .idle
        }
    }

    public func runDeviceMicPipelineDiagnostic() async -> MicPipelineDiagnosticReport {
        refreshSpeechAuthorizationState()
        let micStatus = AVAudioApplication.shared.recordPermission
        let speechStatus = SFSpeechRecognizer.authorizationStatus()
        let session = AVAudioSession.sharedInstance()

        do {
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetoothHFP])
            try? session.setPreferredSampleRate(44_100)
            try session.setActive(true, options: [])
            audioSessionMode = .playAndRecord
        } catch {
            return MicPipelineDiagnosticReport(
                sessionCategory: session.category.rawValue,
                sessionMode: session.mode.rawValue,
                isInputAvailable: session.isInputAvailable,
                availableInputPorts: (session.availableInputs ?? []).map(\.portType.rawValue),
                hardwareSampleRate: 0,
                hardwareChannelCount: 0,
                micPermissionStatus: String(describing: micStatus.rawValue),
                speechPermissionStatus: String(describing: speechStatus.rawValue),
                capturedFrames: 0,
                wavFileBytes: 0,
                succeeded: false,
                note: "AVAudioSession.setActive failed: \((error as NSError).localizedDescription)"
            )
        }

        let ports = (session.availableInputs ?? []).map(\.portType.rawValue)
        let testEngine = AVAudioEngine()
        let node = testEngine.inputNode
        let fmt = node.inputFormat(forBus: 0)
        guard micStatus == .granted else {
            return MicPipelineDiagnosticReport(
                sessionCategory: session.category.rawValue,
                sessionMode: session.mode.rawValue,
                isInputAvailable: session.isInputAvailable,
                availableInputPorts: ports,
                hardwareSampleRate: fmt.sampleRate,
                hardwareChannelCount: fmt.channelCount,
                micPermissionStatus: String(describing: micStatus.rawValue),
                speechPermissionStatus: String(describing: speechStatus.rawValue),
                capturedFrames: 0,
                wavFileBytes: 0,
                succeeded: false,
                note: "Mic permission not yet granted on device."
            )
        }

        let diagURL = FileManager.default.temporaryDirectory.appendingPathComponent("scrollingo_diag_mic.wav")
        try? FileManager.default.removeItem(at: diagURL)
        let writer = WAVTapCapture(outputURL: diagURL)
        node.removeTap(onBus: 0)
        node.installTap(onBus: 0, bufferSize: 1024, format: nil) { buffer, _ in
            writer.writeOnly(buffer: buffer)
        }
        do {
            testEngine.prepare()
            try testEngine.start()
            try? await Task.sleep(nanoseconds: 650_000_000)
            testEngine.stop()
            node.removeTap(onBus: 0)
            let capture = writer.finish()
            let bytes = ((try? FileManager.default.attributesOfItem(atPath: diagURL.path)[.size] as? NSNumber)?.int64Value) ?? 0
            try? FileManager.default.removeItem(at: diagURL)
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            audioSessionMode = .unset
            return MicPipelineDiagnosticReport(
                sessionCategory: session.category.rawValue,
                sessionMode: session.mode.rawValue,
                isInputAvailable: session.isInputAvailable,
                availableInputPorts: ports,
                hardwareSampleRate: fmt.sampleRate,
                hardwareChannelCount: fmt.channelCount,
                micPermissionStatus: String(describing: micStatus.rawValue),
                speechPermissionStatus: String(describing: speechStatus.rawValue),
                capturedFrames: capture.capturedFrames,
                wavFileBytes: bytes,
                succeeded: capture.capturedFrames > 0 && bytes > 44,
                note: "Hardware tap captured \(capture.capturedFrames) frames (\(bytes) bytes)."
            )
        } catch {
            testEngine.stop()
            node.removeTap(onBus: 0)
            writer.finish()
            try? FileManager.default.removeItem(at: diagURL)
            return MicPipelineDiagnosticReport(
                sessionCategory: session.category.rawValue,
                sessionMode: session.mode.rawValue,
                isInputAvailable: session.isInputAvailable,
                availableInputPorts: ports,
                hardwareSampleRate: fmt.sampleRate,
                hardwareChannelCount: fmt.channelCount,
                micPermissionStatus: String(describing: micStatus.rawValue),
                speechPermissionStatus: String(describing: speechStatus.rawValue),
                capturedFrames: 0,
                wavFileBytes: 0,
                succeeded: false,
                note: "AVAudioEngine start error: \(error.localizedDescription)"
            )
        }
    }

    // MARK: - AVSpeechSynthesizerDelegate
    nonisolated public func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        let utteranceID = ObjectIdentifier(utterance)
        Task { @MainActor in
            self.handleSpeechWillSpeakRange(characterRange, utteranceID: utteranceID)
        }
    }

    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let finishedID = ObjectIdentifier(utterance)
        Task { @MainActor in
            self.handleSpeechEnded(utteranceID: finishedID, finishedNaturally: true)
        }
    }

    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let cancelledID = ObjectIdentifier(utterance)
        Task { @MainActor in
            self.handleSpeechEnded(utteranceID: cancelledID, finishedNaturally: false)
        }
    }

    private func handleSpeechWillSpeakRange(_ characterRange: NSRange, utteranceID: ObjectIdentifier) {
        guard activeUtteranceID == utteranceID, !activePlaybackFullText.isEmpty else { return }
        let nsText = activePlaybackFullText as NSString
        let mappedLocation = playbackCharOffset + characterRange.location
        guard mappedLocation >= 0, mappedLocation < nsText.length, characterRange.length > 0 else { return }
        let clampedLength = min(characterRange.length, nsText.length - mappedLocation)
        let mappedRange = NSRange(location: mappedLocation, length: clampedLength)

        activeSpokenRange = mappedRange
        hasVerifiedWordTiming = true
        let progress = Double(mappedLocation + clampedLength) / Double(max(1, nsText.length))
        playbackElapsedSeconds = min(playbackTotalSeconds, max(0, playbackTotalSeconds * progress))
    }

    private func handleSpeechEnded(utteranceID: ObjectIdentifier, finishedNaturally: Bool) {
        guard activeUtteranceID == utteranceID else { return }
        activeUtteranceID = nil
        stopPlaybackTickTimer()
        let shouldLoop = finishedNaturally && isLoopingPlayback && !activePlaybackFullText.isEmpty && activeComparisonStep == nil
        isSpeaking = false
        isPaused = false
        timeline.isPaused = false
        activeSpokenRange = nil
        if finishedNaturally {
            playbackElapsedSeconds = playbackTotalSeconds
            timeline.elapsedSeconds = playbackTotalSeconds
            timeline.progress = 1.0
        }
        if shouldLoop {
            let textToLoop = activePlaybackFullText
            let accentToLoop = lastPlaybackAccent
            let kindToLoop = lastPlaybackKind
            let rateToLoop = activeSpeechRateMultiplier
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 180_000_000)
                guard let self, self.isLoopingPlayback, !self.isRecordingSpeech else { return }
                _ = self.startSeekablePlayback(text: textToLoop, accent: accentToLoop, kind: kindToLoop, rateMultiplier: rateToLoop)
            }
            return
        }
        if audioSessionMode == .playbackSpeech,
           soundEffectPlayer?.isPlaying != true,
           onboardingAmbientPlayer?.isPlaying != true,
           userVoicePlayer?.isPlaying != true {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            audioSessionMode = .unset
        }
    }

    // MARK: - AVAudioPlayerDelegate
    nonisolated public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            if self.speechAudioPlayer === player {
                self.handleAudioPlayerFinished(successfully: flag)
            } else if self.userVoicePlayer === player {
                self.userVoicePlayer = nil
                self.isPlayingUserRecording = false
                if self.audioSessionMode == .playbackSpeech,
                   self.speechAudioPlayer?.isPlaying != true,
                   self.soundEffectPlayer?.isPlaying != true,
                   self.onboardingAmbientPlayer?.isPlaying != true {
                    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                    self.audioSessionMode = .unset
                }
            }
        }
    }

    private func handleAudioPlayerFinished(successfully: Bool) {
        stopPlaybackTickTimer()
        let shouldLoop = successfully && isLoopingPlayback && !activePlaybackFullText.isEmpty && activeComparisonStep == nil
        isSpeaking = false
        isPaused = false
        timeline.isPaused = false
        activeSpokenRange = nil
        if successfully {
            playbackElapsedSeconds = playbackTotalSeconds
            timeline.elapsedSeconds = playbackTotalSeconds
            timeline.progress = 1.0
        }
        if shouldLoop {
            if let player = speechAudioPlayer {
                player.currentTime = 0
                player.enableRate = true
                player.rate = max(0.5, min(2.0, activeSpeechRateMultiplier))
                player.prepareToPlay()
                if player.play() {
                    isSpeaking = true
                    playbackElapsedSeconds = 0
                    timeline.elapsedSeconds = 0
                    timeline.progress = 0
                    startPlaybackTickTimer()
                    return
                }
            }
        }
        if audioSessionMode == .playbackSpeech,
           soundEffectPlayer?.isPlaying != true,
           onboardingAmbientPlayer?.isPlaying != true,
           userVoicePlayer?.isPlaying != true {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            audioSessionMode = .unset
        }
    }
}

// MARK: - V52.0 Phoneme-Level Pronunciation Assessment Engine (% Score & Sound Error Diagnostics)

public enum PhonemeMatchQuality: String, Codable, Equatable, Sendable {
    case correct = "correct"
    case approximate = "approximate"
    case substituted = "substituted"
    case missing = "missing"

    public var isAccurate: Bool {
        self == .correct
    }

    public var statusLabel: String {
        switch self {
        case .correct: return "Chuẩn"
        case .approximate: return "Gần đúng"
        case .substituted: return "Sai âm"
        case .missing: return "Thiếu âm"
        }
    }
}

public enum PhonemeWordPosition: String, Codable, Equatable, Sendable {
    case initial = "Âm đầu"
    case vowel = "Nguyên âm"
    case medial = "Âm giữa"
    case finalSound = "Âm cuối"
}

public struct PhonemeEvaluationItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let wordIndex: Int
    public let targetWordToken: String
    public let symbol: String
    public let spokenSymbol: String?
    public let position: PhonemeWordPosition
    public let isStressed: Bool
    public let quality: PhonemeMatchQuality
    public let scorePercent: Int
    public let feedbackNote: String?

    public init(
        id: String,
        wordIndex: Int,
        targetWordToken: String,
        symbol: String,
        spokenSymbol: String?,
        position: PhonemeWordPosition,
        isStressed: Bool,
        quality: PhonemeMatchQuality,
        scorePercent: Int,
        feedbackNote: String?
    ) {
        self.id = id
        self.wordIndex = wordIndex
        self.targetWordToken = targetWordToken
        self.symbol = symbol
        self.spokenSymbol = spokenSymbol
        self.position = position
        self.isStressed = isStressed
        self.quality = quality
        self.scorePercent = scorePercent
        self.feedbackNote = feedbackNote
    }
}

public struct WordPronunciationBreakdown: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let targetWord: String
    public let spokenWord: String?
    public let targetIPA: String
    public let spokenIPA: String?
    public let accuracyPercent: Int
    public let phonemes: [PhonemeEvaluationItem]

    public init(
        id: String,
        targetWord: String,
        spokenWord: String?,
        targetIPA: String,
        spokenIPA: String?,
        accuracyPercent: Int,
        phonemes: [PhonemeEvaluationItem]
    ) {
        self.id = id
        self.targetWord = targetWord
        self.spokenWord = spokenWord
        self.targetIPA = targetIPA
        self.spokenIPA = spokenIPA
        self.accuracyPercent = accuracyPercent
        self.phonemes = phonemes
    }
}

public struct PronunciationAssessmentResult: Codable, Equatable, Sendable {
    public static let passingScorePercent: Int = 80

    public let targetText: String
    public let recognizedTranscript: String
    public let accent: PronunciationAccent
    public let accuracyPercent: Int
    public let passed: Bool
    public let gradeHeadline: String
    public let summaryAdvice: String
    public let targetIPADisplay: String
    public let spokenIPADisplay: String
    public let wordBreakdowns: [WordPronunciationBreakdown]
    public let allPhonemes: [PhonemeEvaluationItem]
    public let issueItems: [PhonemeEvaluationItem]

    public init(
        targetText: String,
        recognizedTranscript: String,
        accent: PronunciationAccent,
        accuracyPercent: Int,
        passed: Bool,
        gradeHeadline: String,
        summaryAdvice: String,
        targetIPADisplay: String,
        spokenIPADisplay: String,
        wordBreakdowns: [WordPronunciationBreakdown],
        allPhonemes: [PhonemeEvaluationItem],
        issueItems: [PhonemeEvaluationItem]
    ) {
        self.targetText = targetText
        self.recognizedTranscript = recognizedTranscript
        self.accent = accent
        self.accuracyPercent = accuracyPercent
        self.passed = passed
        self.gradeHeadline = gradeHeadline
        self.summaryAdvice = summaryAdvice
        self.targetIPADisplay = targetIPADisplay
        self.spokenIPADisplay = spokenIPADisplay
        self.wordBreakdowns = wordBreakdowns
        self.allPhonemes = allPhonemes
        self.issueItems = issueItems
    }
}

public enum PronunciationAssessmentEngine {

    private static let multiCharPhonemes: [String] = [
        "ɜːr", "ɑːr", "ɔːr", "ɪər", "eər", "ʊər",
        "eɪ", "aɪ", "ɔɪ", "aʊ", "oʊ", "əʊ", "ɪə", "eə", "ʊə",
        "iː", "uː", "ɑː", "ɔː", "ɜː",
        "tʃ", "dʒ"
    ]

    private static let singleCharVowels: Set<String> = [
        "ɪ", "e", "æ", "ʌ", "ɒ", "ʊ", "ə", "i", "u", "ɑ", "ɔ"
    ]

    private static let singleCharConsonants: Set<String> = [
        "p", "b", "t", "d", "k", "ɡ", "f", "v", "θ", "ð",
        "s", "z", "ʃ", "ʒ", "h", "m", "n", "ŋ", "l", "r", "w", "j"
    ]

    private static let commonSpokenWordIPAs: [String: (us: String, uk: String)] = [
        "the": ("ðə", "ðə"), "a": ("ə", "ə"), "an": ("æn", "æn"),
        "to": ("tuː", "tuː"), "of": ("ʌv", "ɒv"), "in": ("ɪn", "ɪn"),
        "on": ("ɑːn", "ɒn"), "at": ("æt", "æt"), "for": ("fɔːr", "fɔː"),
        "with": ("wɪð", "wɪð"), "wit": ("wɪt", "wɪt"), "is": ("ɪz", "ɪz"),
        "are": ("ɑːr", "ɑː"), "was": ("wʌz", "wɒz"), "be": ("biː", "biː"),
        "think": ("θɪŋk", "θɪŋk"), "sink": ("sɪŋk", "sɪŋk"), "tink": ("tɪŋk", "tɪŋk"),
        "thing": ("θɪŋ", "θɪŋ"), "sing": ("sɪŋ", "sɪŋ"), "tin": ("tɪn", "tɪn"),
        "thin": ("θɪn", "θɪn"), "three": ("θriː", "θriː"), "tree": ("triː", "triː"),
        "free": ("friː", "friː"), "they": ("ðeɪ", "ðeɪ"), "day": ("deɪ", "deɪ"),
        "say": ("seɪ", "seɪ"), "thank": ("θæŋk", "θæŋk"), "tank": ("tæŋk", "tæŋk"),
        "ship": ("ʃɪp", "ʃɪp"), "sheep": ("ʃiːp", "ʃiːp"), "sip": ("sɪp", "sɪp"),
        "sheet": ("ʃiːt", "ʃiːt"), "seat": ("siːt", "siːt"), "sit": ("sɪt", "sɪt"),
        "share": ("ʃer", "ʃeə"), "care": ("ker", "keə"), "chair": ("tʃer", "tʃeə"),
        "save": ("seɪv", "seɪv"), "shave": ("ʃeɪv", "ʃeɪv"), "same": ("seɪm", "seɪm"),
        "sale": ("seɪl", "seɪl"), "shell": ("ʃel", "ʃel"), "sell": ("sel", "sel"),
        "bill": ("bɪl", "bɪl"), "peel": ("piːl", "piːl"), "pill": ("pɪl", "pɪl"),
        "bell": ("bel", "bel"), "ball": ("bɔːl", "bɔːl"), "bin": ("bɪn", "bɪn"),
        "park": ("pɑːrk", "pɑːk"), "par": ("pɑːr", "pɑː"), "bark": ("bɑːrk", "bɑːk"),
        "pack": ("pæk", "pæk"), "back": ("bæk", "bæk"), "part": ("pɑːrt", "pɑːt"),
        "future": ("ˈfjuːtʃər", "ˈfjuːtʃə"), "furniture": ("ˈfɜːrnɪtʃər", "ˈfɜːnɪtʃə"),
        "further": ("ˈfɜːrðər", "ˈfɜːðə"), "light": ("laɪt", "laɪt"), "right": ("raɪt", "raɪt"),
        "night": ("naɪt", "naɪt"), "rice": ("raɪs", "raɪs"), "lice": ("laɪs", "laɪs"),
        "very": ("ˈveri", "ˈveri"), "berry": ("ˈberi", "ˈberi"), "ferry": ("ˈferi", "ˈferi"),
        "fine": ("faɪn", "faɪn"), "vine": ("vaɪn", "vaɪn"), "wine": ("waɪn", "waɪn"),
        "fast": ("fæst", "fɑːst"), "first": ("fɜːrst", "fɜːst"), "work": ("wɜːrk", "wɜːk"),
        "walk": ("wɔːk", "wɔːk"), "world": ("wɜːrld", "wɜːld"), "word": ("wɜːrd", "wɜːd"),
        "house": ("haʊs", "haʊs"), "how": ("haʊ", "haʊ"), "mouse": ("maʊs", "maʊs"),
        "water": ("ˈwɔːtər", "ˈwɔːtə"), "book": ("bʊk", "bʊk"), "boot": ("buːt", "buːt"),
        "food": ("fuːd", "fuːd"), "foot": ("fʊt", "fʊt"), "good": ("ɡʊd", "ɡʊd"),
        "computer": ("kəmˈpjuːtər", "kəmˈpjuːtə"), "artificial": ("ˌɑːrtɪˈfɪʃəl", "ˌɑːtɪˈfɪʃəl"),
        "intelligence": ("ɪnˈtelɪdʒəns", "ɪnˈtelɪdʒəns"), "schedule": ("ˈskedʒuːl", "ˈʃedjuːl")
    ]

    private static let homophoneEquivalents: [String: String] = [
        "write": "right", "sea": "see", "four": "for", "ate": "eight", "peace": "piece",
        "weather": "whether", "role": "roll", "brake": "break", "flour": "flower",
        "knew": "new", "wear": "where", "hear": "here", "sun": "son", "weak": "week",
        "wood": "would", "knight": "night", "pair": "pear", "mail": "male",
        "buy": "by", "no": "know", "one": "won", "eye": "i", "hour": "our",
        "meat": "meet", "steal": "steel", "wait": "weight"
    ]

    private static let finalObstruents: Set<String> = [
        "p", "t", "k", "b", "d", "ɡ", "f", "v", "θ", "ð", "s", "z", "ʃ", "ʒ", "tʃ", "dʒ"
    ]

    public struct ParsedPhoneme: Equatable, Sendable {
        public let symbol: String
        public let isVowel: Bool
        public let isStressed: Bool
    }

    public static func isVowelPhoneme(_ symbol: String) -> Bool {
        if singleCharVowels.contains(symbol) { return true }
        if symbol == "tʃ" || symbol == "dʒ" { return false }
        return multiCharPhonemes.contains(symbol)
    }

    /// Tách chuỗi IPA thành danh sách âm vị chuẩn theo thứ tự từ trái sang phải.
    public static func tokenizeIPAPhonemes(_ rawIPA: String) -> [ParsedPhoneme] {
        let formatted = IPAFormatter.format(rawIPA, includeSlashes: false)
            .replacingOccurrences(of: "·", with: " ")
            .replacingOccurrences(of: "(", with: "")
            .replacingOccurrences(of: ")", with: "")
        guard !formatted.isEmpty else { return [] }

        let chars = Array(formatted)
        var cursor = 0
        var pendingStress = false
        var tokens: [ParsedPhoneme] = []

        while cursor < chars.count {
            let ch = chars[cursor]
            if ch == "ˈ" || ch == "ˌ" {
                pendingStress = true
                cursor += 1
                continue
            }
            if ch.isWhitespace || ch == "-" || ch == "/" {
                cursor += 1
                continue
            }

            var matchedMulti: String? = nil
            for candidate in multiCharPhonemes {
                let cChars = Array(candidate)
                if cursor + cChars.count <= chars.count,
                   Array(chars[cursor..<(cursor + cChars.count)]) == cChars {
                    matchedMulti = candidate
                    cursor += cChars.count
                    break
                }
            }

            if let multi = matchedMulti {
                let vowel = isVowelPhoneme(multi)
                tokens.append(ParsedPhoneme(symbol: multi, isVowel: vowel, isStressed: pendingStress && vowel))
                if vowel { pendingStress = false }
                continue
            }

            let single = String(ch)
            if singleCharVowels.contains(single) {
                tokens.append(ParsedPhoneme(symbol: single, isVowel: true, isStressed: pendingStress))
                pendingStress = false
            } else if singleCharConsonants.contains(single) {
                tokens.append(ParsedPhoneme(symbol: single, isVowel: false, isStressed: false))
            } else if single == "g" {
                tokens.append(ParsedPhoneme(symbol: "ɡ", isVowel: false, isStressed: false))
            } else if single == "ɛ" {
                tokens.append(ParsedPhoneme(symbol: "e", isVowel: true, isStressed: pendingStress))
                pendingStress = false
            }
            cursor += 1
        }
        return tokens
    }

    /// Tìm hoặc suy luận phiên âm IPA cho một từ đơn tiếng Anh (ưu tiên dữ liệu từ vựng -> VerifiedIPALexicon -> bảng từ phổ biến -> quy tắc G2P tiếng Anh).
    public static func resolveWordTokenIPA(
        _ rawToken: String,
        accent: PronunciationAccent,
        explicitIPA: String? = nil
    ) -> String {
        let cleanToken = rawToken
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: .punctuationCharacters)
            .lowercased()
        guard !cleanToken.isEmpty else { return "" }

        if let explicitIPA, !explicitIPA.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let formatted = IPAFormatter.format(explicitIPA, includeSlashes: false)
            if !formatted.isEmpty && !formatted.contains(" ") {
                return formatted
            }
        }

        if let verified = VerifiedIPALexicon.lookup(word: cleanToken) {
            let picked = (accent == .uk)
                ? (!verified.uk.isEmpty ? verified.uk : verified.us)
                : (!verified.us.isEmpty ? verified.us : verified.uk)
            let formatted = IPAFormatter.format(picked, includeSlashes: false)
            if !formatted.isEmpty {
                return formatted
            }
        }

        if let common = commonSpokenWordIPAs[cleanToken] {
            return accent == .uk ? common.uk : common.us
        }

        return graphemeToIPA(cleanToken, accent: accent)
    }

    /// Bộ chuyển đổi chữ viết -> âm vị IPA dự phòng cho từ ngoài từ điển khi người học phát âm nhầm thành từ lạ.
    public static func graphemeToIPA(_ word: String, accent: PronunciationAccent = .us) -> String {
        let lower = word.lowercased().filter { $0.isLetter }
        guard !lower.isEmpty else { return "" }
        let chars = Array(lower)
        let n = chars.count
        let silentFinalE = n >= 4 && chars[n - 1] == "e" && !"aeiouy".contains(chars[n - 2]) && chars[n - 2] != "l"
        var i = 0
        var out = ""

        func slice(_ len: Int) -> String {
            guard i + len <= n else { return "" }
            return String(chars[i..<(i + len)])
        }

        while i < n {
            if i == n - 1 && silentFinalE {
                break
            }
            let s4 = slice(4)
            if s4 == "tion" { out += "ʃən"; i += 4; continue }
            if s4 == "sion" { out += "ʒən"; i += 4; continue }
            if s4 == "ture" { out += (accent == .uk ? "tʃə" : "tʃər"); i += 4; continue }

            let s3 = slice(3)
            if s3 == "igh" { out += "aɪ"; i += 3; continue }
            if s3 == "tch" { out += "tʃ"; i += 3; continue }
            if s3 == "dge" { out += "dʒ"; i += 3; continue }
            if s3 == "air" || s3 == "are" { out += (accent == .uk ? "eə" : "er"); i += 3; continue }
            if s3 == "ear" { out += (accent == .uk ? "ɪə" : "ɪər"); i += 3; continue }

            let s2 = slice(2)
            switch s2 {
            case "th": out += "θ"; i += 2; continue
            case "sh": out += "ʃ"; i += 2; continue
            case "ch": out += "tʃ"; i += 2; continue
            case "ph": out += "f"; i += 2; continue
            case "ng": out += "ŋ"; i += 2; continue
            case "nk": out += "ŋk"; i += 2; continue
            case "ck": out += "k"; i += 2; continue
            case "qu": out += "kw"; i += 2; continue
            case "wh": out += "w"; i += 2; continue
            case "wr": out += "r"; i += 2; continue
            case "kn": out += "n"; i += 2; continue
            case "ee", "ea": out += "iː"; i += 2; continue
            case "oo": out += "uː"; i += 2; continue
            case "ai", "ay": out += "eɪ"; i += 2; continue
            case "oa", "ow": out += (accent == .uk ? "əʊ" : "oʊ"); i += 2; continue
            case "ou": out += "aʊ"; i += 2; continue
            case "oi", "oy": out += "ɔɪ"; i += 2; continue
            case "au", "aw": out += "ɔː"; i += 2; continue
            case "ar": out += (accent == .uk ? "ɑː" : "ɑːr"); i += 2; continue
            case "or": out += (accent == .uk ? "ɔː" : "ɔːr"); i += 2; continue
            case "er", "ir", "ur":
                let isEnd = (i + 2 == n)
                out += isEnd ? (accent == .uk ? "ə" : "ər") : (accent == .uk ? "ɜː" : "ɜːr")
                i += 2
                continue
            default: break
            }

            let c = chars[i]
            // Doubling consonants (ll, ss, tt, pp, mm, nn, ff, dd, bb, gg) -> single phoneme
            if i + 1 < n && chars[i + 1] == c && !"aeiou".contains(c) {
                i += 1
                continue
            }

            let nextIsFinalMagicE = silentFinalE && (i + 2 == n - 1)
            switch c {
            case "a": out += nextIsFinalMagicE ? "eɪ" : "æ"
            case "e": out += (i == n - 1) ? "i" : (nextIsFinalMagicE ? "iː" : "e")
            case "i", "y": out += (nextIsFinalMagicE || (c == "y" && n <= 3)) ? "aɪ" : (c == "y" && i == 0 ? "j" : "ɪ")
            case "o": out += nextIsFinalMagicE ? (accent == .uk ? "əʊ" : "oʊ") : (accent == .uk ? "ɒ" : "ɑː")
            case "u": out += nextIsFinalMagicE ? "juː" : "ʌ"
            case "c":
                let nextCh = (i + 1 < n) ? chars[i + 1] : " "
                out += ("eiy".contains(nextCh)) ? "s" : "k"
            case "g":
                let nextCh = (i + 1 < n) ? chars[i + 1] : " "
                out += ("eiy".contains(nextCh)) ? "dʒ" : "ɡ"
            case "j": out += "dʒ"
            case "q": out += "k"
            case "x": out += "ks"
            case "p", "b", "t", "d", "k", "f", "v", "s", "z", "h", "m", "n", "l", "r", "w":
                out += String(c)
            default: break
            }
            i += 1
        }
        return out
    }

    /// Đánh giá toàn diện phát âm của người dùng cho từ hoặc cụm từ:
    /// - Chấm điểm chính xác từ `0% – 100%`.
    /// - Chỉ rõ từng âm vị IPA đúng / gần đúng / sai / thiếu âm cuối kèm hướng dẫn sửa khẩu hình tiếng Việt.
    public static func assess(
        targetWord: String,
        targetIPA: String? = nil,
        ipaUK: String? = nil,
        ipaUS: String? = nil,
        recognizedTranscript: String,
        segments: [SpeechRecognizedSegment] = [],
        alternativeTranscripts: [String] = [],
        accent: PronunciationAccent = .us,
        acousticMetrics: VoiceAcousticMetrics? = nil
    ) -> PronunciationAssessmentResult {
        let trimmedTarget = targetWord.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSpoken = recognizedTranscript.trimmingCharacters(in: .whitespacesAndNewlines)

        let rawPhraseIPA: String = {
            if accent == .uk, let uk = ipaUK?.trimmingCharacters(in: .whitespacesAndNewlines), !uk.isEmpty {
                return uk
            }
            if accent == .us, let us = ipaUS?.trimmingCharacters(in: .whitespacesAndNewlines), !us.isEmpty {
                return us
            }
            if let targetIPA, !targetIPA.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return targetIPA
            }
            if let verified = VerifiedIPALexicon.lookup(word: trimmedTarget) {
                let picked = accent == .uk
                    ? (!verified.uk.isEmpty ? verified.uk : verified.us)
                    : (!verified.us.isEmpty ? verified.us : verified.uk)
                if !picked.isEmpty { return picked }
            }
            return ""
        }()

        let targetWords = splitCleanWords(trimmedTarget)
        let phraseIPAFormatted = IPAFormatter.format(rawPhraseIPA, includeSlashes: false)
        let explicitSpaceIPAParts = phraseIPAFormatted
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        let targetWordIPAs: [String] = targetWords.enumerated().map { idx, tok in
            if targetWords.count == 1 && !phraseIPAFormatted.isEmpty {
                return phraseIPAFormatted
            }
            if explicitSpaceIPAParts.count == targetWords.count {
                return explicitSpaceIPAParts[idx]
            }
            return resolveWordTokenIPA(tok, accent: accent, explicitIPA: nil)
        }
        let targetIPADisplay = IPAFormatter.format(targetWordIPAs.joined(separator: " "), includeSlashes: true)
        let quietAdvice = acousticMetrics?.isTooQuiet == true
            ? " · Âm lượng hơi nhỏ — hãy đưa micro gần miệng hơn"
            : ""
        var seenTokenSequences: Set<[String]> = []
        let candidates = ([trimmedSpoken] + alternativeTranscripts).compactMap { transcript -> (String, [String])? in
            let tokens = splitCleanWords(transcript)
            guard !tokens.isEmpty, seenTokenSequences.insert(tokens).inserted else { return nil }
            return (transcript, tokens)
        }

        guard !candidates.isEmpty else {
            var missingBreakdowns: [WordPronunciationBreakdown] = []
            var allMissing: [PhonemeEvaluationItem] = []
            for (wIdx, tok) in targetWords.enumerated() {
                let ipa = targetWordIPAs[wIdx]
                let parsed = tokenizeIPAPhonemes(ipa)
                let items = parsed.enumerated().map { pIdx, p in
                    let pos = classifyPosition(index: pIdx, count: parsed.count, isVowel: p.isVowel)
                    return PhonemeEvaluationItem(
                        id: "w\(wIdx)_p\(pIdx)_\(p.symbol)",
                        wordIndex: wIdx,
                        targetWordToken: tok,
                        symbol: p.symbol,
                        spokenSymbol: nil,
                        position: pos,
                        isStressed: p.isStressed,
                        quality: .missing,
                        scorePercent: 0,
                        feedbackNote: missingSoundTip(symbol: p.symbol, position: pos, word: tok)
                    )
                }
                allMissing.append(contentsOf: items)
                missingBreakdowns.append(
                    WordPronunciationBreakdown(
                        id: "wb_\(wIdx)_\(tok)",
                        targetWord: tok,
                        spokenWord: nil,
                        targetIPA: "/\(ipa)/",
                        spokenIPA: nil,
                        accuracyPercent: 0,
                        phonemes: items
                    )
                )
            }
            return PronunciationAssessmentResult(
                targetText: trimmedTarget,
                recognizedTranscript: "",
                accent: accent,
                accuracyPercent: 0,
                passed: false,
                gradeHeadline: "Chưa nhận được giọng nói (0%)",
                summaryAdvice: "Hãy nhấn nút Micro và đọc to, rõ từ \"\(trimmedTarget)\" sát micro hơn." + quietAdvice,
                targetIPADisplay: targetIPADisplay,
                spokenIPADisplay: "—",
                wordBreakdowns: missingBreakdowns,
                allPhonemes: allMissing,
                issueItems: allMissing
            )
        }

        // Only the primary transcript has recognition confidences. Rank each candidate on phonemes first.
        var bestCandidate = (
            transcript: "",
            window: [String](),
            extraWordCount: 0,
            isSentenceContext: false,
            score: -1
        )
        for (candidate, spokenTokens) in candidates {
            let window = selectBestTokenWindow(
                spokenTokens: spokenTokens,
                targetWords: targetWords,
                targetWordIPAs: targetWordIPAs,
                accent: accent
            )
            let extraWordCount = max(0, spokenTokens.count - window.count)
            let isSentenceContext = spokenTokens.count >= targetWords.count + 2
                && containsEquivalentSequence(spokenTokens, targetWords)
            let evaluated = evaluateAlignedWindow(
                targetWords: targetWords,
                targetWordIPAs: targetWordIPAs,
                spokenWindow: window,
                segments: [],
                extraSpokenTokensCount: extraWordCount,
                isFullSentenceContext: isSentenceContext,
                accent: accent,
                acousticMetrics: acousticMetrics
            )
            if evaluated.score > bestCandidate.score {
                bestCandidate = (candidate, window, extraWordCount, isSentenceContext, evaluated.score)
            }
        }

        let chosen = evaluateAlignedWindow(
            targetWords: targetWords,
            targetWordIPAs: targetWordIPAs,
            spokenWindow: bestCandidate.window,
            segments: bestCandidate.transcript == trimmedSpoken ? segments : [],
            extraSpokenTokensCount: bestCandidate.extraWordCount,
            isFullSentenceContext: bestCandidate.isSentenceContext,
            accent: accent,
            acousticMetrics: acousticMetrics
        )
        let issues = chosen.allPhonemes.filter { $0.quality != .correct }
        let passed = chosen.score >= PronunciationAssessmentResult.passingScorePercent
        let spokenIPA = IPAFormatter.format(chosen.spokenIPAs.joined(separator: " "), includeSlashes: true)
        let spokenIPADisplay = spokenIPA.isEmpty ? "—" : spokenIPA

        let headline: String
        if chosen.score >= 90 {
            headline = "Phát âm rất chuẩn"
        } else if chosen.score >= PronunciationAssessmentResult.passingScorePercent {
            headline = "Đạt yêu cầu"
        } else if chosen.score >= 70 {
            headline = "Gần đúng, thử lại nhé"
        } else if chosen.score >= 45 {
            headline = "Cần chỉnh lại vài âm"
        } else {
            headline = "Chưa nghe rõ, thử lại nhé"
        }

        let summaryAdvice: String
        if issues.isEmpty {
            summaryAdvice = "Rõ đầy đủ các âm"
        } else {
            let highlightedSymbols = issues.prefix(3).map { "/\($0.symbol)/" }
            summaryAdvice = "Chú ý âm " + highlightedSymbols.joined(separator: ", ")
        }

        return PronunciationAssessmentResult(
            targetText: trimmedTarget,
            recognizedTranscript: trimmedSpoken.isEmpty
                ? bestCandidate.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                : trimmedSpoken,
            accent: accent,
            accuracyPercent: chosen.score,
            passed: passed,
            gradeHeadline: headline,
            summaryAdvice: summaryAdvice + quietAdvice,
            targetIPADisplay: targetIPADisplay,
            spokenIPADisplay: spokenIPADisplay,
            wordBreakdowns: chosen.breakdowns,
            allPhonemes: chosen.allPhonemes,
            issueItems: issues
        )
    }

    // MARK: - Internal Alignment & Phonetic Feature Scoring

    private static func splitCleanWords(_ text: String) -> [String] {
        text.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'-")).inverted)
            .map { $0.trimmingCharacters(in: .punctuationCharacters) }
            .filter { !$0.isEmpty }
    }

    private static func arePhoneticallyEquivalent(_ lhs: String, _ rhs: String) -> Bool {
        (homophoneEquivalents[lhs] ?? lhs) == (homophoneEquivalents[rhs] ?? rhs)
    }

    private static func containsEquivalentSequence(_ haystack: [String], _ needle: [String]) -> Bool {
        guard !needle.isEmpty, haystack.count >= needle.count else { return false }
        for start in 0...(haystack.count - needle.count) {
            if haystack[start..<(start + needle.count)].elementsEqual(needle, by: arePhoneticallyEquivalent) {
                return true
            }
        }
        return false
    }

    private static func selectBestTokenWindow(
        spokenTokens: [String],
        targetWords: [String],
        targetWordIPAs: [String],
        accent: PronunciationAccent
    ) -> [String] {
        guard spokenTokens.count > targetWords.count, !targetWords.isEmpty else {
            return spokenTokens
        }
        if let exactStart = (0...(spokenTokens.count - targetWords.count)).first(where: {
            spokenTokens[$0..<($0 + targetWords.count)].elementsEqual(targetWords, by: arePhoneticallyEquivalent)
        }) {
            return Array(spokenTokens[exactStart..<(exactStart + targetWords.count)])
        }

        var bestSlice = Array(spokenTokens.prefix(targetWords.count))
        var bestScore = -1.0
        for start in 0...(spokenTokens.count - targetWords.count) {
            let slice = Array(spokenTokens[start..<(start + targetWords.count)])
            var sum = 0.0
            for idx in 0..<targetWords.count {
                let tPhonemes = tokenizeIPAPhonemes(targetWordIPAs[idx]).map(\.symbol)
                let sPhonemes = tokenizeIPAPhonemes(resolveWordTokenIPA(slice[idx], accent: accent)).map(\.symbol)
                sum += quickSequenceSimilarity(tPhonemes, sPhonemes)
            }
            if sum > bestScore {
                bestScore = sum
                bestSlice = slice
            }
        }
        return bestSlice
    }

    private static func quickSequenceSimilarity(_ a: [String], _ b: [String]) -> Double {
        guard !a.isEmpty, !b.isEmpty else { return 0 }
        let aligned = alignPhonemes(target: a, spoken: b)
        let total = aligned.pairs.reduce(0.0) { acc, pair in
            guard let t = pair.target else { return acc }
            guard let s = pair.spoken else { return acc }
            return acc + phonemeSimilarity(t, s)
        }
        return total / Double(max(a.count, b.count))
    }

    private static func evaluateAlignedWindow(
        targetWords: [String],
        targetWordIPAs: [String],
        spokenWindow: [String],
        segments: [SpeechRecognizedSegment],
        extraSpokenTokensCount: Int,
        isFullSentenceContext: Bool,
        accent: PronunciationAccent,
        acousticMetrics: VoiceAcousticMetrics?
    ) -> (spokenIPAs: [String], breakdowns: [WordPronunciationBreakdown], allPhonemes: [PhonemeEvaluationItem], score: Int) {
        var breakdowns: [WordPronunciationBreakdown] = []
        var allItems: [PhonemeEvaluationItem] = []
        var spokenIPAs: [String] = []
        var weightedScoreSum = 0.0
        var weightTotal = 0.0
        var extraInsertedPhonemes = 0
        let hasWeakEnding = acousticMetrics.map {
            $0.voicedDurationSeconds >= 0.18 && $0.trailingConsonantEnergyRatio < 0.12
        } ?? false

        let pairedSpokenByWordIndex: [Int: String] = mapSpokenTokensToTargetWords(
            targetWords: targetWords,
            spokenTokens: spokenWindow,
            targetWordIPAs: targetWordIPAs,
            accent: accent
        )

        for (wIdx, targetTok) in targetWords.enumerated() {
            let tIPA = targetWordIPAs[wIdx]
            let parsedTarget = tokenizeIPAPhonemes(tIPA)
            let matchedSpokenWord = pairedSpokenByWordIndex[wIdx]
            let sIPA: String = {
                guard let sp = matchedSpokenWord else { return "" }
                if arePhoneticallyEquivalent(sp, targetTok) { return tIPA }
                return resolveWordTokenIPA(sp, accent: accent)
            }()
            if !sIPA.isEmpty { spokenIPAs.append(sIPA) }
            let parsedSpoken = tokenizeIPAPhonemes(sIPA)

            let segmentConfidence: Double? = {
                guard let sp = matchedSpokenWord else { return nil }
                if let seg = segments.first(where: { $0.substring.lowercased().trimmingCharacters(in: .punctuationCharacters) == sp }),
                   seg.confidence > 0 {
                    return seg.confidence
                }
                return nil
            }()

            let alignment = alignPhonemes(
                target: parsedTarget.map(\.symbol),
                spoken: parsedSpoken.map(\.symbol)
            )
            extraInsertedPhonemes += alignment.extraSpokenCount

            var wordItems: [PhonemeEvaluationItem] = []
            var wordWeightedSum = 0.0
            var wordWeightTotal = 0.0
            var targetCursor = 0

            for pair in alignment.pairs {
                guard let targetSym = pair.target else { continue }
                let meta = parsedTarget[targetCursor]
                let pos = classifyPosition(index: targetCursor, count: parsedTarget.count, isVowel: meta.isVowel)
                let weight: Double = meta.isStressed ? 1.25 : (pos == .finalSound || pos == .initial ? 1.1 : 1.0)

                let item: PhonemeEvaluationItem
                if let spokenSym = pair.spoken {
                    let sim = phonemeSimilarity(targetSym, spokenSym)
                    if sim >= 0.96 {
                        if let conf = segmentConfidence, conf < 0.52 {
                            let confScore = max(68, min(84, Int((conf * 135.0).rounded())))
                            item = PhonemeEvaluationItem(
                                id: "w\(wIdx)_p\(targetCursor)_\(targetSym)",
                                wordIndex: wIdx,
                                targetWordToken: targetTok,
                                symbol: targetSym,
                                spokenSymbol: spokenSym,
                                position: pos,
                                isStressed: meta.isStressed,
                                quality: .approximate,
                                scorePercent: confScore,
                                feedbackNote: unclearArticulationTip(symbol: targetSym, position: pos)
                            )
                        } else {
                            let exactScore: Int = {
                                if let conf = segmentConfidence, conf > 0 {
                                    return max(88, min(100, Int((86.0 + conf * 14.0).rounded())))
                                }
                                return 100
                            }()
                            let weakFinalConsonant = hasWeakEnding
                                && wIdx == targetWords.count - 1
                                && targetCursor == parsedTarget.count - 1
                                && finalObstruents.contains(targetSym)
                            item = PhonemeEvaluationItem(
                                id: "w\(wIdx)_p\(targetCursor)_\(targetSym)",
                                wordIndex: wIdx,
                                targetWordToken: targetTok,
                                symbol: targetSym,
                                spokenSymbol: spokenSym,
                                position: pos,
                                isStressed: meta.isStressed,
                                quality: weakFinalConsonant ? .approximate : .correct,
                                scorePercent: weakFinalConsonant ? 78 : exactScore,
                                feedbackNote: weakFinalConsonant ? "Âm cuối hơi mờ — nhớ bật nhẹ âm cuối" : nil
                            )
                        }
                    } else if sim >= 0.52 {
                        let approxScore = Int((sim * 100.0).rounded())
                        item = PhonemeEvaluationItem(
                            id: "w\(wIdx)_p\(targetCursor)_\(targetSym)",
                            wordIndex: wIdx,
                            targetWordToken: targetTok,
                            symbol: targetSym,
                            spokenSymbol: spokenSym,
                            position: pos,
                            isStressed: meta.isStressed,
                            quality: .approximate,
                            scorePercent: approxScore,
                            feedbackNote: substitutionTip(target: targetSym, spoken: spokenSym, position: pos, word: targetTok)
                        )
                    } else {
                        let subScore = Int((sim * 75.0).rounded())
                        item = PhonemeEvaluationItem(
                            id: "w\(wIdx)_p\(targetCursor)_\(targetSym)",
                            wordIndex: wIdx,
                            targetWordToken: targetTok,
                            symbol: targetSym,
                            spokenSymbol: spokenSym,
                            position: pos,
                            isStressed: meta.isStressed,
                            quality: .substituted,
                            scorePercent: subScore,
                            feedbackNote: substitutionTip(target: targetSym, spoken: spokenSym, position: pos, word: targetTok)
                        )
                    }
                } else {
                    item = PhonemeEvaluationItem(
                        id: "w\(wIdx)_p\(targetCursor)_\(targetSym)",
                        wordIndex: wIdx,
                        targetWordToken: targetTok,
                        symbol: targetSym,
                        spokenSymbol: nil,
                        position: pos,
                        isStressed: meta.isStressed,
                        quality: .missing,
                        scorePercent: 0,
                        feedbackNote: missingSoundTip(symbol: targetSym, position: pos, word: targetTok)
                    )
                }

                wordItems.append(item)
                wordWeightedSum += Double(item.scorePercent) * weight
                wordWeightTotal += weight
                weightedScoreSum += Double(item.scorePercent) * weight
                weightTotal += weight
                targetCursor += 1
            }

            let wordScore = wordWeightTotal > 0 ? Int((wordWeightedSum / wordWeightTotal).rounded()) : (matchedSpokenWord == targetTok ? 100 : 0)
            allItems.append(contentsOf: wordItems)
            breakdowns.append(
                WordPronunciationBreakdown(
                    id: "wb_\(wIdx)_\(targetTok)",
                    targetWord: targetTok,
                    spokenWord: matchedSpokenWord,
                    targetIPA: "/\(tIPA)/",
                    spokenIPA: sIPA.isEmpty ? nil : "/\(sIPA)/",
                    accuracyPercent: max(0, min(100, wordScore)),
                    phonemes: wordItems
                )
            )
        }

        var rawOverall = weightTotal > 0 ? (weightedScoreSum / weightTotal) : 0.0
        if extraInsertedPhonemes > 0 {
            let insertionPenalty = min(24.0, Double(extraInsertedPhonemes) * 6.0)
            rawOverall = max(0.0, rawOverall - insertionPenalty)
        }
        if !isFullSentenceContext && extraSpokenTokensCount > 0 {
            let extraWordPenalty = min(18.0, Double(extraSpokenTokensCount) * 5.0)
            rawOverall = max(0.0, rawOverall - extraWordPenalty)
        }
        let finalScore = max(0, min(100, Int(rawOverall.rounded())))
        return (spokenIPAs, breakdowns, allItems, finalScore)
    }

    private static func mapSpokenTokensToTargetWords(
        targetWords: [String],
        spokenTokens: [String],
        targetWordIPAs: [String],
        accent: PronunciationAccent
    ) -> [Int: String] {
        guard !targetWords.isEmpty, !spokenTokens.isEmpty else { return [:] }
        if targetWords.count == 1 && spokenTokens.count == 1 {
            return [0: spokenTokens[0]]
        }
        let m = targetWords.count
        let k = spokenTokens.count
        var dp = Array(repeating: Array(repeating: -999.0, count: k + 1), count: m + 1)
        dp[0][0] = 0.0
        for i in 0...m {
            for j in 0...k {
                guard dp[i][j] > -900 else { continue }
                if i < m {
                    dp[i + 1][j] = max(dp[i + 1][j], dp[i][j] - 0.6)
                }
                if j < k {
                    dp[i][j + 1] = max(dp[i][j + 1], dp[i][j] - 0.4)
                }
                if i < m && j < k {
                    let sim: Double
                    if arePhoneticallyEquivalent(targetWords[i], spokenTokens[j]) {
                        sim = 1.2
                    } else {
                        let tp = tokenizeIPAPhonemes(targetWordIPAs[i]).map(\.symbol)
                        let sp = tokenizeIPAPhonemes(resolveWordTokenIPA(spokenTokens[j], accent: accent)).map(\.symbol)
                        sim = quickSequenceSimilarity(tp, sp)
                    }
                    dp[i + 1][j + 1] = max(dp[i + 1][j + 1], dp[i][j] + sim)
                }
            }
        }
        var mapping: [Int: String] = [:]
        var i = m, j = k
        while i > 0 || j > 0 {
            if i > 0 && j > 0 {
                let sim: Double = arePhoneticallyEquivalent(targetWords[i - 1], spokenTokens[j - 1])
                    ? 1.2
                    : quickSequenceSimilarity(
                        tokenizeIPAPhonemes(targetWordIPAs[i - 1]).map(\.symbol),
                        tokenizeIPAPhonemes(resolveWordTokenIPA(spokenTokens[j - 1], accent: accent)).map(\.symbol)
                    )
                if abs(dp[i][j] - (dp[i - 1][j - 1] + sim)) < 1e-6 {
                    mapping[i - 1] = spokenTokens[j - 1]
                    i -= 1
                    j -= 1
                    continue
                }
            }
            if i > 0 && abs(dp[i][j] - (dp[i - 1][j] - 0.6)) < 1e-6 {
                i -= 1
            } else if j > 0 {
                j -= 1
            } else {
                break
            }
        }
        return mapping
    }

    private static func alignPhonemes(
        target: [String],
        spoken: [String]
    ) -> (pairs: [(target: String?, spoken: String?)], extraSpokenCount: Int) {
        let m = target.count
        let n = spoken.count
        if m == 0 { return ([], n) }
        if n == 0 { return (target.map { ($0, nil) }, 0) }

        let gapPenalty = -0.38
        var score = Array(repeating: Array(repeating: 0.0, count: n + 1), count: m + 1)
        var trace = Array(repeating: Array(repeating: 0, count: n + 1), count: m + 1) // 1=diag, 2=up(del), 3=left(ins)

        for i in 1...m {
            score[i][0] = Double(i) * gapPenalty
            trace[i][0] = 2
        }
        for j in 1...n {
            score[0][j] = Double(j) * gapPenalty
            trace[0][j] = 3
        }

        for i in 1...m {
            for j in 1...n {
                let sim = phonemeSimilarity(target[i - 1], spoken[j - 1])
                let matchReward = (sim * 1.45) - 0.45
                let diag = score[i - 1][j - 1] + matchReward
                let up = score[i - 1][j] + gapPenalty
                let left = score[i][j - 1] + gapPenalty

                if diag >= up && diag >= left {
                    score[i][j] = diag
                    trace[i][j] = 1
                } else if up >= left {
                    score[i][j] = up
                    trace[i][j] = 2
                } else {
                    score[i][j] = left
                    trace[i][j] = 3
                }
            }
        }

        var reversedPairs: [(target: String?, spoken: String?)] = []
        var extraSpoken = 0
        var i = m, j = n
        while i > 0 || j > 0 {
            let move = trace[i][j]
            if i > 0 && j > 0 && move == 1 {
                reversedPairs.append((target[i - 1], spoken[j - 1]))
                i -= 1
                j -= 1
            } else if i > 0 && (j == 0 || move == 2) {
                reversedPairs.append((target[i - 1], nil))
                i -= 1
            } else if j > 0 {
                extraSpoken += 1
                j -= 1
            }
        }
        return (reversedPairs.reversed(), extraSpoken)
    }

    public static func phonemeSimilarity(_ a: String, _ b: String) -> Double {
        if a == b { return 1.0 }
        let equivalentPairs: Set<String> = [
            "oʊ|əʊ", "əʊ|oʊ", "ɜːr|ɜː", "ɜː|ɜːr", "ɑː|ɑ", "ɑ|ɑː", "ɔː|ɔ", "ɔ|ɔː",
            "iː|i", "i|iː", "uː|u", "u|uː"
        ]
        if equivalentPairs.contains("\(a)|\(b)") { return 0.97 }

        let closeConfusions: [String: Double] = [
            "θ|t": 0.62, "t|θ": 0.62, "θ|s": 0.60, "s|θ": 0.60, "θ|f": 0.58, "f|θ": 0.58, "θ|ð": 0.72, "ð|θ": 0.72,
            "ð|d": 0.64, "d|ð": 0.64, "ð|z": 0.60, "z|ð": 0.60, "ð|v": 0.56, "v|ð": 0.56,
            "ʃ|s": 0.64, "s|ʃ": 0.64, "ʃ|tʃ": 0.68, "tʃ|ʃ": 0.68, "ʒ|z": 0.62, "z|ʒ": 0.62, "dʒ|tʃ": 0.70, "tʃ|dʒ": 0.70,
            "dʒ|z": 0.55, "z|dʒ": 0.55, "p|b": 0.70, "b|p": 0.70, "t|d": 0.70, "d|t": 0.70,
            "k|ɡ": 0.70, "ɡ|k": 0.70, "f|v": 0.70, "v|f": 0.70, "s|z": 0.72, "z|s": 0.72,
            "l|r": 0.58, "r|l": 0.58, "n|ŋ": 0.66, "ŋ|n": 0.66, "m|n": 0.62, "n|m": 0.62,
            "v|b": 0.58, "b|v": 0.58, "v|w": 0.60, "w|v": 0.60,
            "iː|ɪ": 0.68, "ɪ|iː": 0.68, "uː|ʊ": 0.68, "ʊ|uː": 0.68,
            "e|æ": 0.66, "æ|e": 0.66, "e|ɪ": 0.60, "ɪ|e": 0.60,
            "e|eɪ": 0.66, "eɪ|e": 0.66, "eə|e": 0.68, "e|eə": 0.68, "eə|eɪ": 0.62, "eɪ|eə": 0.62,
            "ɑː|ʌ": 0.65, "ʌ|ɑː": 0.65, "ɒ|ɔː": 0.72, "ɔː|ɒ": 0.72, "ɑː|ɒ": 0.74, "ɒ|ɑː": 0.74,
            "oʊ|ɔː": 0.65, "ɔː|oʊ": 0.65, "əʊ|ɔː": 0.65, "ɔː|əʊ": 0.65,
            "ə|ʌ": 0.76, "ʌ|ə": 0.76, "ə|ɪ": 0.66, "ɪ|ə": 0.66,
            "ɑːr|ɑː": 0.76, "ɑː|ɑːr": 0.76, "ɔːr|ɔː": 0.76, "ɔː|ɔːr": 0.76
        ]
        if let mapped = closeConfusions["\(a)|\(b)"] {
            return mapped
        }
        if isVowelPhoneme(a) && isVowelPhoneme(b) {
            return 0.36
        }
        if !isVowelPhoneme(a) && !isVowelPhoneme(b) {
            return 0.20
        }
        return 0.0
    }

    private static func classifyPosition(index: Int, count: Int, isVowel: Bool) -> PhonemeWordPosition {
        if isVowel { return .vowel }
        if index == 0 { return .initial }
        if index == count - 1 { return .finalSound }
        return .medial
    }

    private static func articulationHint(for symbol: String) -> String {
        switch symbol {
        case "θ": return "đặt nhẹ đầu lưỡi giữa hai răng và đẩy hơi êm"
        case "ð": return "đặt đầu lưỡi giữa hai răng và rung nhẹ cổ họng"
        case "ʃ": return "chu nhẹ môi và đẩy hơi mềm"
        case "ʒ": return "chu nhẹ môi và rung dây thanh"
        case "tʃ": return "chạm lưỡi lên vòm miệng rồi bật hơi dứt khoát"
        case "dʒ": return "bật âm hữu thanh từ vòm miệng"
        case "r": return "cong nhẹ đầu lưỡi vào trong, không chạm lợi trên"
        case "l": return "chạm đầu lưỡi vào lợi ngay sau răng cửa trên"
        case "ŋ": return "nâng cuống lưỡi để ngân âm mũi"
        case "v": return "chạm nhẹ răng trên vào môi dưới và rung giọng"
        case "f": return "chạm nhẹ răng trên vào môi dưới và thổi hơi"
        case "p", "t", "k": return "bật rõ âm /\(symbol)/"
        case "b", "d", "ɡ": return "phát rõ âm /\(symbol)/"
        case "s", "z": return "xì hơi mảnh qua kẽ răng"
        case "iː": return "mở khóe miệng và ngân dài âm /iː/"
        case "ɪ": return "đọc âm /ɪ/ ngắn, thả lỏng môi"
        case "uː": return "tròn môi và ngân dài âm /uː/"
        case "ʊ": return "hơi tròn môi, đọc ngắn âm /ʊ/"
        case "æ": return "hạ rộng hàm dưới để mở âm /æ/"
        case "ɜː", "ɜːr": return "giữ lưỡi giữa khoang miệng, ngân âm /ɜː/"
        case "eɪ", "aɪ", "ɔɪ", "aʊ", "oʊ", "əʊ": return "lướt trọn nguyên âm đôi /\(symbol)/"
        default: return "phát âm rõ âm /\(symbol)/"
        }
    }

    private static func missingSoundTip(symbol: String, position: PhonemeWordPosition, word: String) -> String {
        let guide = articulationHint(for: symbol)
        if position == .finalSound {
            return "Thiếu âm cuối /\(symbol)/ — \(guide)."
        }
        return "Thiếu âm /\(symbol)/ — \(guide)."
    }

    private static func substitutionTip(target: String, spoken: String, position: PhonemeWordPosition, word: String) -> String {
        let guide = articulationHint(for: target)
        return "Âm /\(target)/ nghe giống /\(spoken)/ — \(guide)."
    }

    private static func unclearArticulationTip(symbol: String, position: PhonemeWordPosition) -> String {
        "Âm /\(symbol)/ chưa rõ — \(articulationHint(for: symbol))."
    }
}

/// Safe non-MainActor audio tap helper that writes temporary WAV preview using the hardware buffer's
/// native format and converts multi-channel/incompatible buffers to mono Float32 PCM before feeding SFSpeechRecognizer.
private final class WAVTapCapture: @unchecked Sendable {
    private let lock = NSLock()
    private let outputURL: URL
    private var audioFile: AVAudioFile?
    private var converter: AVAudioConverter?
    private var speechFormat: AVAudioFormat?
    private struct EnergyFrame {
        var sampleFrames = 0
        var energy = 0.0
        var differenceEnergy = 0.0
    }

    private var capturedFrames: Int64 = 0
    private var finished = false
    private var sampleRate = 0.0
    private var framesPerWindow = 0
    private var previousSamples: [Double] = []
    private var currentFrame = EnergyFrame()
    private var voicedFrames: [EnergyFrame] = []
    private var analyzedFrameCount = 0
    private var analyzedSampleFrames = 0
    private var totalEnergy = 0.0
    private var peakAmplitude = 0.0

    init(outputURL: URL) {
        self.outputURL = outputURL
    }

    func writeAndForward(buffer: AVAudioPCMBuffer, to request: SFSpeechAudioBufferRecognitionRequest) {
        lock.lock()
        defer { lock.unlock() }
        guard !finished, buffer.frameLength > 0 else { return }

        capture(buffer)
        request.append(convertedMonoBufferIfNeeded(from: buffer) ?? buffer)
    }

    func writeOnly(buffer: AVAudioPCMBuffer) {
        lock.lock()
        defer { lock.unlock() }
        guard !finished, buffer.frameLength > 0 else { return }

        capture(buffer)
    }

    private func capture(_ buffer: AVAudioPCMBuffer) {
        let stride = buffer.stride
        if let samples = buffer.floatChannelData {
            measure(buffer) { channel, frame in
                Double(samples[channel][frame * stride])
            }
        } else if let samples = buffer.int16ChannelData {
            measure(buffer) { channel, frame in
                Double(samples[channel][frame * stride]) / 32_768
            }
        }

        if audioFile == nil {
            audioFile = try? AVAudioFile(
                forWriting: outputURL,
                settings: buffer.format.settings,
                commonFormat: buffer.format.commonFormat,
                interleaved: buffer.format.isInterleaved
            )
        }
        if let file = audioFile {
            do {
                try file.write(from: buffer)
                capturedFrames += Int64(buffer.frameLength)
            } catch {
                // Non-fatal: still count frames handled cleanly
            }
        }
    }

    private func measure(_ buffer: AVAudioPCMBuffer, sampleAt: (Int, Int) -> Double) {
        let channelCount = Int(buffer.format.channelCount)
        guard channelCount > 0, buffer.format.sampleRate.isFinite, buffer.format.sampleRate > 0 else { return }
        if framesPerWindow == 0 {
            sampleRate = buffer.format.sampleRate
            framesPerWindow = max(1, Int((sampleRate * 0.02).rounded()))
            previousSamples = Array(repeating: 0, count: channelCount)
        }
        guard sampleRate == buffer.format.sampleRate, previousSamples.count == channelCount else { return }

        for frame in 0..<Int(buffer.frameLength) {
            var energy = 0.0
            var differenceEnergy = 0.0
            for channel in 0..<channelCount {
                let sample = sampleAt(channel, frame)
                let amplitude = sample.isFinite ? sample : 0
                let difference = amplitude - previousSamples[channel]
                previousSamples[channel] = amplitude
                energy += amplitude * amplitude
                differenceEnergy += difference * difference
                peakAmplitude = max(peakAmplitude, abs(amplitude))
            }
            currentFrame.energy += energy / Double(channelCount)
            currentFrame.differenceEnergy += differenceEnergy / Double(channelCount)
            currentFrame.sampleFrames += 1
            if currentFrame.sampleFrames == framesPerWindow {
                finishEnergyFrame()
            }
        }
    }

    private func finishEnergyFrame() {
        guard currentFrame.sampleFrames > 0 else { return }
        analyzedFrameCount += 1
        analyzedSampleFrames += currentFrame.sampleFrames
        totalEnergy += currentFrame.energy
        // An RMS threshold of -50 dBFS separates near-silence from voiced frames.
        if currentFrame.energy / Double(currentFrame.sampleFrames) >= 0.00001 {
            voicedFrames.append(currentFrame)
        }
        currentFrame = EnergyFrame()
    }

    @discardableResult
    func finish() -> (capturedFrames: Int64, metrics: VoiceAcousticMetrics?) {
        lock.lock()
        defer { lock.unlock() }
        finished = true
        audioFile = nil
        converter = nil
        speechFormat = nil
        finishEnergyFrame()
        guard analyzedSampleFrames > 0 else { return (capturedFrames, nil) }

        let voicedSamples = voicedFrames.reduce(0) { $0 + $1.sampleFrames }
        let voicedEnergy = voicedFrames.reduce(0.0) { $0 + $1.energy }
        let tail = voicedFrames.suffix((voicedFrames.count + 3) / 4)
        let tailEnergy = tail.reduce(0.0) { $0 + $1.energy }
        let tailDifferenceEnergy = tail.reduce(0.0) { $0 + $1.differenceEnergy }
        let voicedMeanSquare = voicedEnergy / Double(max(1, voicedSamples))
        let metrics = VoiceAcousticMetrics(
            rmsDB: 10 * log10(max(1e-12, totalEnergy / Double(analyzedSampleFrames))),
            peakDB: 20 * log10(max(1e-6, peakAmplitude)),
            voicedDurationSeconds: Double(voicedSamples) / sampleRate,
            speechFrameRatio: Double(voicedFrames.count) / Double(analyzedFrameCount),
            trailingConsonantEnergyRatio: tailEnergy > 0 ? min(1, tailDifferenceEnergy / tailEnergy) : 0,
            isTooQuiet: voicedMeanSquare < 0.000316227766, // -35 dBFS
            isClipped: peakAmplitude >= 0.999
        )
        return (capturedFrames, metrics)
    }

    private func convertedMonoBufferIfNeeded(from buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        let srcFormat = buffer.format
        if srcFormat.channelCount == 1 && srcFormat.commonFormat == .pcmFormatFloat32 {
            return buffer
        }

        let targetRate = min(max(srcFormat.sampleRate, 16_000), 48_000)
        if speechFormat == nil {
            speechFormat = AVAudioFormat(
                commonFormat: .pcmFormatFloat32,
                sampleRate: targetRate,
                channels: 1,
                interleaved: false
            )
        }
        guard let dstFormat = speechFormat else { return nil }
        if converter == nil || converter?.inputFormat != srcFormat {
            converter = AVAudioConverter(from: srcFormat, to: dstFormat)
        }
        guard let converter else { return nil }

        let ratio = dstFormat.sampleRate / max(1, srcFormat.sampleRate)
        let capacity = AVAudioFrameCount(max(64, Double(buffer.frameLength) * ratio + 64))
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: dstFormat, frameCapacity: capacity) else {
            return nil
        }

        // Conversion pulls this tap buffer synchronously while the capture lock is held.
        final class ConverterInput: @unchecked Sendable {
            var buffer: AVAudioPCMBuffer?

            init(_ buffer: AVAudioPCMBuffer) {
                self.buffer = buffer
            }
        }
        let input = ConverterInput(buffer)
        var err: NSError?
        converter.convert(to: outBuffer, error: &err) { _, outStatus in
            guard let buffer = input.buffer else {
                outStatus.pointee = .noDataNow
                return nil
            }
            input.buffer = nil
            outStatus.pointee = .haveData
            return buffer
        }
        return err == nil && outBuffer.frameLength > 0 ? outBuffer : nil
    }
}
