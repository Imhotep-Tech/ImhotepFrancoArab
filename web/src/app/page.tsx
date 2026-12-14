import Image from "next/image";
import { InteractivePlayground } from "@/components/InteractivePlayground";
import { CopyCommandButton } from "@/components/CopyCommandButton";

const GITHUB_REPO = "https://github.com/imhotep-tech/ImhotepFrancoArab";
const GITHUB_RELEASES = `${GITHUB_REPO}/releases/latest`;
const GITHUB_ISSUES = `${GITHUB_REPO}/issues`;
const IMHOTEP_TECH_URL = "https://imhotep-tech.com";

const SHIPPED_FEATURES = [
  {
    title: "Sub-2ms Local Rust Core",
    body: "Compiled natively into imhotep-core with zero cloud calls, zero telemetry, and instant keystroke response.",
  },
  {
    title: "Cursor-Anchored Candidate HUD",
    body: "Floating Navy & Gold panel tracks your text caret via macOS Accessibility API (including Chromium/Electron) with smart mouse fallback.",
  },
  {
    title: "Interactive Shortcut Recorder",
    body: "Capture any key combination (⌥Space, ⌃⇧A) or double-press modifier (2× Right Shift). The same shortcut starts and stops.",
  },
  {
    title: "Egyptian Arabic + MSA Lexicon",
    body: "Built-in Egyptian phonology (2→ء/ق, 3→ع, 5→خ, 6→ط, 7→ح, 8→غ, 9→ص, g→ج) paired with Modern Standard Arabic.",
  },
  {
    title: "Custom Character & Word Mappings",
    body: "Switch digit 8 between غ (default) and ق in one click, or add your own custom Franco → Arabic rules in Settings.",
  },
  {
    title: "Auto-English & Code Detection",
    body: "Automatically preserves English words, URLs, emails, camelCase, snake_case, and acronyms — plus Esc always keeps raw text.",
  },
  {
    title: "Local Personal Learning",
    body: "Remembers which Arabic candidates you pick most often and ranks them higher locally in Application Support.",
  },
  {
    title: "Native Menu Bar App",
    body: "Lives quietly in the macOS menu bar with a gold active indicator, transparent Navy Settings window, and Launch at Login.",
  },
];

const FRANCO_RULES = [
  { key: "2", ar: "ء / أ / ق", ex: "2albi → قلبي" },
  { key: "3", ar: "ع", ex: "3amel → عامل" },
  { key: "5", ar: "خ", ex: "5alas → خلاص" },
  { key: "6", ar: "ط", ex: "6ayeb → طيب" },
  { key: "7", ar: "ح", ex: "7abibi → حبيبي" },
  { key: "8", ar: "غ (or ق)", ex: "8alat → غلط" },
  { key: "9", ar: "ص", ex: "9aba7 → صباح" },
  { key: "g", ar: "ج", ex: "gameel → جميل" },
  { key: "sh", ar: "ش", ex: "shokran → شكراً" },
  { key: "kh", ar: "خ", ex: "khales → خالص" },
];

const ROADMAP = [
  {
    platform: "macOS (13+)",
    status: "Shipped — v0.1",
    live: true,
    details:
      "Native Swift/AppKit menu bar app linked against the Rust imhotep-core static library. Ready to download or build with Command Line Tools.",
    ctaLabel: "Download Latest Release",
    ctaHref: GITHUB_RELEASES,
  },
  {
    platform: "Windows",
    status: "Upcoming — Seeking Contributors",
    live: false,
    details:
      "Native Windows Text Services Framework (TSF) IME or system tray app powered by the existing Rust imhotep-core engine & C ABI.",
    ctaLabel: "Claim Windows Issue",
    ctaHref: GITHUB_ISSUES,
  },
  {
    platform: "Linux",
    status: "Upcoming — Seeking Contributors",
    live: false,
    details:
      "IBus and Fcitx5 engine wrapping imhotep-core for X11 and Wayland desktops with full automated and manual testing.",
    ctaLabel: "Claim Linux Issue",
    ctaHref: GITHUB_ISSUES,
  },
  {
    platform: "Android & More Dialects",
    status: "Upcoming — Planned",
    live: false,
    details:
      "Standalone Android InputMethodService keyboard via JNI (cargo-ndk), plus Levantine, Gulf, and Maghrebi lexicon packs.",
    ctaLabel: "Join Roadmap on GitHub",
    ctaHref: GITHUB_ISSUES,
  },
];

const BUILD_COMMAND = "./scripts/build_macos.sh && open dist/ImhotepFrancoArab.app";

