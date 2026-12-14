"use client";

import { useState, useRef, type KeyboardEvent } from "react";
import { suggestFrancoDemo } from "@/lib/francoDemo";

const SAMPLE_WORDS = [
  "ezayak",
  "7abibi",
  "8alat",
  "8ahwa",
  "el7amdulillah",
  "2albi",
  "meeting",
  "https://imhotep-tech.com",
];

export function InteractivePlayground() {
  const [isActive, setIsActive] = useState(true);
  const [digit8, setDigit8] = useState<"غ" | "ق">("غ");
  const [committedText, setCommittedText] = useState("إزيك يا حبيبي ");
  const [buffer, setBuffer] = useState("8alat");
  const [selectedIndex, setSelectedIndex] = useState(0);
  const inputRef = useRef<HTMLInputElement>(null);

  const suggestion = suggestFrancoDemo(buffer, digit8);
  const safeSelected = Math.min(
    selectedIndex,
    Math.max(0, suggestion.candidates.length - 1)
  );

  const commitCandidate = (index: number, appendSpace: boolean) => {
    if (!buffer.trim()) return;
    const chosen = suggestion.candidates[index]?.text ?? buffer;
    setCommittedText((prev) => prev + chosen + (appendSpace ? " " : ""));
    setBuffer("");
    setSelectedIndex(0);
  };

  const commitRaw = () => {
    if (!buffer.trim()) return;
    setCommittedText((prev) => prev + buffer + " ");
    setBuffer("");
    setSelectedIndex(0);
  };

  const handleKeyDown = (e: KeyboardEvent<HTMLInputElement>) => {
    if (!isActive) return;

    if (e.key === "ArrowDown" || e.key === "Tab") {
      if (suggestion.candidates.length > 0) {
        e.preventDefault();
        setSelectedIndex((prev) => (prev + 1) % suggestion.candidates.length);
      }
      return;
    }

    if (e.key === "ArrowUp") {
      if (suggestion.candidates.length > 0) {
        e.preventDefault();
        setSelectedIndex(
          (prev) =>
            (prev - 1 + suggestion.candidates.length) %
            suggestion.candidates.length
        );
      }
      return;
    }

    if (e.key === " ") {
      if (buffer.trim()) {
        e.preventDefault();
        commitCandidate(safeSelected, true);
      }
      return;
    }

    if (e.key === "Enter") {
      if (buffer.trim()) {
        e.preventDefault();
        commitCandidate(safeSelected, false);
      }
      return;
    }

    if (e.key === "Escape") {
      if (buffer.trim()) {
        e.preventDefault();
        commitRaw();
      }
    }
  };

  const trySample = (word: string) => {
    setIsActive(true);
    setBuffer(word);
    setSelectedIndex(0);
    inputRef.current?.focus();
  };

  return (
    <div className="playground-window hero-enter-delayed" id="playground">
      <div className="window-bar">
        <div className="traffic-lights" aria-hidden="true">
          <span className="dot dot-red" />
          <span className="dot dot-yellow" />
          <span className="dot dot-green" />
        </div>

        <div className="window-controls">
          <button
            type="button"
            className={`pill-toggle ${isActive ? "active" : ""}`}
            onClick={() => setIsActive((v) => !v)}
            title="Simulate pressing your global toggle shortcut (2x Right Shift)"
          >
            <span className="mono">2× ⇧</span>
            <span>{isActive ? "ON ع" : "PAUSED"}</span>
          </button>

          <button
            type="button"
            className="pill-toggle"
            onClick={() => setDigit8((prev) => (prev === "غ" ? "ق" : "غ"))}
            title="Toggle how digit 8 maps (default غ or custom ق)"
          >
            <span className="mono">8 →</span>
            <span className="arabic">{digit8}</span>
          </button>
        </div>
      </div>

      <div className="playground-body">
        <div className="editor-surface">
          <div className="committed-line arabic" dir="auto">
            {committedText || "Start typing Franco-Arab below..."}
          </div>

          <div className="live-input-row">
            <input
              ref={inputRef}
              type="text"
              className="franco-input mono"
              value={buffer}
              onChange={(e) => {
                setBuffer(e.target.value);
                setSelectedIndex(0);
              }}
              onKeyDown={handleKeyDown}
              aria-label="Try typing Franco-Arab words here"
              placeholder={
                isActive
                  ? "Type Franco (e.g. ezayak, 7abibi, 8alat) + Space..."
                  : "Franco-Arab is PAUSED — click 2× ⇧ above to resume"
              }
            />
            {committedText && (
              <button
                type="button"
                className="sample-chip"
                onClick={() => {
                  setCommittedText("");
                  setBuffer("");
                  inputRef.current?.focus();
                }}
              >
                Clear
              </button>
            )}
          </div>

          {/* Live Floating Candidate HUD */}
          {isActive && buffer.trim() && suggestion.candidates.length > 0 && (
            <div
              className="candidate-hud hud-animate"
              role="listbox"
              aria-label="Arabic transliteration candidates"
              aria-live="polite"
            >
              <div className="hud-header">
                <span className="mono" style={{ color: "var(--imhotep-gold-bright)" }}>
                  {suggestion.input}
                </span>
                <span
                  className={`hud-badge ${
                    suggestion.isEnglish ? "hud-badge-en" : "hud-badge-ar arabic"
                  }`}
                >
                  {suggestion.isEnglish ? "EN AUTO" : "عربي"}
                </span>
              </div>

              <div className="hud-list">
                {suggestion.candidates.map((cand, idx) => {
                  const selected = idx === safeSelected;
                  return (
                    <button
                      key={`${cand.text}-${idx}`}
                      type="button"
                      role="option"
                      aria-selected={selected}
                      className={`hud-item ${selected ? "selected" : ""}`}
                      onClick={() => commitCandidate(idx, true)}
                    >
                      <span
                        className="mono"
                        style={{
                          fontSize: "0.75rem",
                          color: selected
                            ? "var(--imhotep-gold)"
                            : "var(--imhotep-sand)",
                        }}
                      >
                        {idx + 1}
                      </span>
                      <span
                        className={cand.source === "english" ? "mono" : "arabic"}
                        dir={cand.source === "english" ? "ltr" : "rtl"}
                      >
                        {cand.text}
                      </span>
                    </button>
                  );
                })}
              </div>

              <div className="hud-footer">
                <span>Space ↵ Commit · ↑↓ Choose · Esc Keep EN</span>
                <span style={{ color: "var(--imhotep-gold)" }}>IMHOTEP</span>
              </div>
            </div>
          )}
        </div>

        <div className="sample-chips" aria-label="Try example Franco-Arab words">
          {SAMPLE_WORDS.map((word) => (
            <button
              key={word}
              type="button"
              className="sample-chip mono"
              onClick={() => trySample(word)}
            >
              {word}
            </button>
          ))}
        </div>
      </div>
    </div>
  );
}
