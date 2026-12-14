//! Egyptian & MSA Franco-Arab (Arabizi) phonetic transition rules.
//!
//! Each input prefix (1-3 ASCII chars) maps to weighted Arabic output sequences.
//! Lower cost = stronger phonetic match.

use std::collections::HashMap;

#[derive(Debug, Clone)]
pub struct Transition {
    /// Number of ASCII bytes consumed from the normalized Franco input.
    pub consume: usize,
    /// Arabic characters produced (empty = vowel/letter omitted in Arabic script).
    pub emit: Vec<char>,
    /// Phonetic penalty (0.0 = exact/ideal match, higher = weaker alternative).
    pub cost: f32,
}

/// Return weighted Arabic character transitions available at `pos` in `bytes`.
/// `bytes` is lowercased ASCII. `custom` holds optional user-defined Franco -> Arabic overrides.
pub fn transitions_at(bytes: &[u8], pos: usize, custom: &HashMap<String, String>) -> Vec<Transition> {
    let rem = &bytes[pos..];
    let at_start = pos == 0;
    let at_end = pos + 1 >= bytes.len();
    let mut out = Vec::with_capacity(16);

    // --- 0. User custom character/digraph mappings (highest priority!) ---
    let mut has_custom_1 = false;
    if !custom.is_empty() {
        if rem.len() >= 2 {
            if let Ok(key2) = std::str::from_utf8(&rem[..2]) {
                if let Some(ar) = custom.get(key2) {
                    out.push(Transition {
                        consume: 2,
                        emit: ar.chars().collect(),
                        cost: 0.0,
                    });
                }
            }
        }
        if let Ok(key1) = std::str::from_utf8(&rem[..1]) {
            if let Some(ar) = custom.get(key1) {
                has_custom_1 = true;
                out.push(Transition {
                    consume: 1,
                    emit: ar.chars().collect(),
                    cost: 0.0,
                });
            }
        }
    }

    // --- 3-char sequences ---
    if rem.len() >= 3 {
        if rem.starts_with(b"sch") {
            out.push(Transition { consume: 3, emit: vec!['ش'], cost: 0.25 });
        }
        if rem.starts_with(b"tch") {
            out.push(Transition { consume: 3, emit: vec!['ت', 'ش'], cost: 0.2 });
        }
    }

    // --- 2-char digraphs & apostrophe forms ---
    if rem.len() >= 2 {
        let pair = (rem[0], rem[1]);
        match pair {
            (b's', b'h') => {
                out.push(Transition { consume: 2, emit: vec!['ش'], cost: 0.0 });
            }
            (b'k', b'h') => {
                out.push(Transition { consume: 2, emit: vec!['خ'], cost: 0.0 });
            }
            (b'g', b'h') => {
                out.push(Transition { consume: 2, emit: vec!['غ'], cost: 0.0 });
            }
            (b't', b'h') => {
                out.push(Transition { consume: 2, emit: vec!['ث'], cost: 0.05 });
                out.push(Transition { consume: 2, emit: vec!['ذ'], cost: 0.15 });
                out.push(Transition { consume: 2, emit: vec!['ت'], cost: 0.35 });
            }
            (b'd', b'h') => {
                out.push(Transition { consume: 2, emit: vec!['ذ'], cost: 0.05 });
                out.push(Transition { consume: 2, emit: vec!['ض'], cost: 0.15 });
            }
            (b'c', b'h') => {
                out.push(Transition { consume: 2, emit: vec!['ش'], cost: 0.1 });
                out.push(Transition { consume: 2, emit: vec!['ت', 'ش'], cost: 0.25 });
            }
            (b'p', b'h') => {
                out.push(Transition { consume: 2, emit: vec!['ف'], cost: 0.1 });
            }
            (b'3', b'\'') => {
                out.push(Transition { consume: 2, emit: vec!['غ'], cost: 0.0 });
            }
            (b'6', b'\'') => {
                out.push(Transition { consume: 2, emit: vec!['ظ'], cost: 0.0 });
            }
            (b'9', b'\'') => {
                out.push(Transition { consume: 2, emit: vec!['ض'], cost: 0.0 });
            }
            (b'7', b'\'') => {
                out.push(Transition { consume: 2, emit: vec!['خ'], cost: 0.05 });
            }
            (b't', b'\'') => {
                out.push(Transition { consume: 2, emit: vec!['ط'], cost: 0.05 });
            }
            (b's', b'\'') => {
                out.push(Transition { consume: 2, emit: vec!['ص'], cost: 0.05 });
            }
            (b'd', b'\'') => {
                out.push(Transition { consume: 2, emit: vec!['ض'], cost: 0.05 });
            }
            // Long vowel digraphs
            (b'a', b'a') => {
                out.push(Transition { consume: 2, emit: vec!['ا'], cost: 0.0 });
                if at_start {
                    out.push(Transition { consume: 2, emit: vec!['آ'], cost: 0.05 });
                    out.push(Transition { consume: 2, emit: vec!['أ'], cost: 0.2 });
                }
            }
            (b'e', b'e') | (b'i', b'i') | (b'e', b'i') | (b'a', b'i') | (b'a', b'y') | (b'e', b'y') => {
                out.push(Transition { consume: 2, emit: vec!['ي'], cost: 0.05 });
                if pos + 2 == bytes.len() {
                    out.push(Transition { consume: 2, emit: vec!['ى'], cost: 0.15 });
                }
            }
            (b'o', b'o') | (b'o', b'u') | (b'u', b'u') | (b'a', b'w') | (b'o', b'w') => {
                out.push(Transition { consume: 2, emit: vec!['و'], cost: 0.05 });
            }
            // Definite article el- / al- at start of word
            (b'e', b'l') | (b'a', b'l') if at_start && rem.len() > 2 => {
                out.push(Transition { consume: 2, emit: vec!['ا', 'ل'], cost: 0.0 });
            }
            // Geminated (doubled) consonants collapse into a single Arabic letter (shadda is unwritten)
            (c1, c2) if c1 == c2 && c1.is_ascii_alphabetic() && !matches!(c1, b'a' | b'e' | b'i' | b'o' | b'u') => {
                for t in single_char_transitions(c1, at_start, pos + 2 >= bytes.len()) {
                    out.push(Transition {
                        consume: 2,
                        emit: t.emit,
                        cost: t.cost + 0.05,
                    });
                }
            }
            _ => {}
        }
    }

    // --- 1-char transitions (slightly penalized if user set a custom 1-char override) ---
    let penalty = if has_custom_1 { 0.25 } else { 0.0 };
    for mut t in single_char_transitions(rem[0], at_start, at_end) {
        t.cost += penalty;
        out.push(t);
    }
    out
}

