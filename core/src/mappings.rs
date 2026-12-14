//! Persistent user-defined Franco-Arab -> Arabic character or word mappings.
//!
//! Example: users can map `8` -> `ق` (overriding the default `8` -> `غ`),
//! or add custom slang shortcuts like `msa` -> `مساء الخير`.

use std::collections::HashMap;
use std::fs;
use std::path::PathBuf;
use std::sync::RwLock;

#[derive(Debug, Default)]
pub struct CustomMappings {
    file_path: Option<PathBuf>,
    /// lowercased franco key -> Arabic target (single char or full word/phrase)
    map: RwLock<HashMap<String, String>>,
}

impl CustomMappings {
    pub fn new(user_dir: Option<&str>) -> Self {
        let file_path = user_dir.map(|dir| PathBuf::from(dir).join("custom_mappings.json"));
        let mut initial = HashMap::new();

        if let Some(ref path) = file_path {
            if let Ok(data) = fs::read_to_string(path) {
                if let Ok(parsed) = serde_json::from_str::<HashMap<String, String>>(&data) {
                    initial = parsed;
                }
            }
        }

        Self {
            file_path,
            map: RwLock::new(initial),
        }
    }

    pub fn set(&self, franco: &str, arabic: &str) {
        let key = franco.trim().to_ascii_lowercase();
        let val = arabic.trim().to_string();
        if key.is_empty() || val.is_empty() {
            return;
        }
        if let Ok(mut guard) = self.map.write() {
            guard.insert(key, val);
            self.persist_locked(&guard);
        }
    }

    pub fn remove(&self, franco: &str) {
        let key = franco.trim().to_ascii_lowercase();
        if key.is_empty() {
            return;
        }
        if let Ok(mut guard) = self.map.write() {
            guard.remove(&key);
            self.persist_locked(&guard);
        }
    }

    pub fn snapshot(&self) -> HashMap<String, String> {
        self.map.read().map(|g| g.clone()).unwrap_or_default()
    }

    fn persist_locked(&self, map: &HashMap<String, String>) {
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
