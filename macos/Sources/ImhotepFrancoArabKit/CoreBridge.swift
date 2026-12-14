import CImhotepCore
import Foundation

public struct TransliterationCandidate: Codable, Equatable, Identifiable, Sendable {
    public let text: String
    public let score: Float
    public let source: String

    public init(text: String, score: Float, source: String) {
        self.text = text
        self.score = score
        self.source = source
    }

    public var id: String { text }
}

public struct SuggestionResult: Codable, Equatable, Sendable {
    public let input: String
    public let isEnglish: Bool
    public let candidates: [TransliterationCandidate]

    public init(input: String, isEnglish: Bool, candidates: [TransliterationCandidate]) {
        self.input = input
        self.isEnglish = isEnglish
        self.candidates = candidates
    }

    enum CodingKeys: String, CodingKey {
        case input
        case isEnglish = "is_english"
        case candidates
    }
}

/// Safe Swift wrapper around the Rust `imhotep-core` C ABI.
public final class CoreBridge: @unchecked Sendable {
    private let handle: OpaquePointer
    private let lock = NSLock()

    public init(dataDir: String? = nil, userDir: String? = nil) {
        let ptr: OpaquePointer? = {
            switch (dataDir, userDir) {
            case let (d?, u?):
                return d.withCString { dc in
                    u.withCString { uc in
                        imhotep_engine_new(dc, uc)
                    }
                }
            case let (d?, nil):
                return d.withCString { dc in
                    imhotep_engine_new(dc, nil)
                }
            case let (nil, u?):
                return u.withCString { uc in
                    imhotep_engine_new(nil, uc)
                }
            case (nil, nil):
                return imhotep_engine_new(nil, nil)
            }
        }()
        guard let valid = ptr else {
            fatalError("Failed to initialize ImhotepEngine")
        }
        self.handle = valid
    }

    deinit {
        imhotep_engine_free(handle)
    }

    /// Pure Rust FFI suggestion lookup (100% thread-safe, safe to call on background queues).
    public func suggestRaw(_ input: String, maxResults: Int = 10) -> SuggestionResult {
        lock.lock()
        defer { lock.unlock() }

        guard let cstr = input.withCString({ imhotep_engine_suggest(handle, $0, maxResults) }) else {
            return SuggestionResult(input: input, isEnglish: false, candidates: [])
        }
        defer { imhotep_string_free(cstr) }

        let jsonString = String(cString: cstr)
        guard let data = jsonString.data(using: .utf8),
              let parsed = try? JSONDecoder().decode(SuggestionResult.self, from: data)
        else {
            return SuggestionResult(input: input, isEnglish: false, candidates: [])
        }
        return parsed
    }

    public func suggest(_ input: String, maxResults: Int = 6) -> SuggestionResult {
        let fetchCount = max(maxResults, 10)
        let decoded = suggestRaw(input, maxResults: fetchCount)
        return ArabicDictionaryRefiner.shared.refine(decoded, maxResults: maxResults)
    }

    public func recordChoice(franco: String, arabic: String) {
        lock.lock()
        defer { lock.unlock() }
        franco.withCString { fc in
            arabic.withCString { ac in
                imhotep_engine_record_choice(handle, fc, ac)
            }
        }
    }

    public func clearLearning() {
        lock.lock()
        defer { lock.unlock() }
        imhotep_engine_clear_learning(handle)
    }

    public func setCustomMapping(franco: String, arabic: String) {
        lock.lock()
        defer { lock.unlock() }
        franco.withCString { fc in
            arabic.withCString { ac in
                imhotep_engine_set_custom_mapping(handle, fc, ac)
            }
        }
    }

    public func removeCustomMapping(franco: String) {
        lock.lock()
        defer { lock.unlock() }
        franco.withCString { fc in
            imhotep_engine_remove_custom_mapping(handle, fc)
        }
    }

    public func getCustomMappings() -> [String: String] {
        lock.lock()
        defer { lock.unlock() }
        guard let cstr = imhotep_engine_get_custom_mappings(handle) else {
            return [:]
        }
        defer { imhotep_string_free(cstr) }
        let json = String(cString: cstr)
        guard let data = json.data(using: .utf8),
              let dict = try? JSONDecoder().decode([String: String].self, from: data)
        else {
            return [:]
        }
        return dict
    }
}