fn single_char_transitions(c: u8, at_start: bool, at_end: bool) -> Vec<Transition> {
    let mut out = Vec::with_capacity(8);
    match c {
        // Franco-Arab digits
        b'2' => {
            if at_start {
                out.push(Transition { consume: 1, emit: vec!['أ'], cost: 0.05 });
                out.push(Transition { consume: 1, emit: vec!['إ'], cost: 0.1 });
                out.push(Transition { consume: 1, emit: vec!['ق'], cost: 0.12 }); // Egyptian 2 -> ق (2albi -> قلبي)
                out.push(Transition { consume: 1, emit: vec!['ا'], cost: 0.25 });
                out.push(Transition { consume: 1, emit: vec!['آ'], cost: 0.3 });
            } else {
                out.push(Transition { consume: 1, emit: vec!['ق'], cost: 0.08 }); // Egyptian medial/final ق
                out.push(Transition { consume: 1, emit: vec!['ء'], cost: 0.1 });
                out.push(Transition { consume: 1, emit: vec!['ئ'], cost: 0.12 });
                out.push(Transition { consume: 1, emit: vec!['أ'], cost: 0.15 });
                out.push(Transition { consume: 1, emit: vec!['ؤ'], cost: 0.22 });
                out.push(Transition { consume: 1, emit: vec!['ا'], cost: 0.35 });
            }
        }
        b'3' => {
            out.push(Transition { consume: 1, emit: vec!['ع'], cost: 0.0 });
            out.push(Transition { consume: 1, emit: vec!['غ'], cost: 0.5 });
        }
        b'5' => {
            out.push(Transition { consume: 1, emit: vec!['خ'], cost: 0.0 });
        }
        b'6' => {
            out.push(Transition { consume: 1, emit: vec!['ط'], cost: 0.0 });
            out.push(Transition { consume: 1, emit: vec!['ظ'], cost: 0.35 });
        }
        b'7' => {
            out.push(Transition { consume: 1, emit: vec!['ح'], cost: 0.0 });
            out.push(Transition { consume: 1, emit: vec!['ه'], cost: 0.55 });
        }
        b'8' => {
            // Majority Egyptian/Arabizi usage: 8 -> غ (ghain), with ق as secondary
            out.push(Transition { consume: 1, emit: vec!['غ'], cost: 0.0 });
            out.push(Transition { consume: 1, emit: vec!['ق'], cost: 0.18 });
        }
        b'9' => {
            out.push(Transition { consume: 1, emit: vec!['ص'], cost: 0.0 });
            out.push(Transition { consume: 1, emit: vec!['ق'], cost: 0.3 });
        }

        // Consonants
        b'b' | b'p' => {
            out.push(Transition { consume: 1, emit: vec!['ب'], cost: if c == b'b' { 0.0 } else { 0.15 } });
        }
        b't' => {
            out.push(Transition { consume: 1, emit: vec!['ت'], cost: 0.0 });
            out.push(Transition { consume: 1, emit: vec!['ط'], cost: 0.18 });
            if at_end {
                out.push(Transition { consume: 1, emit: vec!['ة'], cost: 0.15 });
            }
            out.push(Transition { consume: 1, emit: vec!['ث'], cost: 0.45 });
        }
        b'g' => {
            // Egyptian Arabic strongly favors ج for 'g' (gameel -> جميل, gedan -> جداً)
            out.push(Transition { consume: 1, emit: vec!['ج'], cost: 0.0 });
            out.push(Transition { consume: 1, emit: vec!['غ'], cost: 0.35 });
            out.push(Transition { consume: 1, emit: vec!['ق'], cost: 0.55 });
        }
        b'j' => {
            out.push(Transition { consume: 1, emit: vec!['ج'], cost: 0.0 });
        }
        b'h' => {
            out.push(Transition { consume: 1, emit: vec!['ه'], cost: 0.05 });
            out.push(Transition { consume: 1, emit: vec!['ح'], cost: 0.12 });
            if at_end {
                out.push(Transition { consume: 1, emit: vec!['ة'], cost: 0.1 });
                out.push(Transition { consume: 1, emit: vec![], cost: 0.3 }); // silent final h (keda/kedah)
            }
        }
        b'd' => {
            out.push(Transition { consume: 1, emit: vec!['د'], cost: 0.0 });
            out.push(Transition { consume: 1, emit: vec!['ض'], cost: 0.18 });
            out.push(Transition { consume: 1, emit: vec!['ذ'], cost: 0.35 });
        }
        b'r' => {
            out.push(Transition { consume: 1, emit: vec!['ر'], cost: 0.0 });
        }
        b'z' => {
            out.push(Transition { consume: 1, emit: vec!['ز'], cost: 0.0 });
            out.push(Transition { consume: 1, emit: vec!['ذ'], cost: 0.18 });
            out.push(Transition { consume: 1, emit: vec!['ظ'], cost: 0.22 });
            out.push(Transition { consume: 1, emit: vec!['ض'], cost: 0.4 });
        }
        b's' => {
            out.push(Transition { consume: 1, emit: vec!['س'], cost: 0.0 });
            out.push(Transition { consume: 1, emit: vec!['ص'], cost: 0.18 });
            out.push(Transition { consume: 1, emit: vec!['ث'], cost: 0.45 });
        }
        b'f' | b'v' => {
            out.push(Transition { consume: 1, emit: vec!['ف'], cost: if c == b'f' { 0.0 } else { 0.15 } });
        }
        b'q' => {
            out.push(Transition { consume: 1, emit: vec!['ق'], cost: 0.0 });
        }
        b'k' => {
            out.push(Transition { consume: 1, emit: vec!['ك'], cost: 0.0 });
            out.push(Transition { consume: 1, emit: vec!['ق'], cost: 0.4 });
        }
        b'c' => {
            out.push(Transition { consume: 1, emit: vec!['ك'], cost: 0.1 });
            out.push(Transition { consume: 1, emit: vec!['س'], cost: 0.2 });
        }
        b'l' => {
            out.push(Transition { consume: 1, emit: vec!['ل'], cost: 0.0 });
        }
        b'm' => {
            out.push(Transition { consume: 1, emit: vec!['م'], cost: 0.0 });
        }
        b'n' => {
            out.push(Transition { consume: 1, emit: vec!['ن'], cost: 0.0 });
        }
        b'w' => {
            out.push(Transition { consume: 1, emit: vec!['و'], cost: 0.0 });
        }
        b'y' => {
            out.push(Transition { consume: 1, emit: vec!['ي'], cost: 0.0 });
            if at_end {
                out.push(Transition { consume: 1, emit: vec!['ى'], cost: 0.15 });
            }
        }
        b'x' => {
            out.push(Transition { consume: 1, emit: vec!['ك', 'س'], cost: 0.1 });
            out.push(Transition { consume: 1, emit: vec!['خ'], cost: 0.3 });
        }

        // Vowels (short vowels are often unwritten in Arabic)
        b'a' => {
            if at_start {
                out.push(Transition { consume: 1, emit: vec!['أ'], cost: 0.05 });
                out.push(Transition { consume: 1, emit: vec!['ا'], cost: 0.05 });
                out.push(Transition { consume: 1, emit: vec!['ع'], cost: 0.35 });
                out.push(Transition { consume: 1, emit: vec!['إ'], cost: 0.35 });
                out.push(Transition { consume: 1, emit: vec!['آ'], cost: 0.35 });
            } else if at_end {
                out.push(Transition { consume: 1, emit: vec!['ا'], cost: 0.05 });
                out.push(Transition { consume: 1, emit: vec!['ة'], cost: 0.08 });
                out.push(Transition { consume: 1, emit: vec!['ه'], cost: 0.12 }); // Egyptian final -a -> ه (keda -> كده)
                out.push(Transition { consume: 1, emit: vec!['ى'], cost: 0.12 });
                out.push(Transition { consume: 1, emit: vec![], cost: 0.3 });
            } else {
                out.push(Transition { consume: 1, emit: vec![], cost: 0.08 }); // unwritten fatha
                out.push(Transition { consume: 1, emit: vec!['ا'], cost: 0.1 });
                out.push(Transition { consume: 1, emit: vec!['أ'], cost: 0.4 });
                out.push(Transition { consume: 1, emit: vec!['ع'], cost: 0.55 });
            }
        }
        b'e' => {
            if at_start {
                out.push(Transition { consume: 1, emit: vec!['إ'], cost: 0.05 });
                out.push(Transition { consume: 1, emit: vec!['ا'], cost: 0.08 });
                out.push(Transition { consume: 1, emit: vec!['أ'], cost: 0.25 });
            } else if at_end {
                out.push(Transition { consume: 1, emit: vec!['ه'], cost: 0.1 });
                out.push(Transition { consume: 1, emit: vec!['ة'], cost: 0.12 });
                out.push(Transition { consume: 1, emit: vec!['ي'], cost: 0.15 });
                out.push(Transition { consume: 1, emit: vec![], cost: 0.22 });
            } else {
                out.push(Transition { consume: 1, emit: vec![], cost: 0.05 }); // unwritten kasra/fatha
                out.push(Transition { consume: 1, emit: vec!['ي'], cost: 0.15 });
                out.push(Transition { consume: 1, emit: vec!['ا'], cost: 0.4 });
            }
        }
        b'i' => {
            if at_start {
                out.push(Transition { consume: 1, emit: vec!['إ'], cost: 0.05 });
                out.push(Transition { consume: 1, emit: vec!['ا'], cost: 0.1 });
            } else if at_end {
                out.push(Transition { consume: 1, emit: vec!['ي'], cost: 0.05 });
                out.push(Transition { consume: 1, emit: vec!['ى'], cost: 0.15 });
            } else {
                out.push(Transition { consume: 1, emit: vec!['ي'], cost: 0.1 });
                out.push(Transition { consume: 1, emit: vec![], cost: 0.12 });
            }
        }
        b'o' | b'u' => {
            if at_start {
                out.push(Transition { consume: 1, emit: vec!['أ'], cost: 0.08 });
                out.push(Transition { consume: 1, emit: vec!['ا'], cost: 0.12 });
                out.push(Transition { consume: 1, emit: vec!['و'], cost: 0.25 });
            } else if at_end {
                out.push(Transition { consume: 1, emit: vec!['و'], cost: 0.08 });
                out.push(Transition { consume: 1, emit: vec!['ه'], cost: 0.12 }); // Egyptian -o -> ه (bardo -> برضه, kollo -> كله)
                out.push(Transition { consume: 1, emit: vec!['و', 'ا'], cost: 0.25 });
            } else {
                out.push(Transition { consume: 1, emit: vec!['و'], cost: 0.1 });
                out.push(Transition { consume: 1, emit: vec![], cost: 0.12 }); // unwritten damma
            }
        }
        b'\'' => {
            out.push(Transition { consume: 1, emit: vec!['ء'], cost: 0.15 });
            out.push(Transition { consume: 1, emit: vec![], cost: 0.2 });
        }
        _ => {}
    }
    out
}

