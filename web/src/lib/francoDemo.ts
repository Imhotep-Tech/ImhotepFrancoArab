export interface DemoCandidate {
  text: string;
  source: "direct" | "custom" | "english" | "phonetic";
}

export interface DemoSuggestion {
  input: string;
  isEnglish: boolean;
  candidates: DemoCandidate[];
}

const DIRECT_EGYPTIAN_MSA: Record<string, string[]> = {
  ezayak: ["إزيك", "إزايك", "ازيك"],
  ezayek: ["إزيك", "ازيك"],
  "3amel": ["عامل", "عمل"],
  eh: ["إيه", "ايه"],
  "7abibi": ["حبيبي", "حبيب"],
  habibi: ["حبيبي", "حبيب"],
  "2albi": ["قلبي", "البي"],
  salam: ["سلام", "سلم"],
  mar7aba: ["مرحبا", "مرحباً"],
  shokran: ["شكراً", "شكر", "شكرا"],
  yalla: ["يلا", "يا الله"],
  mashi: ["ماشي", "مشي"],
  keda: ["كده", "كذا", "كدة"],
  "3ashan": ["عشان", "علشان"],
  mish: ["مش", "ماشي"],
  mesh: ["مش", "ماشي"],
  bardo: ["برضه", "برضو"],
  el7: ["الحمد لله"],
  el7amdulillah: ["الحمد لله"],
  inshallah: ["إن شاء الله", "ان شاء الله"],
  isa: ["إن شاء الله"],
  gameel: ["جميل", "جمال"],
  gamed: ["جامد", "جمد"],
  tamam: ["تمام", "تم"],
  khalas: ["خلاص", "خالص"],
  "5alas": ["خلاص", "خالص"],
  masr: ["مصر", "مصري"],
  ya: ["يا"],
  ana: ["أنا", "انا"],
  enta: ["إنت", "أنت"],
  e7na: ["إحنا", "احنا"],
  delwa2ti: ["دلوقتي", "الوقت"],
  bokra: ["بكره", "بكرة"],
  feen: ["فين"],
  emta: ["إمتى", "امتى"],
  leih: ["ليه"],
  meen: ["مين", "من"],
  kwayes: ["كويس", "كويسة"],
  "7elw": ["حلو", "حلوة"],
  "2ahwa": ["قهوة", "قوة"],
  shay: ["شاي"],
  imhotep: ["إمحوتب", "إمحوتب تك"],
  "3arabi": ["عربي", "العربية"],
  franco: ["فرانكو"],
  saba7: ["صباح"],
  el5eir: ["الخير"],
  ma3lesh: ["معلش"],
  wallahi: ["والله"],
  ya3ni: ["يعني"],
  tab3an: ["طبعاً", "طبعا"],
  momken: ["ممكن"],
  lazem: ["لازم"],
  akid: ["أكيد"],
  "8alat": ["غلط"],
  ghalat: ["غلط"],
  "8ali": ["غالي"],
  "8areeb": ["غريب", "قريب"],
  "8ahwa": ["قهوة", "غوة"],
  "8alb": ["قلب", "غلب"],
  "8amar": ["قمر", "غمر"],
};

const ENGLISH_WORDS = new Set([
  "meeting",
  "project",
  "keyboard",
  "macos",
  "windows",
  "linux",
  "android",
  "github",
  "vercel",
  "offline",
  "native",
  "shortcut",
  "cursor",
  "please",
  "thanks",
  "hello",
  "world",
  "code",
  "open",
  "source",
  "fast",
  "local",
  "swift",
  "rust",
  "today",
  "tomorrow",
  "design",
  "release",
  "download",
  "feature",
  "custom",
  "settings",
]);

function isEnglishToken(raw: string): boolean {
  const trimmed = raw.trim();
  if (!trimmed) return false;
  if (
    trimmed.includes("://") ||
    trimmed.includes("@") ||
    trimmed.includes("/") ||
    trimmed.includes("_") ||
    trimmed.endsWith(".com") ||
    trimmed.endsWith(".dev") ||
    trimmed.endsWith(".org")
  ) {
    return true;
  }
  if (/^\d+([.,]\d+)*$/.test(trimmed)) return true;

  // Words mixing letters + Franco digits are NEVER English
  if (/[a-zA-Z]/.test(trimmed) && /[2356789]/.test(trimmed)) {
    return false;
  }

  // ALL_CAPS acronyms or camelCase
  if (trimmed.length >= 2 && /^[A-Z]+$/.test(trimmed)) return true;
  if (/[a-z][A-Z]/.test(trimmed)) return true;

  return ENGLISH_WORDS.has(trimmed.toLowerCase());
}

