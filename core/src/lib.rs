//! `imhotep-core` — Cross-platform offline Franco-Arab transliteration engine.
//!
//! Exposes both a native Rust API and a C ABI (`imhotep_core.h`) for Swift (macOS),
//! C++/Rust (Windows/Linux), and JNI (Android).

pub mod engine;
pub mod english;
pub mod learning;
pub mod mappings;
pub mod ngram;
pub mod phonology;
pub mod trie;

use std::ffi::{CStr, CString};
use std::os::raw::c_char;

use engine::TransliterationEngine;

/// Opaque C FFI handle.
pub struct ImhotepEngine {
    inner: TransliterationEngine,
}

unsafe fn cstr_to_opt<'a>(ptr: *const c_char) -> Option<&'a str> {
    if ptr.is_null() {
        return None;
    }
    CStr::from_ptr(ptr).to_str().ok()
}

#[no_mangle]
pub extern "C" fn imhotep_engine_new(
    data_dir: *const c_char,
    user_dir: *const c_char,
) -> *mut ImhotepEngine {
    let data = unsafe { cstr_to_opt(data_dir) };
    let user = unsafe { cstr_to_opt(user_dir) };
    let engine = ImhotepEngine {
        inner: TransliterationEngine::new(data, user),
    };
    Box::into_raw(Box::new(engine))
}

#[no_mangle]
pub extern "C" fn imhotep_engine_free(engine: *mut ImhotepEngine) {
    if !engine.is_null() {
        unsafe {
            drop(Box::from_raw(engine));
        }
    }
}

#[no_mangle]
pub extern "C" fn imhotep_engine_suggest(
    engine: *const ImhotepEngine,
    input: *const c_char,
    max_results: usize,
) -> *mut c_char {
    if engine.is_null() {
        return std::ptr::null_mut();
    }
    let eng = unsafe { &*engine };
    let input_str = unsafe { cstr_to_opt(input) }.unwrap_or("");
    let resp = eng.inner.suggest(input_str, max_results);
    let json = serde_json::to_string(&resp).unwrap_or_else(|_| "{}".to_string());
    CString::new(json)
        .map(CString::into_raw)
        .unwrap_or(std::ptr::null_mut())
}

#[no_mangle]
pub extern "C" fn imhotep_engine_record_choice(
    engine: *const ImhotepEngine,
    franco: *const c_char,
    arabic: *const c_char,
) {
    if engine.is_null() {
        return;
    }
    let eng = unsafe { &*engine };
    if let (Some(f), Some(a)) = (unsafe { cstr_to_opt(franco) }, unsafe { cstr_to_opt(arabic) }) {
        eng.inner.record_choice(f, a);
    }
}

#[no_mangle]
pub extern "C" fn imhotep_engine_clear_learning(engine: *const ImhotepEngine) {
    if engine.is_null() {
        return;
    }
    let eng = unsafe { &*engine };
    eng.inner.clear_learning();
}

#[no_mangle]
pub extern "C" fn imhotep_engine_set_custom_mapping(
    engine: *const ImhotepEngine,
    franco: *const c_char,
    arabic: *const c_char,
) {
    if engine.is_null() {
        return;
    }
    let eng = unsafe { &*engine };
    if let (Some(f), Some(a)) = (unsafe { cstr_to_opt(franco) }, unsafe { cstr_to_opt(arabic) }) {
        eng.inner.set_custom_mapping(f, a);
    }
}

#[no_mangle]
pub extern "C" fn imhotep_engine_remove_custom_mapping(
    engine: *const ImhotepEngine,
    franco: *const c_char,
) {
    if engine.is_null() {
        return;
    }
    let eng = unsafe { &*engine };
    if let Some(f) = unsafe { cstr_to_opt(franco) } {
        eng.inner.remove_custom_mapping(f);
    }
}

#[no_mangle]
pub extern "C" fn imhotep_engine_get_custom_mappings(engine: *const ImhotepEngine) -> *mut c_char {
    if engine.is_null() {
        return std::ptr::null_mut();
    }
    let eng = unsafe { &*engine };
    let map = eng.inner.get_custom_mappings();
    let json = serde_json::to_string(&map).unwrap_or_else(|_| "{}".to_string());
    CString::new(json)
        .map(CString::into_raw)
        .unwrap_or(std::ptr::null_mut())
}

