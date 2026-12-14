//! Unified Franco-Arab transliteration engine combining:
//! 1. Local user custom mappings & learning boosts
//! 2. Curated Egyptian & MSA direct Franco overrides (abbreviations & phrases)
//! 3. Phonetic beam-search over the Arabic Trie (lexicon boost)
//! 4. Open-vocabulary K-best phonetic beam search + Arabic character N-gram (2/3/4-gram) scorer
//! 5. Automatic English & technical token detection

use std::collections::HashMap;
use std::fs;
use std::path::Path;

use serde::Serialize;

use crate::english::EnglishDetector;
use crate::learning::UserLearning;
use crate::mappings::CustomMappings;
use crate::ngram::ArabicNgramScorer;
use crate::phonology::{fallback_transliterate, generate_candidates};
use crate::trie::ArabicTrie;

const EMBEDDED_EGYPTIAN_FRANCO: &str = include_str!("../data/egyptian_franco.tsv");
const EMBEDDED_ARABIC_FREQ: &str = include_str!("../data/arabic_freq.tsv");
const EMBEDDED_ENGLISH_COMMON: &str = include_str!("../data/english_common.txt");

#[derive(Debug, Clone, Serialize)]
pub struct Candidate {
    pub text: String,
    pub score: f32,
    pub source: &'static str,
}

#[derive(Debug, Clone, Serialize)]
pub struct SuggestionResponse {
    pub input: String,
    pub is_english: bool,
    pub candidates: Vec<Candidate>,
}

pub struct TransliterationEngine {
    /// Curated franco_lower -> list of (arabic, priority_weight)
    direct: HashMap<String, Vec<(String, u32)>>,
    trie: ArabicTrie,
    ngram: ArabicNgramScorer,
    english: EnglishDetector,
    learning: UserLearning,
    mappings: CustomMappings,
}

impl TransliterationEngine {
    pub fn new(data_dir: Option<&str>, user_dir: Option<&str>) -> Self {
        let mut engine = Self {
            direct: HashMap::new(),
            trie: ArabicTrie::new(),
            ngram: ArabicNgramScorer::new(),
            english: EnglishDetector::new(),
            learning: UserLearning::new(user_dir),
            mappings: CustomMappings::new(user_dir),
        };

        // Load embedded defaults first so the engine always works out-of-the-box
        engine.load_direct_tsv(EMBEDDED_EGYPTIAN_FRANCO);
        engine.load_arabic_freq_tsv(EMBEDDED_ARABIC_FREQ);
        engine.english.load_words(EMBEDDED_ENGLISH_COMMON);

        // Optionally overlay external data files if provided
        if let Some(dir) = data_dir {
            let base = Path::new(dir);
            if let Ok(s) = fs::read_to_string(base.join("egyptian_franco.tsv")) {
                engine.load_direct_tsv(&s);
            }
            if let Ok(s) = fs::read_to_string(base.join("arabic_freq.tsv")) {
                engine.load_arabic_freq_tsv(&s);
            }
            if let Ok(s) = fs::read_to_string(base.join("english_common.txt")) {
                engine.english.load_words(&s);
            }
        }

        engine
    }

    fn load_direct_tsv(&mut self, content: &str) {
        for line in content.lines() {
            let line = line.trim();
            if line.is_empty() || line.starts_with('#') {
                continue;
            }
            let parts: Vec<&str> = line.split('\t').collect();
            if parts.len() < 2 {
                continue;
            }
            let franco = parts[0].trim().to_ascii_lowercase();
            let arabic = parts[1].trim().to_string();
            let weight: u32 = parts
                .get(2)
                .and_then(|w| w.trim().parse().ok())
                .unwrap_or(500);

            if !franco.is_empty() && !arabic.is_empty() {
                let entry = self.direct.entry(franco).or_default();
                if !entry.iter().any(|(a, _)| a == &arabic) {
                    entry.push((arabic.clone(), weight));
                }
                // Also insert single-word Arabic entries into the Trie for prefix/variant matching
                if !arabic.contains(' ') {
                    self.trie.insert(&arabic, weight.saturating_mul(10));
                }
                self.ngram.observe_text(&arabic, weight.saturating_mul(10));
            }
        }
    }

    fn load_arabic_freq_tsv(&mut self, content: &str) {
        for line in content.lines() {
            let line = line.trim();
            if line.is_empty() || line.starts_with('#') {
                continue;
            }
            let parts: Vec<&str> = line.split('\t').collect();
            let word = parts[0].trim();
            let freq: u32 = parts
                .get(1)
                .and_then(|f| f.trim().parse().ok())
                .unwrap_or(100);
            if !word.is_empty() {
                self.trie.insert(word, freq);
                self.ngram.observe_text(word, freq);
            }
        }
    }

    pub fn record_choice(&self, franco: &str, arabic: &str) {
        self.learning.record(franco, arabic);
    }

    pub fn clear_learning(&self) {
        self.learning.clear();
    }

    pub fn set_custom_mapping(&self, franco: &str, arabic: &str) {
        self.mappings.set(franco, arabic);
    }

    pub fn remove_custom_mapping(&self, franco: &str) {
        self.mappings.remove(franco);
    }

    pub fn get_custom_mappings(&self) -> HashMap<String, String> {
        self.mappings.snapshot()
    }