function fallbackTransliterate(input: string, digit8: "غ" | "ق"): string {
  const lower = input.toLowerCase();
  let out = "";
  let i = 0;

  while (i < lower.length) {
    const pair = lower.slice(i, i + 2);
    if (pair === "sh" || pair === "ch") {
      out += "ش";
      i += 2;
      continue;
    }
    if (pair === "kh") {
      out += "خ";
      i += 2;
      continue;
    }
    if (pair === "gh" || pair === "3'") {
      out += "غ";
      i += 2;
      continue;
    }
    if (pair === "th") {
      out += "ث";
      i += 2;
      continue;
    }
    if ((pair === "el" || pair === "al") && i === 0 && lower.length > 2) {
      out += "ال";
      i += 2;
      continue;
    }
    if (pair === "ee" || pair === "ii") {
      out += "ي";
      i += 2;
      continue;
    }
    if (pair === "oo" || pair === "ou") {
      out += "و";
      i += 2;
      continue;
    }

    const ch = lower[i];
    const atStart = i === 0;
    const atEnd = i === lower.length - 1;
    const map: Record<string, string> = {
      "2": atStart ? "أ" : "ء",
      "3": "ع",
      "5": "خ",
      "6": "ط",
      "7": "ح",
      "8": digit8,
      "9": "ص",
      a: atStart ? "أ" : "ا",
      b: "ب",
      p: "ب",
      c: "ك",
      k: "ك",
      d: "د",
      e: atStart ? "إ" : atEnd ? "ه" : "",
      f: "ف",
      v: "ف",
      g: "ج",
      j: "ج",
      h: "ه",
      i: atStart ? "إ" : "ي",
      l: "ل",
      m: "م",
      n: "ن",
      o: "و",
      u: "و",
      w: "و",
      q: "ق",
      r: "ر",
      s: "س",
      t: "ت",
      y: "ي",
      z: "ز",
    };
    out += map[ch] ?? "";
    i += 1;
  }

  return out;
}

export function suggestFrancoDemo(raw: string, digit8: "غ" | "ق"): DemoSuggestion {
  const trimmed = raw.trim();
  if (!trimmed) {
    return { input: "", isEnglish: false, candidates: [] };
  }

  const lower = trimmed.toLowerCase();
  const isEng = isEnglishToken(trimmed);
  const candidates: DemoCandidate[] = [];
  const seen = new Set<string>();

  const push = (text: string, source: DemoCandidate["source"]) => {
    if (!text || seen.has(text)) return;
    seen.add(text);
    candidates.push({ text, source });
  };

  if (isEng) {
    push(trimmed, "english");
  }

  // Handle digit '8' custom override explicitly for demo words containing 8
  if (lower.includes("8")) {
    if (digit8 === "ق") {
      if (lower === "8ahwa") push("قهوة", "custom");
      if (lower === "8alb") push("قلب", "custom");
      if (lower === "8amar") push("قمر", "custom");
      if (lower === "8areeb") push("قريب", "custom");
      push(fallbackTransliterate(lower, "ق"), "custom");
      push(fallbackTransliterate(lower, "غ"), "phonetic");
    } else {
      if (lower === "8alat") push("غلط", "direct");
      if (lower === "8ali") push("غالي", "direct");
      if (lower === "8areeb") push("غريب", "direct");
      push(fallbackTransliterate(lower, "غ"), "direct");
      push(fallbackTransliterate(lower, "ق"), "phonetic");
    }
  } else if (DIRECT_EGYPTIAN_MSA[lower]) {
    for (const w of DIRECT_EGYPTIAN_MSA[lower]) {
      push(w, "direct");
    }
  }

  const fb = fallbackTransliterate(lower, digit8);
  push(fb, "phonetic");

  return {
    input: trimmed,
    isEnglish: isEng,
    candidates: candidates.slice(0, 5),
  };
}