export default function HomePage() {
  return (
    <>
      {/* Pure CSS Scroll Progress Bar (Modern Web Guidance) */}
      <div className="scroll-progress" aria-hidden="true" />

      <header className="site-header">
        <div className="container header-inner">
          <a href="#" className="brand-lockup">
            <Image
              src="/logo.jpg"
              alt="Imhotep FrancoArab emblem"
              width={40}
              height={40}
              priority
              className="brand-logo"
            />
            <div>
              <span className="brand-title">IMHOTEP FRANCOARAB</span>
              <span className="brand-sub">by Imhotep Tech</span>
            </div>
          </a>

          <nav className="nav-links" aria-label="Primary navigation">
            <a href="#playground">Try Live</a>
            <a href="#features">Features</a>
            <a href="#mappings">Mappings</a>
            <a href="#download">Download</a>
            <a href="#roadmap">Roadmap</a>
            <a href={IMHOTEP_TECH_URL} target="_blank" rel="noopener noreferrer">
              imhotep-tech.com ↗
            </a>
          </nav>

          <a
            href={GITHUB_RELEASES}
            target="_blank"
            rel="noopener noreferrer"
            className="btn-primary"
          >
            Download macOS
          </a>
        </div>
      </header>

      <main>
        {/* Hero + Interactive Live Playground */}
        <section className="hero">
          <div className="container hero-grid">
            <div className="hero-enter">
              <div className="eyebrow">
                <span>v0.1.0</span>
                <span>•</span>
                <span>macOS 13+</span>
                <span>•</span>
                <span>100% Offline</span>
                <span>•</span>
                <span>MIT</span>
              </div>

              <h1>
                Type <span className="gold-text">Franco-Arab</span>. Watch Arabic
                appear under your cursor.
              </h1>

              <p className="hero-lead">
                A native, local macOS menu bar utility powered by a sub-2ms Rust
                engine. Press your custom shortcut anywhere on your Mac, pick
                Arabic candidates with arrow keys or <span className="mono">Space</span>,
                and press the same shortcut to stop.
              </p>

              <div className="hero-actions">
                <a
                  href={GITHUB_RELEASES}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="btn-primary"
                >
                  Download from GitHub Releases
                </a>
                <a
                  href={GITHUB_REPO}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="btn-secondary"
                >
                  View Source on GitHub
                </a>
              </div>

              <div className="family-citation">
                <span>Part of the</span>
                <a
                  href={IMHOTEP_TECH_URL}
                  target="_blank"
                  rel="noopener noreferrer"
                >
                  Imhotep Tech (imhotep-tech.com)
                </a>
                <span>open-source family.</span>
              </div>
            </div>

            <InteractivePlayground />
          </div>
        </section>

        {/* Shipped v0.1 Features */}
        <section className="section" id="features">
          <div className="container">
            <div className="section-header reveal-card">
              <div className="section-kicker">Shipped in v0.1</div>
              <h2>Real features, built natively for daily typing</h2>
              <p>
                Every feature below is live today in the open-source macOS app
                and backed by automated Rust and Swift FFI tests.
              </p>
            </div>

            <div className="feature-grid">
              {SHIPPED_FEATURES.map((f) => (
                <article key={f.title} className="card reveal-card">
                  <span className="card-tag tag-live">Available Now</span>
                  <h3>{f.title}</h3>
                  <p>{f.body}</p>
                </article>
              ))}
            </div>
          </div>
        </section>

        {/* Franco-Arab Rules Explorer */}
        <section className="section" id="mappings">
          <div className="container">
            <div className="section-header reveal-card">
              <div className="section-kicker">Egyptian + MSA Phonology</div>
              <h2>Built-in Franco rules, customizable in one click</h2>
              <p>
                Digit <span className="mono">8</span> defaults to{" "}
                <span className="arabic">غ</span> (majority Egyptian usage), and
                you can flip it to <span className="arabic">ق</span> or add any
                custom character or word mapping in Settings.
              </p>
            </div>

            <div className="rules-grid">
              {FRANCO_RULES.map((r) => (
                <div key={r.key} className="rule-card reveal-card">
                  <div className="rule-pair">
                    <span className="rule-key mono">{r.key}</span>
                    <span className="rule-ar arabic" dir="rtl">
                      {r.ar}
                    </span>
                  </div>
                  <span className="rule-example mono">{r.ex}</span>
                </div>
              ))}
            </div>
          </div>
        </section>

        {/* Direct Download & Local Build */}
        <section className="section" id="download">
          <div className="container">
            <div className="section-header reveal-card">
              <div className="section-kicker">Get Started</div>
              <h2>Download directly from GitHub Releases</h2>
              <p>
                Grab the prebuilt macOS app from GitHub Releases or compile it
                locally in seconds with Apple Command Line Tools and Rust.
              </p>
            </div>

            <div className="download-grid">
              <div className="card reveal-card">
                <span className="card-tag tag-live">Recommended</span>
                <h3>Direct Download (macOS 13+)</h3>
                <p>
                  Download the latest <span className="mono">ImhotepFrancoArab.app</span>{" "}
                  from GitHub Releases, launch it, and grant Accessibility
                  access once in System Settings.
                </p>
                <div style={{ marginTop: "18px" }}>
                  <a
                    href={GITHUB_RELEASES}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="btn-primary"
                  >
                    Open GitHub Releases ↗
                  </a>
                </div>
              </div>

              <div className="card reveal-card">
                <span className="card-tag tag-live">No Xcode Required</span>
                <h3>Build from Source</h3>
                <p>
                  Builds natively with Apple Command Line Tools and Rust — zero
                  full Xcode installation required.
                </p>
                <div className="code-block mono">
                  <code>{BUILD_COMMAND}</code>
                  <CopyCommandButton command={BUILD_COMMAND} />
                </div>
              </div>
            </div>
          </div>
        </section>

        {/* Cross-Platform Roadmap */}
        <section className="section" id="roadmap">
          <div className="container">
            <div className="section-header reveal-card">
              <div className="section-kicker">Open-Source Roadmap</div>
              <h2>Shipped on macOS. Seeking contributors for Windows & Linux.</h2>
              <p>
                All linguistic logic lives once in <span className="mono">imhotep-core</span>{" "}
                (Rust + C ABI). Claim an issue on GitHub to bring Imhotep
                FrancoArab to your favorite platform.
              </p>
            </div>

            <div className="roadmap-grid">
              {ROADMAP.map((item) => (
                <article key={item.platform} className="card reveal-card">
                  <span
                    className={`card-tag ${
                      item.live ? "tag-live" : "tag-upcoming"
                    }`}
                  >
                    {item.status}
                  </span>
                  <h3>{item.platform}</h3>
                  <p style={{ marginBottom: "16px" }}>{item.details}</p>
                  <a
                    href={item.ctaHref}
                    target="_blank"
                    rel="noopener noreferrer"
                    className={item.live ? "btn-primary" : "btn-secondary"}
                    style={{ width: "100%" }}
                  >
                    {item.ctaLabel}
                  </a>
                </article>
              ))}
            </div>
          </div>
        </section>
      </main>

      <footer className="site-footer">
        <div className="container footer-inner">
          <div>
            <strong style={{ color: "var(--imhotep-gold-bright)" }}>
              Imhotep FrancoArab
            </strong>{" "}
            <span style={{ color: "var(--imhotep-sand)" }}>
              — An open-source project by{" "}
              <a
                href={IMHOTEP_TECH_URL}
                target="_blank"
                rel="noopener noreferrer"
                style={{ color: "var(--imhotep-gold-bright)", textDecoration: "underline" }}
              >
                Imhotep Tech (imhotep-tech.com)
              </a>
              .
            </span>
            <div
              style={{
                fontSize: "0.78rem",
                color: "var(--imhotep-sand)",
                marginTop: "6px",
              }}
            >
              Built with Google Antigravity AI (Gemini 4 Neon Medium Thinking) •
              MIT License
            </div>
          </div>

          <div className="footer-links">
            <a href={IMHOTEP_TECH_URL} target="_blank" rel="noopener noreferrer">
              imhotep-tech.com
            </a>
            <a href={GITHUB_REPO} target="_blank" rel="noopener noreferrer">
              GitHub
            </a>
            <a href={GITHUB_RELEASES} target="_blank" rel="noopener noreferrer">
              Releases
            </a>
            <a href={GITHUB_ISSUES} target="_blank" rel="noopener noreferrer">
              Issues
            </a>
            <a
              href={`${GITHUB_REPO}/blob/main/CONTRIBUTING.md`}
              target="_blank"
              rel="noopener noreferrer"
            >
              Contributing
            </a>
            <a
              href={`${GITHUB_REPO}/blob/main/AGENTS.md`}
              target="_blank"
              rel="noopener noreferrer"
            >
              AGENTS.md
            </a>
          </div>
        </div>
      </footer>
    </>
  );
}
