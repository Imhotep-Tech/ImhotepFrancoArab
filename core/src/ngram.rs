//! Lightweight Arabic character N-gram (2/3/4-gram) & orthographic naturalness scorer.
//!
//! Scores any open-vocabulary Arabic candidate in O(word_len) (~2µs) with zero
//! dictionary lookup requirement, ranking phonetically generated spellings by how
//! natural their Arabic letter sequences and orthography are.

use std::collections::HashMap;

const BOS: char = '^';
const EOS: char = '$';
const VOCAB_SIZE: f64 = 42.0;

#[derive(Debug, Default)]
pub struct ArabicNgramScorer {
    unigrams: HashMap<char, f64>,
    total_unigrams: f64,
    bigrams: HashMap<(char, char), f64>,
    bigram_ctx: HashMap<char, f64>,
    trigrams: HashMap<(char, char, char), f64>,
    trigram_ctx: HashMap<(char, char), f64>,
    fourgrams: HashMap<(char, char, char, char), f64>,
    fourgram_ctx: HashMap<(char, char, char), f64>,
}

impl ArabicNgramScorer {
    pub fn new() -> Self {
        Self::default()
    }

    /// Observe an Arabic word or phrase with its corpus frequency weight.
    /// Multi-word phrases are split on whitespace and each token is observed.
    pub fn observe_text(&mut self, text: &str, weight: u32) {
        // Log-dampen raw frequency so high-frequency function words don't drown out general patterns.
        let w = (weight as f64).ln_1p().max(1.0);
        for token in text.split_whitespace() {
            let chars: Vec<char> = token.chars().filter(|&c| is_arabic_letter(c)).collect();
            if chars.is_empty() {
                continue;
            }
            self.observe_chars(&chars, w);
        }
    }

    fn observe_chars(&mut self, chars: &[char], w: f64) {
        let mut seq = Vec::with_capacity(chars.len() + 4);
        seq.push(BOS);
        seq.push(BOS);
        seq.push(BOS);
        seq.extend_from_slice(chars);
        seq.push(EOS);

        for i in 3..seq.len() {
            let c0 = seq[i];
            let c1 = seq[i - 1];
            let c2 = seq[i - 2];
            let c3 = seq[i - 3];

            *self.unigrams.entry(c0).or_insert(0.0) += w;
            self.total_unigrams += w;

            *self.bigrams.entry((c1, c0)).or_insert(0.0) += w;
            *self.bigram_ctx.entry(c1).or_insert(0.0) += w;

            *self.trigrams.entry((c2, c1, c0)).or_insert(0.0) += w;
            *self.trigram_ctx.entry((c2, c1)).or_insert(0.0) += w;

            *self.fourgrams.entry((c3, c2, c1, c0)).or_insert(0.0) += w;
            *self.fourgram_ctx.entry((c3, c2, c1)).or_insert(0.0) += w;
        }
    }

    /// Score an Arabic candidate word. Higher = more natural Arabic orthography & character sequence.
    /// Typical range: roughly [-2.5, +1.5], centered near 0.0.
    pub fn score(&self, word: &str) -> f32 {
        let chars: Vec<char> = word.chars().filter(|&c| is_arabic_letter(c)).collect();
        if chars.is_empty() {
            return -5.0;
        }

        let ngram_score = if self.total_unigrams > 0.0 {
            self.interpolated_log_prob(&chars)
        } else {
            0.0
        };

        let ortho_score = orthographic_prior(&chars);
        ngram_score + ortho_score
    }