#[no_mangle]
pub extern "C" fn imhotep_string_free(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe {
            drop(CString::from_raw(ptr));
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::Instant;

    #[test]
    fn test_egyptian_and_msa_core_words() {
        let engine = TransliterationEngine::new(None, None);

        let cases = [
            ("ezayak", "إزيك"),
            ("3amel", "عامل"),
            ("eh", "إيه"),
            ("7abibi", "حبيبي"),
            ("2albi", "قلبي"),
            ("salam", "سلام"),
            ("shokran", "شكراً"),
            ("yalla", "يلا"),
            ("mashi", "ماشي"),
            ("keda", "كده"),
            ("3ashan", "عشان"),
            ("mish", "مش"),
            ("bardo", "برضه"),
            ("el7amdulillah", "الحمد لله"),
            ("inshallah", "إن شاء الله"),
            ("gameel", "جميل"),
            ("mar7aba", "مرحبا"),
            ("tamam", "تمام"),
            ("khalas", "خلاص"),
            ("masr", "مصر"),
        ];

        for (franco, expected) in cases {
            let res = engine.suggest(franco, 6);
            assert!(
                !res.is_english,
                "Expected '{}' not to be flagged as English",
                franco
            );
            let top = res.candidates.first().map(|c| c.text.as_str()).unwrap_or("");
            assert_eq!(
                top, expected,
                "For '{}', expected top candidate '{}', got '{:?}'",
                franco, expected, res.candidates
            );
        }
    }

    #[test]
    fn test_english_auto_detection() {
        let engine = TransliterationEngine::new(None, None);

        for word in [
            "meeting",
            "project",
            "keyboard",
            "https://imhoteptech.com",
            "hello@imhoteptech.com",
            "SwiftUI",
            "API",
            "user_name",
            "2026",
        ] {
            let res = engine.suggest(word, 5);
            assert!(
                res.is_english,
                "Expected '{}' to be detected as English",
                word
            );
            assert_eq!(res.candidates[0].text, word);
        }

        // Words with Franco digits must NEVER be flagged as English
        for franco in ["3arabi", "7elw", "2ol", "5alas", "9aba7"] {
            let res = engine.suggest(franco, 5);
            assert!(!res.is_english, "Expected '{}' NOT to be English", franco);
        }
    }

    #[test]
    fn test_local_user_learning_reranks() {
        let tmp = std::env::temp_dir().join("imhotep_test_learning");
        let _ = std::fs::remove_dir_all(&tmp);
        let tmp_str = tmp.to_string_lossy().to_string();

        {
            let engine = TransliterationEngine::new(None, Some(&tmp_str));
            engine.record_choice("keda", "كذا");
            engine.record_choice("keda", "كذا");
            let res = engine.suggest("keda", 5);
            assert_eq!(res.candidates[0].text, "كذا");
        }

        // Reload from disk and verify persistence
        {
            let engine = TransliterationEngine::new(None, Some(&tmp_str));
            let res = engine.suggest("keda", 5);
            assert_eq!(res.candidates[0].text, "كذا");
            engine.clear_learning();
        }

        let _ = std::fs::remove_dir_all(&tmp);
    }

    #[test]
    fn test_latency_under_2ms() {
        let engine = TransliterationEngine::new(None, None);
        let inputs = [
            "ezayak", "3amel", "7abibi", "el7amdulillah", "shokran", "mish", "gameel", "meeting",
            "mabtklmsh", "elshare3", "mostafa", "el3arabiya",
        ];
        let start = Instant::now();
        for _ in 0..100 {
            for w in &inputs {
                let _ = engine.suggest(w, 6);
            }
        }
        let avg_ms = start.elapsed().as_secs_f64() * 1000.0 / (100.0 * inputs.len() as f64);
        assert!(avg_ms < 2.0, "Average latency {:.3}ms exceeded 2ms budget", avg_ms);
    }

    #[test]
    fn test_digit_8_default_ghain_and_custom_mapping_override() {
        let engine = TransliterationEngine::new(None, None);

        // By default, 8 maps to غ (majority usage): 8alat -> غلط
        let default_res = engine.suggest("8alat", 5);
        assert_eq!(default_res.candidates[0].text, "غلط");

        // User overrides 8 -> ق: 8alb -> قلب / 8ahwa -> قهوة
        engine.set_custom_mapping("8", "ق");
        let custom_res = engine.suggest("8ahwa", 5);
        assert_eq!(custom_res.candidates[0].text, "قهوة");

        // Custom word override also works
        engine.set_custom_mapping("imh", "إمحوتب تك");
        let word_res = engine.suggest("imh", 5);
        assert_eq!(word_res.candidates[0].text, "إمحوتب تك");

        engine.remove_custom_mapping("8");
        let restored = engine.suggest("8alat", 5);
        assert_eq!(restored.candidates[0].text, "غلط");
    }

    #[test]
    fn test_open_vocabulary_unseen_words() {
        let engine = TransliterationEngine::new(None, None);

        // None of these conjugated Egyptian verbs / unseen names need to be in any static list:
        let unseen_cases = [
            ("baktb", "بكتب"),
            ("mabtklmsh", "مبتكلمش"),
            ("elshare3", "الشارع"),
            ("bassem", "باسم"),
            ("mostafa", "مصطفى"),
            ("el3arabiya", "العربية"),
        ];

        for (franco, expected_present) in unseen_cases {
            let res = engine.suggest(franco, 6);
            assert!(
                !res.is_english,
                "Expected unseen Franco '{}' not to be flagged as English",
                franco
            );
            assert!(
                res.candidates.len() >= 2,
                "Expected open-vocabulary beam search to return multiple candidates for '{}', got {:?}",
                franco,
                res.candidates
            );
            assert!(
                res.candidates.iter().any(|c| c.text == expected_present),
                "For unseen word '{}', expected '{}' in top candidates, got {:?}",
                franco,
                expected_present,
                res.candidates
            );
        }
    }

    #[test]
    fn test_c_ffi_roundtrip() {
        let eng = imhotep_engine_new(std::ptr::null(), std::ptr::null());
        assert!(!eng.is_null());

        let q = CString::new("7abibi").unwrap();
        let ptr = imhotep_engine_suggest(eng, q.as_ptr(), 5);
        assert!(!ptr.is_null());

        let json = unsafe { CStr::from_ptr(ptr) }.to_str().unwrap().to_string();
        imhotep_string_free(ptr);
        imhotep_engine_free(eng);

        assert!(json.contains("حبيبي"), "FFI JSON did not contain expected Arabic: {}", json);
    }
}
