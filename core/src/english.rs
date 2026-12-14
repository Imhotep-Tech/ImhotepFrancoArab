//! Automatic English word & technical token detector.
//!
//! Ensures users can naturally mix English words, URLs, emails, and code identifiers
//! while Franco-Arab mode is active—without mangling them into Arabic.

use std::collections::HashSet;

#[derive(Debug, Default)]
pub struct EnglishDetector {
    words: HashSet<String>,
    franco_priority: HashSet<String>,
}

impl EnglishDetector {
    pub fn new() -> Self {
        // Short/ambiguous words that exist in English but are far more commonly
        // intended as Arabic when Franco-Arab mode is ON.
        let franco_priority: HashSet<String> = [
            "ana", "men", "min", "fee", "fi", "bas", "tab", "hat", "la", "ma", "ya",
            "da", "di", "de", "mesh", "mish", "eh", "ah", "oh", "ay", "el", "al",
            "law", "kol", "had", "fan", "far", "dam", "ram", "gam", "ham", "sam",
            "mar", "nar", "dar", "bar", "tar", "jar", "kar", "sar", "war", "far",
            "kan", "ban", "man", "tan", "san", "han", "gan", "ran", "pan",
            "hal", "mal", "gal", "bal", "sal", "tal", "kal", "wal", "zal",
            "hab", "sab", "rab", "tab", "gab", "nab", "lab", "kab",
            "bay", "day", "gay", "hay", "may", "ray", "say", "way", "yay", "zay",
            "raw", "saw", "law", "daw", "gaw", "naw",
            "hub", "rub", "sub", "tub", "pub",
            "sin", "din", "fin", "gin", "kin", "pin", "tin", "win",
            "rot", "hot", "lot", "not", "pot", "dot", "got", "mot", "sot",
            "bet", "get", "let", "met", "net", "pet", "set", "wet", "yet",
            "bad", "dad", "had", "lad", "mad", "pad", "sad", "wad",
            "age", "are", "ate", "all", "and",
            "masr", "misr", "salam", "shokran", "yalla", "keda", "mashi", "bardo",
            "tamam", "khalas", "habibi", "wallahi", "inshallah", "mashallah",
        ]
        .iter()
        .map(|s| (*s).to_string())
        .collect();

        Self {
            words: HashSet::new(),
            franco_priority,
        }
    }

    pub fn load_words(&mut self, content: &str) {
        for line in content.lines() {
            let w = line.trim().to_ascii_lowercase();
            if w.len() >= 2 && w.bytes().all(|b| b.is_ascii_alphabetic()) {
                self.words.insert(w);
            }
        }
    }

    pub fn is_english(&self, raw: &str) -> bool {
        let trimmed = raw.trim();
        if trimmed.is_empty() {
            return false;
        }

        // 1. Structural technical tokens: URLs, emails, paths, handles, snake_case
        if trimmed.contains("://")
            || trimmed.contains('@')
            || trimmed.contains('/')
            || trimmed.contains('\\')
            || trimmed.contains('_')
            || trimmed.starts_with("www.")
            || trimmed.ends_with(".com")
            || trimmed.ends_with(".org")
            || trimmed.ends_with(".net")
            || trimmed.ends_with(".io")
            || trimmed.ends_with(".dev")
            || trimmed.ends_with(".ai")
        {
            return true;
        }

        // 2. Pure numbers (e.g., "2026", "100") stay as numbers
        if trimmed.bytes().all(|b| b.is_ascii_digit() || b == b'.' || b == b',') {
            return true;
        }

        // 3. Contains Franco-Arab digits mixed with letters (2, 3, 5, 6, 7, 8, 9) -> NEVER English!
        let has_letter = trimmed.bytes().any(|b| b.is_ascii_alphabetic());
        let has_franco_digit = trimmed
            .bytes()
            .any(|b| matches!(b, b'2' | b'3' | b'5' | b'6' | b'7' | b'8' | b'9'));
        if has_letter && has_franco_digit {
            return false;
        }

        // 4. ALL_CAPS acronyms (length >= 2, e.g., API, CPU, PDF, UI, USA)
        if trimmed.len() >= 2 && trimmed.bytes().all(|b| b.is_ascii_uppercase()) {
            return true;
        }

        // 5. camelCase or PascalCase code identifiers (e.g., myFunc, SwiftUI)
        if has_internal_uppercase(trimmed) {
            return true;
        }

        let lower = trimmed.to_ascii_lowercase();

        // 6. Protect high-frequency Franco-Arab words that overlap with short English words
        if self.franco_priority.contains(&lower) {
            return false;
        }

        // 7. Dictionary lookup (require length >= 3 for unambiguous English auto-detection)
        if lower.len() >= 3 && self.words.contains(&lower) {
            return true;
        }

        false
    }
}

fn has_internal_uppercase(s: &str) -> bool {
    let mut seen_lower = false;
    for (idx, b) in s.bytes().enumerate() {
        if b.is_ascii_lowercase() {
            seen_lower = true;
        } else if b.is_ascii_uppercase() && idx > 0 && seen_lower {
            return true;
        }
    }
    false
}