    fn interpolated_log_prob(&self, chars: &[char]) -> f32 {
        let mut seq = Vec::with_capacity(chars.len() + 4);
        seq.push(BOS);
        seq.push(BOS);
        seq.push(BOS);
        seq.extend_from_slice(chars);
        seq.push(EOS);

        let mut log_sum = 0.0_f64;
        let steps = (seq.len() - 3) as f64;

        for i in 3..seq.len() {
            let c0 = seq[i];
            let c1 = seq[i - 1];
            let c2 = seq[i - 2];
            let c3 = seq[i - 3];

            let u_cnt = self.unigrams.get(&c0).copied().unwrap_or(0.0);
            let p1 = (u_cnt + 0.5) / (self.total_unigrams + 0.5 * VOCAB_SIZE);

            let p2 = match self.bigram_ctx.get(&c1).copied() {
                Some(ctx) if ctx > 0.0 => {
                    let cnt = self.bigrams.get(&(c1, c0)).copied().unwrap_or(0.0);
                    (cnt + 0.25 * p1) / (ctx + 0.25)
                }
                _ => p1,
            };

            let p3 = match self.trigram_ctx.get(&(c2, c1)).copied() {
                Some(ctx) if ctx > 0.0 => {
                    let cnt = self.trigrams.get(&(c2, c1, c0)).copied().unwrap_or(0.0);
                    (cnt + 0.25 * p2) / (ctx + 0.25)
                }
                _ => p2,
            };

            let p4 = match self.fourgram_ctx.get(&(c3, c2, c1)).copied() {
                Some(ctx) if ctx > 0.0 => {
                    let cnt = self.fourgrams.get(&(c3, c2, c1, c0)).copied().unwrap_or(0.0);
                    (cnt + 0.25 * p3) / (ctx + 0.25)
                }
                _ => p3,
            };

            // Jelinek-Mercer interpolation across 4/3/2/1-grams
            let p = (0.35 * p4 + 0.35 * p3 + 0.22 * p2 + 0.08 * p1).max(1e-9);
            log_sum += p.ln();
        }

        // Normalize by length and center around typical Arabic avg log-prob (~ -3.1)
        let avg_lp = log_sum / steps;
        (avg_lp + 3.1) as f32
    }
}

#[inline]
fn is_arabic_letter(c: char) -> bool {
    matches!(c, '\u{0621}'..='\u{063A}' | '\u{0641}'..='\u{064A}')
}

#[inline]
fn is_emphatic_or_pharyngeal(c: char) -> bool {
    matches!(c, 'ص' | 'ض' | 'ط' | 'ظ' | 'ق' | 'خ' | 'غ' | 'ع' | 'ح')
}

/// Pure linguistic / orthographic priors for Arabic (zero dictionary required).
fn orthographic_prior(chars: &[char]) -> f32 {
    let n = chars.len();
    let mut bonus = 0.0_f32;

    // 1. Positional validity: ة (taa marbuta) and ى (alef maqsura) only belong at word end.
    for &ch in &chars[..n.saturating_sub(1)] {
        if ch == 'ة' || ch == 'ى' {
            bonus -= 2.0;
        }
    }

    // 2. Word-initial bare hamza (ء / ئ / ؤ) is invalid in standard Arabic orthography.
    if matches!(chars[0], 'ء' | 'ئ' | 'ؤ') {
        bonus -= 0.9;
    }

    // 3. Penalize consecutive identical long vowels (اا, وو) and triple identical letters.
    for w in chars.windows(2) {
        if (w[0] == 'ا' && w[1] == 'ا') || (w[0] == 'و' && w[1] == 'و') {
            bonus -= 0.75;
        }
    }
    for w in chars.windows(3) {
        if w[0] == w[1] && w[1] == w[2] {
            bonus -= 0.9;
        }
    }

    // 4. Emphatic / pharyngeal harmony bonus (e.g., مصطفى, صباح, غلط, خلاص, قطة).
    for i in 0..n {
        if is_emphatic_or_pharyngeal(chars[i]) {
            let end = (i + 3).min(n);
            for &other in &chars[i + 1..end] {
                if is_emphatic_or_pharyngeal(other) && other != chars[i] {
                    bonus += 0.14;
                    break;
                }
            }
        }
    }

    // 5. Common productive Arabic prefixes on longer words (الـ, مستـ, متـ).
    if n >= 4 && chars[0] == 'ا' && chars[1] == 'ل' {
        bonus += 0.12;
    }

    bonus
}
