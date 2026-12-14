"use client";

import Image from "next/image";
import { useEffect, useState } from "react";
import { InteractivePlayground } from "@/components/InteractivePlayground";
import { CopyCommandButton } from "@/components/CopyCommandButton";
import { COPY, type Locale } from "@/lib/i18n";

const GITHUB_REPO = "https://github.com/Imhotep-Tech/ImhotepFrancoArab";
const GITHUB_RELEASES = `${GITHUB_REPO}/releases/latest`;
const GITHUB_ISSUES = `${GITHUB_REPO}/issues`;
const IMHOTEP_TECH_URL = "https://imhotep-tech.com";
const BUILD_COMMAND = "./scripts/build_macos.sh && open dist/ImhotepFrancoArab.app";

const FRANCO_RULES = [
  { key: "2", ar: "ء / أ / ق", ex: "2albi → قلبي" },
  { key: "3", ar: "ع", ex: "3amel → عامل" },
  { key: "5", ar: "خ", ex: "5alas → خلاص" },
  { key: "6", ar: "ط", ex: "6ayeb → طيب" },
  { key: "7", ar: "ح", ex: "7abibi → حبيبي" },
  { key: "8", ar: "غ / ق", ex: "8alat → غلط" },
  { key: "9", ar: "ص", ex: "9aba7 → صباح" },
  { key: "g", ar: "ج", ex: "gameel → جميل" },
  { key: "sh", ar: "ش", ex: "shokran → شكراً" },
  { key: "kh", ar: "خ", ex: "khales → خالص" },
];

const LOCALE_OPTIONS: { id: Locale; label: string; isArabic?: boolean }[] = [
  { id: "en", label: "EN" },
  { id: "ar", label: "عربي", isArabic: true },
  { id: "franco", label: "Franco" },
];