    pub fn trie_word_count(&self) -> usize {
        self.trie.len()
    }

    pub fn suggest(&self, raw_input: &str, max_results: usize) -> SuggestionResponse {
        let trimmed = raw_input.trim();
        let max_results = max_results.clamp(1, 12);

        if trimmed.is_empty() {
            return SuggestionResponse {
                input: String::new(),
                is_english: false,
                candidates: Vec::new(),
            };
        }

        let lower = trimmed.to_ascii_lowercase();
        let is_english = self.english.is_english(trimmed);
        let user_boosts = self.learning.boost_map(&lower);
        let custom_map = self.mappings.snapshot();

        let mut scored: HashMap<String, (f32, &'static str)> = HashMap::new();

        // Helper to insert/keep highest score for a candidate
        let mut upsert = |text: String, score: f32, source: &'static str| {
            if text.is_empty() {
                return;
            }
            let entry = scored.entry(text).or_insert((f32::NEG_INFINITY, source));
            if score > entry.0 {
                *entry = (score, source);
            }
        };

        // 0. Exact custom user mapping (e.g. custom word/slang or single-char mapping)
        if let Some(custom_arabic) = custom_map.get(&lower) {
            upsert(custom_arabic.clone(), 145.0, "custom");
        }

        // 1. User-learned choices get a strong boost
        for (arabic, count) in &user_boosts {
            let boost = 120.0 + (*count as f32).ln_1p() * 25.0;
            upsert(arabic.clone(), boost, "learned");
        }

        // 2. Curated direct Egyptian + MSA Franco-Arab mappings
        if let Some(direct_list) = self.direct.get(&lower) {
            for (idx, (arabic, weight)) in direct_list.iter().enumerate() {
                let rank_decay = (idx as f32) * 3.0;
                let base = 95.0 + (*weight as f32).ln_1p() * 2.0 - rank_decay;
                let learned_bonus = user_boosts
                    .get(arabic)
                    .map(|c| 30.0 + (*c as f32).ln_1p() * 15.0)
                    .unwrap_or(0.0);
                upsert(arabic.clone(), base + learned_bonus, "direct");
            }
        }

        // 3. Phonetic Beam Search over the Arabic Trie (respecting custom character mappings)
        let trie_matches = self.trie.search(&lower, 72, &custom_map);
        for m in trie_matches {
            // Higher freq & lower phonetic cost = higher score
            let freq_term = (m.freq as f32).ln_1p() * 4.5;
            let cost_penalty = m.phonetic_cost * 26.0;
            let learned_bonus = user_boosts
                .get(&m.word)
                .map(|c| 35.0 + (*c as f32).ln_1p() * 15.0)
                .unwrap_or(0.0);
            let score = 60.0 + freq_term - cost_penalty + learned_bonus;
            upsert(m.word, score, "lexicon");
        }

        // 4. Open-vocabulary K-best phonetic beam search + Arabic character N-gram scorer
        //    Generates plausible Arabic spellings for ANY word (names, conjugated verbs, rare slang)
        //    even when it does not exist in any static lexicon.
        let open_candidates = generate_candidates(&lower, (max_results * 3).max(16), &custom_map);
        for (arabic, phonetic_cost) in open_candidates {
            let ngram_bonus = self.ngram.score(&arabic) * 6.5;
            let cost_penalty = phonetic_cost * 24.0;
            let learned_bonus = user_boosts
                .get(&arabic)
                .map(|c| 35.0 + (*c as f32).ln_1p() * 15.0)
                .unwrap_or(0.0);
            let score = 52.0 - cost_penalty + ngram_bonus + learned_bonus;
            upsert(arabic, score, "phonetic");
        }

        // 5. Deterministic safety-net fallback (only needed if input produced no beam candidates)
        drop(upsert);
        if scored.is_empty() {
            let fallback = fallback_transliterate(&lower, &custom_map);
            if !fallback.is_empty() {
                let learned_bonus = user_boosts
                    .get(&fallback)
                    .map(|c| 35.0 + (*c as f32).ln_1p() * 15.0)
                    .unwrap_or(0.0);
                scored.insert(fallback, (20.0 + learned_bonus, "phonetic"));
            }
        }

        // Sort candidates descending by score
        let mut candidates: Vec<Candidate> = scored
            .into_iter()
            .map(|(text, (score, source))| Candidate { text, score, source })
            .collect();

        candidates.sort_by(|a, b| {
            b.score
                .partial_cmp(&a.score)
                .unwrap_or(std::cmp::Ordering::Equal)
                .then_with(|| a.text.len().cmp(&b.text.len()))
        });

        candidates.truncate(max_results);

        // If auto-detected as English (and user hasn't explicitly learned an Arabic mapping for it),
        // put the raw English word at index 0 so Space naturally keeps English while Arabic options
        // remain selectable via arrow keys.
        let effective_english = is_english && user_boosts.is_empty() && !custom_map.contains_key(&lower);
        if effective_english {
            candidates.retain(|c| c.text != trimmed);
            candidates.insert(
                0,
                Candidate {
                    text: trimmed.to_string(),
                    score: 150.0,
                    source: "english",
                },
            );
            candidates.truncate(max_results);
        }

        SuggestionResponse {
            input: trimmed.to_string(),
            is_english: effective_english,
            candidates,
        }
    }
}
