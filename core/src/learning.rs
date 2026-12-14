//! Local user learning store.
//!
//! Remembers which Arabic candidate the user selects for a given Franco-Arab token
//! and boosts its score on subsequent uses. 100% local and stored as JSON.

use std::collections::HashMap;
use std::fs;
use std::path::PathBuf;
use std::sync::RwLock;

#[derive(Debug, Default)]
pub struct UserLearning {
    file_path: Option<PathBuf>,
    /// franco_lower -> (arabic_word -> selection_count)
    counts: RwLock<HashMap<String, HashMap<String, u32>>>,
}

impl UserLearning {
    pub fn new(user_dir: Option<&str>) -> Self {
        let file_path = user_dir.map(|dir| PathBuf::from(dir).join("user_learning.json"));
        let mut initial = HashMap::new();

        if let Some(ref path) = file_path {
            if let Ok(data) = fs::read_to_string(path) {
                if let Ok(parsed) = serde_json::from_str::<HashMap<String, HashMap<String, u32>>>(&data) {
                    initial = parsed;
                }
            }
        }

        Self {
            file_path,
            counts: RwLock::new(initial),
        }
    }

    pub fn record(&self, franco: &str, arabic: &str) {
        let key = franco.trim().to_ascii_lowercase();
        let val = arabic.trim();
        if key.is_empty() || val.is_empty() {
            return;
        }

        if let Ok(mut guard) = self.counts.write() {
            let entry = guard.entry(key).or_default();
            *entry.entry(val.to_string()).or_insert(0) += 1;
            self.persist_locked(&guard);
        }
    }

    pub fn boost_map(&self, franco: &str) -> HashMap<String, u32> {
        let key = franco.trim().to_ascii_lowercase();
        if let Ok(guard) = self.counts.read() {
            if let Some(map) = guard.get(&key) {
                return map.clone();
            }
        }
        HashMap::new()
    }

    pub fn clear(&self) {
        if let Ok(mut guard) = self.counts.write() {
            guard.clear();
            self.persist_locked(&guard);
        }
    }

    fn persist_locked(&self, map: &HashMap<String, HashMap<String, u32>>) {
        let Some(ref path) = self.file_path else {
            return;
        };
        if let Some(parent) = path.parent() {
            let _ = fs::create_dir_all(parent);
        }
        if let Ok(json) = serde_json::to_string_pretty(map) {
            let tmp = path.with_extension("json.tmp");
            if fs::write(&tmp, json).is_ok() {
                let _ = fs::rename(&tmp, path);
            }
        }
    }
}
