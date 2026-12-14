//! Compact Arabic prefix Trie with beam-search phonetic lookup.

use std::collections::HashMap;
use crate::phonology::transitions_at;

#[derive(Debug, Default)]
struct TrieNode {
    children: Vec<(char, usize)>,
    /// If non-zero, this node terminates a valid Arabic word with the given frequency weight.
    freq: u32,
    /// Stored canonical word at terminal node for O(1) retrieval.
    word: Option<String>,
}

#[derive(Debug)]
pub struct ArabicTrie {
    nodes: Vec<TrieNode>,
}

#[derive(Debug, Clone)]
pub struct TrieMatch {
    pub word: String,
    pub phonetic_cost: f32,
    pub freq: u32,
}

impl Default for ArabicTrie {
    fn default() -> Self {
        Self::new()
    }
}

impl ArabicTrie {
    pub fn new() -> Self {
        Self {
            nodes: vec![TrieNode::default()],
        }
    }

    pub fn insert(&mut self, word: &str, freq: u32) {
        let mut node_idx = 0usize;
        for ch in word.chars() {
            if let Some(&(_, next)) = self.nodes[node_idx].children.iter().find(|&&(c, _)| c == ch) {
                node_idx = next;
            } else {
                let next = self.nodes.len();
                self.nodes.push(TrieNode::default());
                self.nodes[node_idx].children.push((ch, next));
                node_idx = next;
            }
        }
        if freq > self.nodes[node_idx].freq {
            self.nodes[node_idx].freq = freq;
            self.nodes[node_idx].word = Some(word.to_string());
        }
    }

    pub fn len(&self) -> usize {
        self.nodes.iter().filter(|n| n.word.is_some()).count()
    }

    #[inline]
    fn step_char(&self, node_idx: usize, ch: char) -> Option<usize> {
        self.nodes[node_idx]
            .children
            .iter()
            .find(|&&(c, _)| c == ch)
            .map(|&(_, next)| next)
    }

    #[inline]
    fn step_slice(&self, mut node_idx: usize, chars: &[char]) -> Option<usize> {
        for &ch in chars {
            node_idx = self.step_char(node_idx, ch)?;
        }
        Some(node_idx)
    }

    /// Beam-search the Arabic Trie for words matching the lowercased Franco-Arab input.
    ///
    /// Runs in <1ms even on tens of thousands of words by pruning states at each input byte.
    pub fn search(&self, franco_lower: &str, beam_width: usize, custom: &HashMap<String, String>) -> Vec<TrieMatch> {
        let bytes = franco_lower.as_bytes();
        let n = bytes.len();
        if n == 0 {
            return Vec::new();
        }

        // buckets[pos] maps trie_node_idx -> best phonetic cost to reach (pos, trie_node_idx)
        let mut buckets: Vec<HashMap<usize, f32>> = (0..=n).map(|_| HashMap::new()).collect();
        buckets[0].insert(0, 0.0);

        for pos in 0..n {
            if buckets[pos].is_empty() {
                continue;
            }

            // Keep only top `beam_width` states at this input position
            let mut states: Vec<(usize, f32)> = buckets[pos].drain().collect();
            if states.len() > beam_width {
                states.sort_by(|a, b| a.1.partial_cmp(&b.1).unwrap_or(std::cmp::Ordering::Equal));
                states.truncate(beam_width);
            }

            let transitions = transitions_at(bytes, pos, custom);

            for (node_idx, base_cost) in states {
                // Prune paths whose phonetic error is already too high
                if base_cost > 2.4 {
                    continue;
                }

                // 1. Standard phonetic transitions from Franco input
                for tr in &transitions {
                    let next_pos = pos + tr.consume;
                    if next_pos > n {
                        continue;
                    }
                    if let Some(next_node) = self.step_slice(node_idx, &tr.emit) {
                        let new_cost = base_cost + tr.cost;
                        let entry = buckets[next_pos].entry(next_node).or_insert(f32::INFINITY);
                        if new_cost < *entry {
                            *entry = new_cost;
                        }
                    }
                }

                // 2. Allow silent Arabic long vowel (ا / ي / و) if user omitted vowel in Franco
                //    (e.g. "slm" -> "سلام", "7bb" -> "حبيب")
                if pos > 0 {
                    for &(ch, next_node) in &self.nodes[node_idx].children {
                        if matches!(ch, 'ا' | 'ي' | 'و') {
                            let new_cost = base_cost + 0.55;
                            if new_cost <= 2.4 {
                                // Try stepping from next_node with current transitions at `pos`
                                for tr in &transitions {
                                    let next_pos = pos + tr.consume;
                                    if next_pos <= n {
                                        if let Some(after_node) = self.step_slice(next_node, &tr.emit) {
                                            let c = new_cost + tr.cost;
                                            let entry = buckets[next_pos].entry(after_node).or_insert(f32::INFINITY);
                                            if c < *entry {
                                                *entry = c;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Collect terminal matches at pos == n
        let mut results: Vec<TrieMatch> = Vec::new();
        let mut seen: HashMap<String, usize> = HashMap::new();

        for (node_idx, cost) in buckets[n].drain() {
            let node = &self.nodes[node_idx];
            if let Some(ref word) = node.word {
                if let Some(&idx) = seen.get(word) {
                    if cost < results[idx].phonetic_cost {
                        results[idx].phonetic_cost = cost;
                    }
                } else {
                    seen.insert(word.clone(), results.len());
                    results.push(TrieMatch {
                        word: word.clone(),
                        phonetic_cost: cost,
                        freq: node.freq,
                    });
                }
            }

            // Also check 1-step prefix completions for partial typing (slight penalty)
            if n >= 3 {
                for &(ch, child_idx) in &node.children {
                    let child = &self.nodes[child_idx];
                    if let Some(ref word) = child.word {
                        let comp_cost = cost + if matches!(ch, 'ة' | 'ه' | 'ا' | 'ي' | 'ن') { 0.45 } else { 0.75 };
                        if let Some(&idx) = seen.get(word) {
                            if comp_cost < results[idx].phonetic_cost {
                                results[idx].phonetic_cost = comp_cost;
                            }
                        } else {
                            seen.insert(word.clone(), results.len());
                            results.push(TrieMatch {
                                word: word.clone(),
                                phonetic_cost: comp_cost,
                                freq: child.freq,
                            });
                        }
                    }
                }
            }
        }

        results
    }
}