export function HomeClient() {
  const [locale, setLocale] = useState<Locale>("en");

  useEffect(() => {
    try {
      const saved = window.localStorage.getItem("imhotep_locale");
      if (saved === "en" || saved === "ar" || saved === "franco") {
        setLocale(saved);
      }
    } catch {
      // ignore storage errors
    }
  }, []);

  const copy = COPY[locale];

  useEffect(() => {
    document.documentElement.dir = copy.dir;
    document.documentElement.lang = locale === "ar" ? "ar" : "en";
    try {
      window.localStorage.setItem("imhotep_locale", locale);
    } catch {
      // ignore storage errors
    }
  }, [locale, copy.dir]);

  return (
    <div dir={copy.dir} className={locale === "ar" ? "locale-ar" : "locale-ltr"}>
      {/* Pure CSS Scroll Progress Bar */}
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
              <span className="brand-sub">{copy.brandSub}</span>
            </div>
          </a>

          <nav className="nav-links" aria-label="Primary navigation">
            <a href="#playground">{copy.nav.tryLive}</a>
            <a href="#features">{copy.nav.features}</a>
            <a href="#mappings">{copy.nav.mappings}</a>
            <a href="#download">{copy.nav.download}</a>
            <a href="#roadmap">{copy.nav.roadmap}</a>
          </nav>

          <div className="header-actions">
            <div className="lang-switcher" role="group" aria-label="Website language">
              {LOCALE_OPTIONS.map((opt) => (
                <button
                  key={opt.id}
                  type="button"
                  onClick={() => setLocale(opt.id)}
                  className={`lang-btn ${locale === opt.id ? "active" : ""} ${
                    opt.isArabic ? "arabic" : ""
                  }`}
                  aria-pressed={locale === opt.id}
                >
                  {opt.label}
                </button>
              ))}
            </div>

            <a
              href={GITHUB_RELEASES}
              target="_blank"
              rel="noopener noreferrer"
              className="btn-primary header-cta"
            >
              {copy.nav.downloadBtn}
            </a>
          </div>
        </div>
      </header>

      <main>
        {/* Hero + Interactive Live Playground */}
        <section className="hero">
          <div className="container hero-grid">
            <div className="hero-enter">
              <div className="eyebrow">
                {copy.hero.eyebrowBadges.map((badge, idx) => (
                  <span key={badge}>
                    {idx > 0 ? "• " : ""}
                    {badge}
                  </span>
                ))}
              </div>

              <h1>
                {copy.hero.titlePrefix}
                <span className="gold-text">{copy.hero.titleHighlight}</span>
                {copy.hero.titleSuffix}
              </h1>

              <p className="hero-lead">
                {copy.hero.leadBeforeKey}
                <span className="mono">Space</span>
                {copy.hero.leadAfterKey}
              </p>

              <div className="hero-actions">
                <a
                  href={GITHUB_RELEASES}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="btn-primary"
                >
                  {copy.hero.downloadCta}
                </a>
                <a
                  href={GITHUB_REPO}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="btn-secondary"
                >
                  {copy.hero.sourceCta}
                </a>
              </div>

              <div className="family-citation">
                <span>{copy.hero.familyPrefix}</span>
                <a
                  href={IMHOTEP_TECH_URL}
                  target="_blank"
                  rel="noopener noreferrer"
                >
                  Imhotep Tech (imhotep-tech.com)
                </a>
                <span>{copy.hero.familySuffix}</span>
              </div>
            </div>

            <InteractivePlayground copy={copy.playground} />
          </div>
        </section>

        {/* Shipped Features */}
        <section className="section" id="features">
          <div className="container">
            <div className="section-header reveal-card">
              <div className="section-kicker">{copy.features.kicker}</div>
              <h2>{copy.features.heading}</h2>
              <p>{copy.features.sub}</p>
            </div>

            <div className="feature-grid">
              {copy.features.items.map((f) => (
                <article key={f.title} className="card reveal-card">
                  <span className="card-tag tag-live">{copy.features.liveTag}</span>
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
              <div className="section-kicker">{copy.mappings.kicker}</div>
              <h2>{copy.mappings.heading}</h2>
              <p>
                {copy.mappings.subBefore8}
                <span className="mono">8</span>
                {copy.mappings.subBetween}
                <span className="arabic">غ</span>
                {copy.mappings.subAfterQaf}
              </p>
            </div>

            <div className="rules-grid" dir="ltr">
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
              <div className="section-kicker">{copy.download.kicker}</div>
              <h2>{copy.download.heading}</h2>
              <p>{copy.download.sub}</p>
            </div>

            <div className="download-grid">
              <div className="card reveal-card">
                <span className="card-tag tag-live">{copy.download.directTag}</span>
                <h3>{copy.download.directTitle}</h3>
                <p>
                  {copy.download.directBodyBeforeApp}
                  <span className="mono">ImhotepFrancoArab.app</span>
                  {copy.download.directBodyAfterApp}
                </p>
                <div style={{ marginTop: "18px" }}>
                  <a
                    href={GITHUB_RELEASES}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="btn-primary"
                  >
                    {copy.download.directCta}
                  </a>
                </div>
              </div>

              <div className="card reveal-card">
                <span className="card-tag tag-live">{copy.download.sourceTag}</span>
                <h3>{copy.download.sourceTitle}</h3>
                <p>{copy.download.sourceBody}</p>
                <div className="code-block mono" dir="ltr">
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
              <div className="section-kicker">{copy.roadmap.kicker}</div>
              <h2>{copy.roadmap.heading}</h2>
              <p>
                {copy.roadmap.subBeforeCore}
                <span className="mono">imhotep-core</span>
                {copy.roadmap.subAfterCore}
              </p>
            </div>

            <div className="roadmap-grid">
              {copy.roadmap.items.map((item) => (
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
              {copy.footer.byPrefix}
              <a
                href={IMHOTEP_TECH_URL}
                target="_blank"
                rel="noopener noreferrer"
                style={{
                  color: "var(--imhotep-gold-bright)",
                  textDecoration: "underline",
                }}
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
              {copy.footer.builtWith}
            </div>
          </div>

          <div className="footer-links">
            <a href={IMHOTEP_TECH_URL} target="_blank" rel="noopener noreferrer">
              imhotep-tech.com
            </a>
            <a href={GITHUB_REPO} target="_blank" rel="noopener noreferrer">
              {copy.footer.github}
            </a>
            <a href={GITHUB_RELEASES} target="_blank" rel="noopener noreferrer">
              {copy.footer.releases}
            </a>
            <a href={GITHUB_ISSUES} target="_blank" rel="noopener noreferrer">
              {copy.footer.issues}
            </a>
            <a
              href={`${GITHUB_REPO}/blob/main/CONTRIBUTING.md`}
              target="_blank"
              rel="noopener noreferrer"
            >
              {copy.footer.contributing}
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
    </div>
  );
}