/// Open-vocabulary K-best phonetic beam search over `transitions_at`.
///
/// Generates the top `max_candidates` most phonetically plausible Arabic spellings
/// for *any* Franco-Arab input—even completely unseen proper names, conjugated
/// Egyptian verbs, or slang—without requiring the word to exist in any static dictionary.
///
/// Runs in <0.5ms by pruning the lattice to `beam_width` states at each input byte.
pub fn generate_candidates(
    input: &str,
    max_candidates: usize,
    custom: &HashMap<String, String>,
) -> Vec<(String, f32)> {
    let lower = input.to_ascii_lowercase();
    let bytes = lower.as_bytes();
    let n = bytes.len();
    if n == 0 || max_candidates == 0 {
        return Vec::new();
    }

    // Adaptive beam width keeps latency well under 1ms even on long words.
    let beam_width = if n <= 14 { 36 } else if n <= 24 { 24 } else { 14 };
    let max_cost = (1.8 + (n as f32) * 0.22).min(3.6);

    let mut buckets: Vec<HashMap<String, f32>> = (0..=n).map(|_| HashMap::new()).collect();
    buckets[0].insert(String::new(), 0.0);

    for pos in 0..n {
        if buckets[pos].is_empty() {
            continue;
        }

        let mut states: Vec<(String, f32)> = buckets[pos].drain().collect();
        if states.len() > beam_width {
            states.sort_by(|a, b| {
                a.1.partial_cmp(&b.1)
                    .unwrap_or(std::cmp::Ordering::Equal)
                    .then_with(|| a.0.len().cmp(&b.0.len()))
            });
            states.truncate(beam_width);
        }

        let transitions = transitions_at(bytes, pos, custom);

        if transitions.is_empty() {
            // Skip unrecognized characters (e.g., hyphens/punctuation) without stalling the lattice.
            for (prefix, base_cost) in states {
                let next_cost = base_cost + 0.1;
                let entry = buckets[pos + 1].entry(prefix).or_insert(f32::INFINITY);
                if next_cost < *entry {
                    *entry = next_cost;
                }
            }
            continue;
        }

        for (prefix, base_cost) in states {
            if base_cost > max_cost {
                continue;
            }

            for tr in &transitions {
                let next_pos = pos + tr.consume;
                if next_pos > n {
                    continue;
                }
                let new_cost = base_cost + tr.cost;
                if new_cost > max_cost {
                    continue;
                }

                let mut next_str = String::with_capacity(prefix.len() + tr.emit.len() * 2);
                next_str.push_str(&prefix);
                for &ch in &tr.emit {
                    next_str.push(ch);
                }

                let entry = buckets[next_pos].entry(next_str).or_insert(f32::INFINITY);
                if new_cost < *entry {
                    *entry = new_cost;
                }
            }
        }
    }

    let mut results: Vec<(String, f32)> = buckets[n]
        .drain()
        .filter(|(s, _)| !s.is_empty())
        .collect();

    results.sort_by(|a, b| {
        a.1.partial_cmp(&b.1)
            .unwrap_or(std::cmp::Ordering::Equal)
            .then_with(|| a.0.len().cmp(&b.0.len()))
    });
    results.truncate(max_candidates);
    results
}

