import AppKit
import Foundation

/// Offline macOS Arabic dictionary refiner powered by Apple's built-in `NSSpellChecker` (`language: "ar"`).
///
/// Works on top of `imhotep-core`'s open-vocabulary phonetic beam search:
/// 1. Preserves high-priority user overrides (`custom`, `learned`), curated Egyptian slang (`direct`),
///    and English auto-detection (`english`) untouched.
/// 2. Validates open-vocabulary `"phonetic"` candidates against macOS's built-in Arabic dictionary,
///    boosting real Arabic words to the top.
/// 3. Fetches `NSSpellChecker.guesses(forWordRange:in:language:"ar")` for rough phonetic spellings
///    (e.g., `مستفا` -> `مصطفى`, `الحكومه` -> `الحكومة`) and merges them into the candidate HUD.
public final class ArabicDictionaryRefiner: @unchecked Sendable {
    public static let shared = ArabicDictionaryRefiner()

    private let language = "ar"
    private let lock = NSLock()
    private var validWordCache: [String: Bool] = [:]
    private var guessesCache: [String: [String]] = [:]
    private let maxCacheEntries = 2048

    private init() {}

    /// Clear cached spellchecker lookups (e.g., for testing).
    public func clearCache() {
        lock.lock()
        validWordCache.removeAll()
        guessesCache.removeAll()
        lock.unlock()
    }

    /// Refine a `SuggestionResult` from `imhotep-core` using macOS's built-in offline Arabic dictionary.
    public func refine(_ result: SuggestionResult, maxResults: Int) -> SuggestionResult {
        guard !result.isEnglish,
              !result.candidates.isEmpty,
              result.input.count >= 2
        else {
            return SuggestionResult(
                input: result.input,
                isEnglish: result.isEnglish,
                candidates: Array(result.candidates.prefix(maxResults))
            )
        }

        // Preserve strong curated/learned/custom scores, and boost/enrich open-vocabulary phonetic candidates.
        var merged: [String: (score: Float, source: String)] = [:]

        func upsert(_ text: String, score: Float, source: String) {
            guard !text.isEmpty else { return }
            if let existing = merged[text] {
                if score > existing.score {
                    merged[text] = (score, source)
                }
            } else {
                merged[text] = (score, source)
            }
        }

        var phoneticToProbe: [String] = []
        var validPhoneticCount = 0

        for cand in result.candidates {
            switch cand.source {
            case "custom", "learned", "direct", "english":
                upsert(cand.text, score: cand.score, source: cand.source)
            default:
                let isValid = isValidArabicWord(cand.text)
                if isValid {
                    validPhoneticCount += 1
                    let boosted = cand.score + 24.0
                    let nextSource = cand.source == "phonetic" ? "dictionary" : cand.source
                    upsert(cand.text, score: boosted, source: nextSource)
                } else {
                    upsert(cand.text, score: cand.score, source: cand.source)
                    if cand.source == "phonetic" && phoneticToProbe.count < 2 {
                        phoneticToProbe.append(cand.text)
                    }
                }
            }
        }

        // Ask macOS's built-in Arabic autocorrect for dictionary guesses on rough phonetic outputs
        // when we don't already have strong curated/direct hits at the top.
        let hasTopCurated = result.candidates.first.map {
            $0.source == "custom" || $0.source == "learned" || $0.source == "direct"
        } ?? false

        if !hasTopCurated && validPhoneticCount < 2 {
            for (probeIdx, roughArabic) in phoneticToProbe.enumerated() {
                let guesses = dictionaryGuesses(for: roughArabic)
                let roughLen = roughArabic.count
                var added = 0
                for guess in guesses {
                    guard added < 3 else { break }
                    // Keep single-word Arabic suggestions close in length to the phonetic spelling
                    guard !guess.contains(" "),
                          isPureArabic(guess),
                          abs(guess.count - roughLen) <= 2
                    else {
                        continue
                    }
                    let score: Float = 66.0 - Float(probeIdx) * 4.0 - Float(added) * 3.5
                    upsert(guess, score: score, source: "dictionary")
                    added += 1
                }
            }
        }

        let sorted = merged
            .map { TransliterationCandidate(text: $0.key, score: $0.value.score, source: $0.value.source) }
            .sorted { lhs, rhs in
                if lhs.score != rhs.score {
                    return lhs.score > rhs.score
                }
                return lhs.text.count < rhs.text.count
            }

        return SuggestionResult(
            input: result.input,
            isEnglish: result.isEnglish,
            candidates: Array(sorted.prefix(maxResults))
        )
    }

    // MARK: - NSSpellChecker Helpers (Cached, 100% Offline)

    public func isValidArabicWord(_ word: String) -> Bool {
        guard !word.isEmpty, !word.contains(" ") else { return false }

        lock.lock()
        if let cached = validWordCache[word] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let valid: Bool = runOnMainThread {
            let range = NSSpellChecker.shared.checkSpelling(
                of: word,
                startingAt: 0,
                language: self.language,
                wrap: false,
                inSpellDocumentWithTag: 0,
                wordCount: nil
            )
            return range.location == NSNotFound
        }

        lock.lock()
        if validWordCache.count >= maxCacheEntries {
            validWordCache.removeAll(keepingCapacity: true)
        }
        validWordCache[word] = valid
        lock.unlock()

        return valid
    }

    public func dictionaryGuesses(for word: String) -> [String] {
        guard !word.isEmpty, !word.contains(" ") else { return [] }

        lock.lock()
        if let cached = guessesCache[word] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let guesses: [String] = runOnMainThread {
            let nsRange = NSRange(location: 0, length: (word as NSString).length)
            return NSSpellChecker.shared.guesses(
                forWordRange: nsRange,
                in: word,
                language: self.language,
                inSpellDocumentWithTag: 0
            ) ?? []
        }

        lock.lock()
        if guessesCache.count >= maxCacheEntries {
            guessesCache.removeAll(keepingCapacity: true)
        }
        guessesCache[word] = guesses
        lock.unlock()

        return guesses
    }

    private func runOnMainThread<T: Sendable>(_ work: @Sendable () -> T) -> T {
        if Thread.isMainThread {
            return work()
        }
        return DispatchQueue.main.sync {
            work()
        }
    }

    private func isPureArabic(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        for scalar in text.unicodeScalars {
            let v = scalar.value
            // Arabic letters & standard diacritics range
            if !(v >= 0x0621 && v <= 0x065F) {
                return false
            }
        }
        return true
    }
}