/// Deterministic rule-based transliterator used as a final safety-net fallback.
pub fn fallback_transliterate(input: &str, custom: &HashMap<String, String>) -> String {
    let lower = input.to_ascii_lowercase();
    let bytes = lower.as_bytes();
    let mut out = String::with_capacity(input.len() * 2);
    let mut i = 0;

    while i < bytes.len() {
        let rem = &bytes[i..];
        let at_start = i == 0;
        let at_end = i + 1 == bytes.len();

        // Check user custom mappings first (2-char then 1-char)
        if !custom.is_empty() {
            if rem.len() >= 2 {
                if let Ok(key2) = std::str::from_utf8(&rem[..2]) {
                    if let Some(ar) = custom.get(key2) {
                        out.push_str(ar);
                        i += 2;
                        continue;
                    }
                }
            }
            if let Ok(key1) = std::str::from_utf8(&rem[..1]) {
                if let Some(ar) = custom.get(key1) {
                    out.push_str(ar);
                    i += 1;
                    continue;
                }
            }
        }

        // Check digraphs first
        if rem.len() >= 2 {
            let matched = match (rem[0], rem[1]) {
                (b's', b'h') => Some("ش"),
                (b'k', b'h') => Some("خ"),
                (b'g', b'h') | (b'3', b'\'') => Some("غ"),
                (b't', b'h') => Some("ث"),
                (b'd', b'h') => Some("ذ"),
                (b'c', b'h') => Some("ش"),
                (b'p', b'h') => Some("ف"),
                (b'6', b'\'') => Some("ظ"),
                (b'9', b'\'') => Some("ض"),
                (b'a', b'a') => Some("ا"),
                (b'e', b'e') | (b'i', b'i') => Some("ي"),
                (b'o', b'o') | (b'o', b'u') => Some("و"),
                (b'e', b'l') | (b'a', b'l') if at_start && rem.len() > 2 => Some("ال"),
                _ => None,
            };
            if let Some(ar) = matched {
                out.push_str(ar);
                i += 2;
                continue;
            }
        }

        let ch = match rem[0] {
            b'2' => if at_start { "أ" } else { "ء" },
            b'3' => "ع",
            b'5' => "خ",
            b'6' => "ط",
            b'7' => "ح",
            b'8' => "غ",
            b'9' => "ص",
            b'a' => if at_start { "أ" } else { "ا" },
            b'b' | b'p' => "ب",
            b'c' | b'k' => "ك",
            b'd' => "د",
            b'e' => if at_start { "إ" } else if at_end { "ه" } else { "" },
            b'f' | b'v' => "ف",
            b'g' | b'j' => "ج",
            b'h' => "ه",
            b'i' => if at_start { "إ" } else { "ي" },
            b'l' => "ل",
            b'm' => "م",
            b'n' => "ن",
            b'o' | b'u' | b'w' => "و",
            b'q' => "ق",
            b'r' => "ر",
            b's' => "س",
            b't' => "ت",
            b'x' => "كس",
            b'y' => "ي",
            b'z' => "ز",
            _ => "",
        };
        out.push_str(ch);
        i += 1;
    }

    out
}
