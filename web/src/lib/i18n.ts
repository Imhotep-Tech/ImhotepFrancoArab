export type Locale = "en" | "ar" | "franco";

export interface FeatureCopy {
  title: string;
  body: string;
}

export interface RoadmapCopy {
  platform: string;
  status: string;
  live: boolean;
  details: string;
  ctaLabel: string;
  ctaHref: string;
}

export interface SiteCopy {
  dir: "ltr" | "rtl";
  brandSub: string;
  nav: {
    tryLive: string;
    features: string;
    mappings: string;
    download: string;
    roadmap: string;
    downloadBtn: string;
  };
  hero: {
    eyebrowBadges: string[];
    titlePrefix: string;
    titleHighlight: string;
    titleSuffix: string;
    leadBeforeKey: string;
    leadAfterKey: string;
    downloadCta: string;
    sourceCta: string;
    familyPrefix: string;
    familySuffix: string;
  };
  playground: {
    activeLabel: string;
    pausedLabel: string;
    toggleTitle: string;
    outputPlaceholder: string;
    inputPlaceholder: string;
    clearBtn: string;
    hintKeys: string;
    samplesLabel: string;
  };
  features: {
    kicker: string;
    heading: string;
    sub: string;
    liveTag: string;
    items: FeatureCopy[];
  };
  mappings: {
    kicker: string;
    heading: string;
    subBefore8: string;
    subBetween: string;
    subAfterQaf: string;
  };
  download: {
    kicker: string;
    heading: string;
    sub: string;
    directTag: string;
    directTitle: string;
    directBodyBeforeApp: string;
    directBodyAfterApp: string;
    directCta: string;
    sourceTag: string;
    sourceTitle: string;
    sourceBody: string;
  };
  roadmap: {
    kicker: string;
    heading: string;
    subBeforeCore: string;
    subAfterCore: string;
    upcomingTag: string;
    items: RoadmapCopy[];
  };
  footer: {
    byPrefix: string;
    builtWith: string;
    github: string;
    releases: string;
    issues: string;
    contributing: string;
  };
}

const GITHUB_REPO = "https://github.com/Imhotep-Tech/ImhotepFrancoArab";
const GITHUB_RELEASES = `${GITHUB_REPO}/releases/latest`;
const GITHUB_ISSUES = `${GITHUB_REPO}/issues`;

export const COPY: Record<Locale, SiteCopy> = {
  en: {
    dir: "ltr",
    brandSub: "by Imhotep Tech",
    nav: {
      tryLive: "Try Live",
      features: "Features",
      mappings: "Mappings",
      download: "Download",
      roadmap: "Roadmap",
      downloadBtn: "Download macOS",
    },
    hero: {
      eyebrowBadges: ["No Arabic Keyboard", "No Stickers Needed", "macOS 13+", "100% Offline"],
      titlePrefix: "Write ",
      titleHighlight: "Arabic",
      titleSuffix: " without an Arabic keyboard — or ugly stickers.",
      leadBeforeKey:
        "Built for people who don’t have Arabic letters on their keyboard and hate putting stickers on their laptop, yet still need to write naturally in Arabic. Press one shortcut anywhere on macOS, type in Franco-Arab, pick with arrow keys or ",
      leadAfterKey:
        ", and press the same shortcut to stop — powered by a sub-2ms Rust engine + macOS’s built-in offline Arabic dictionary.",
      downloadCta: "Download for macOS",
      sourceCta: "View Source on GitHub",
      familyPrefix: "Part of the",
      familySuffix: "open-source family.",
    },
    playground: {
      activeLabel: "Franco ON",
      pausedLabel: "Paused",
      toggleTitle: "Toggle Franco-Arab mode",
      outputPlaceholder: "Your Arabic text will appear here...",
      inputPlaceholder: "Type Franco here (e.g. ezayak, 7abibi, 8alat)...",
      clearBtn: "Clear",
      hintKeys: "Space / Enter to commit • ↑↓ / Tab to choose • Esc keeps English",
      samplesLabel: "Try examples:",
    },
    features: {
      kicker: "Built for Sticker-Free Arabic Typing",
      heading: "Keep your clean keyboard. Write real Arabic anywhere.",
      sub: "Every feature below is shipped today in the open-source macOS app and backed by automated Rust and Swift FFI tests.",
      liveTag: "Available Now",
      items: [
        {
          title: "Open-Vocabulary + macOS Arabic Dictionary",
          body: "Maps any Franco-Arab word via K-best phonetic beam search (2→ء/ق, 3→ع, 5→خ, 6→ط, 7→ح, 8→غ, 9→ص, g→ج) and refines suggestions offline using macOS’s built-in Arabic dictionary (NSSpellChecker) — no giant static word list required.",
        },
        {
          title: "Zero-Freeze Native Menu Bar App",
          body: "Runs a listen-only event tap with a narrowed shortcut mask when idle and processes transliteration off the callback thread—living quietly in the menu bar without ever freezing macOS input.",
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
          title: "Sub-2ms Local Rust Core",
          body: "Compiled natively into imhotep-core with zero cloud calls, zero telemetry, and instant keystroke response.",
        },
      ],
    },
    mappings: {
      kicker: "Egyptian + MSA Phonology",
      heading: "Built-in Franco rules, customizable in one click",
      subBefore8: "Digit ",
      subBetween: " defaults to ",
      subAfterQaf:
        " (majority Egyptian usage), and you can flip it to ق or add any custom character or word mapping in Settings.",
    },
    download: {
      kicker: "Get Started",
      heading: "Download directly from GitHub Releases",
      sub: "Grab the prebuilt macOS app from GitHub Releases or compile it locally in seconds with Apple Command Line Tools and Rust.",
      directTag: "Recommended",
      directTitle: "Direct Download (macOS 13+)",
      directBodyBeforeApp: "Download the latest ",
      directBodyAfterApp:
        " from GitHub Releases, launch it, and grant Accessibility access once in System Settings.",
      directCta: "Open GitHub Releases ↗",
      sourceTag: "No Xcode Required",
      sourceTitle: "Build from Source",
      sourceBody:
        "Builds natively with Apple Command Line Tools and Rust — zero full Xcode installation required.",
    },
    roadmap: {
      kicker: "Open-Source Roadmap",
      heading: "Shipped on macOS. Seeking contributors for Windows & Linux.",
      subBeforeCore: "All linguistic logic lives once in ",
      subAfterCore:
        " (Rust + C ABI). Claim an issue on GitHub to bring Imhotep FrancoArab to your favorite platform.",
      upcomingTag: "Upcoming",
      items: [
        {
          platform: "macOS (13+)",
          status: "Shipped — v0.1",
          live: true,
          details:
            "Native Swift/AppKit menu bar app linked against the Rust imhotep-core static library + macOS built-in offline Arabic dictionary.",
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
            "Standalone Android InputMethodService keyboard via JNI (cargo-ndk), plus Levantine, Gulf, and Maghrebi dialect support.",
          ctaLabel: "Join Roadmap on GitHub",
          ctaHref: GITHUB_ISSUES,
        },
      ],
    },
    footer: {
      byPrefix: "— An open-source project by ",
      builtWith: "Built with Google Antigravity AI • MIT License",
      github: "GitHub",
      releases: "Releases",
      issues: "Issues",
      contributing: "Contributing",
    },
  },

  ar: {
    dir: "rtl",
    brandSub: "من Imhotep Tech",
    nav: {
      tryLive: "جرّب الآن",
      features: "المميزات",
      mappings: "قواعد الحروف",
      download: "تحميل",
      roadmap: "خارطة الطريق",
      downloadBtn: "تحميل لماك",
    },
    hero: {
      eyebrowBadges: ["بدون كيبورد عربي", "بدون استيكرز", "macOS 13+", "١٠٠٪ بدون إنترنت"],
      titlePrefix: "اكتب ",
      titleHighlight: "عربي",
      titleSuffix: " من غير كيبورد عربي — ومن غير ما تبوّظ اللابتوب بالاستيكرز.",
      leadBeforeKey:
        "معمول مخصوص للناس اللي معندهاش حروف عربي على الكيبورد ومش بتحب تلزق استيكرز على اللابتوب، بس محتاجين يكتبوا عربي طبيعي كل يوم. اضغط اختصار واحد في أي مكان على الماك، اكتب فرانكو عادي، واختار الكلمة العربي بالأسهم أو ",
      leadAfterKey:
        " واضغط نفس الاختصار عشان توقف — بمحرك Rust فائق السرعة (<2ms) مع قاموس ماك العربي المدمج بدون إنترنت.",
      downloadCta: "تحميل للماك (GitHub Releases)",
      sourceCta: "تصفّح الكود على GitHub",
      familyPrefix: "جزء من عائلة مشاريع",
      familySuffix: "مفتوحة المصدر.",
    },
    playground: {
      activeLabel: "الفرانكو شغّال",
      pausedLabel: "متوقف",
      toggleTitle: "تشغيل / إيقاف وضع الفرانكو",
      outputPlaceholder: "النص العربي هيظهر هنا...",
      inputPlaceholder: "اكتب فرانكو هنا (مثلاً: ezayak, 7abibi, 8alat)...",
      clearBtn: "مسح",
      hintKeys: "Space / Enter للاختيار • ↑↓ / Tab للتبديل • Esc يسيب الإنجليزي زي ما هو",
      samplesLabel: "جرّب أمثلة:",
    },
    features: {
      kicker: "كتابة عربي بدون استيكرز",
      heading: "حافظ على شكل الكيبورد بتاعك.. واكتب عربي في أي برنامج.",
      sub: "كل المميزات دي شغالة فعلياً اليوم في تطبيق الماك مفتوح المصدر ومختبرة باختبارات Rust و Swift آلية.",
      liveTag: "متاح الآن",
      items: [
        {
          title: "مفتوح المفردات + قاموس ماك العربي المدمج",
          body: "بيحوّل أي كلمة فرانكو بالبحث الصوتي الذكي (2→ء/ق، 3→ع، 5→خ، 6→ط، 7→ح، 8→غ، 9→ص، g→ج) ويراجع الاقتراحات بدون إنترنت باستخدام قاموس ماك العربي المدمج (NSSpellChecker) من غير الحاجة لملف كلمات ثابت ضخم.",
        },
        {
          title: "تطبيق ماك خفيف بدون تجميد للكيبورد",
          body: "بيشتغل في الخلفية بوضع استماع فقط (listen-only) وبمعالجة منفصلة عن خيط الكيبورد—عشان يعيش في شريط القوائم بهدوء ومن غير ما يهنّج الجهاز أبداً.",
        },
        {
          title: "قائمة اقتراحات تحت مؤشر الكتابة",
          body: "نافذة عائمة باللون الكحلي والذهبي بتتبع مؤشر الكتابة مباشرة في المتصفحات و VS Code و Slack و Notes.",
        },
        {
          title: "مسجّل اختصارات تفاعلي",
          body: "اختار أي اختصار (مثل ⌥Space) أو ضغطتين على زر تعديل (الافتراضي: ضغطتين Right Shift) للتشغيل والإيقاف.",
        },
        {
          title: "تخصيص الحروف والكلمات",
          body: "بدّل رقم 8 بين غ (الافتراضي) و ق بضغطة واحدة، أو أضف قواعدك الخاصة من الإعدادات.",
        },
        {
          title: "اكتشاف تلقائي للإنجليزي والكود",
          body: "بيحافظ تلقائياً على الكلمات الإنجليزية والروابط والإيميلات وأسماء المتغيرات، وزر Esc دايماً بيسيب الكلمة زي ما كتبتها.",
        },
        {
          title: "تعلّم محلي من أسلوبك",
          body: "بيتذكر الكلمات اللي بتختارها أكتر ويرفعها لأول القائمة تلقائياً، وكل البيانات محفوظة محلياً على جهازك فقط.",
        },
        {
          title: "نواة Rust محلية أسرع من 2ms",
          body: "بدون أي اتصال بالإنترنت، بدون تتبع، واستجابة فورية مع كل حرف بتكتبه.",
        },
      ],
    },
    mappings: {
      kicker: "قواعد العامية المصرية والفصحى",
      heading: "قواعد فرانكو جاهزة، وتقدر تعدّلها بضغطة واحدة",
      subBefore8: "رقم ",
      subBetween: " بيكتب ",
      subAfterQaf:
        " افتراضياً (الاستخدام المصري الأشهر)، وتقدر تحوّله لـ ق أو تضيف أي اختصار خاص بيك من الإعدادات.",
    },
    download: {
      kicker: "ابدأ الآن",
      heading: "حمّل التطبيق مباشرة من GitHub Releases",
      sub: "حمّل النسخة الجاهزة للماك أو ابنِ التطبيق محلياً في ثوانٍ باستخدام Command Line Tools و Rust.",
      directTag: "مُوصى به",
      directTitle: "تحميل مباشر (macOS 13+)",
      directBodyBeforeApp: "حمّل أحدث نسخة من ",
      directBodyAfterApp:
        " من GitHub Releases، شغّله، وفعّل صلاحية Accessibility مرة واحدة من إعدادات النظام.",
      directCta: "فتح GitHub Releases ↗",
      sourceTag: "لا يحتاج Xcode",
      sourceTitle: "البناء من الكود المصدري",
      sourceBody:
        "يُبنى محلياً بأدوات Apple Command Line Tools و Rust فقط — بدون الحاجة لتثبيت Xcode بالكامل.",
    },
    roadmap: {
      kicker: "خارطة الطريق مفتوحة المصدر",
      heading: "متاح على macOS.. ونرحّب بالمساهمين لويندوز ولينكس.",
      subBeforeCore: "كل منطق التحويل مبني مرة واحدة في ",
      subAfterCore:
        " (Rust + C ABI). اختر Issue على GitHub وساهم في جلب Imhotep FrancoArab لنظامك المفضل.",
      upcomingTag: "قريباً",
      items: [
        {
          platform: "macOS (13+)",
          status: "متاح الآن — v0.1",
          live: true,
          details:
            "تطبيق Swift/AppKit أصلي في شريط القوائم مربوط بنواة Rust imhotep-core وقاموس ماك العربي المدمج.",
          ctaLabel: "تحميل أحدث إصدار",
          ctaHref: GITHUB_RELEASES,
        },
        {
          platform: "Windows",
          status: "قريباً — نبحث عن مساهمين",
          live: false,
          details:
            "إضافة Windows Text Services Framework (TSF) أو تطبيق System Tray يعمل بنفس نواة Rust imhotep-core.",
          ctaLabel: "ساهم في نسخة ويندوز",
          ctaHref: GITHUB_ISSUES,
        },
        {
          platform: "Linux",
          status: "قريباً — نبحث عن مساهمين",
          live: false,
          details:
            "محرك IBus و Fcitx5 يعتمد على imhotep-core لأسطح مكتب X11 و Wayland.",
          ctaLabel: "ساهم في نسخة لينكس",
          ctaHref: GITHUB_ISSUES,
        },
        {
          platform: "Android ولهجات أخرى",
          status: "قريباً — مخطط له",
          live: false,
          details:
            "كيبورد أندرويد مستقل عبر JNI (cargo-ndk)، مع دعم أوسع للهجات الشامية والخليجية والمغاربية.",
          ctaLabel: "انضم لخارطة الطريق على GitHub",
          ctaHref: GITHUB_ISSUES,
        },
      ],
    },
    footer: {
      byPrefix: "— مشروع مفتوح المصدر من ",
      builtWith: "مبني بمساعدة Google Antigravity AI • رخصة MIT",
      github: "GitHub",
      releases: "الإصدارات",
      issues: "المشاكل والمقترحات",
      contributing: "المساهمة",
    },
  },

  franco: {
    dir: "ltr",
    brandSub: "men Imhotep Tech",
    nav: {
      tryLive: "Garrab Live",
      features: "El Momayezat",
      mappings: "El 7oroof",
      download: "Ta7meel",
      roadmap: "El Roadmap",
      downloadBtn: "Download macOS",
    },
    hero: {
      eyebrowBadges: ["Mafeesh Arabic Keyboard", "Men 8eir Stickers", "macOS 13+", "100% Offline"],
      titlePrefix: "Ekteb ",
      titleHighlight: "3arabi",
      titleSuffix: " men 8eir Arabic keyboard — w men 8eir ma tebawaz el laptop bel stickers.",
      leadBeforeKey:
        "Ma3mool makhsoos lel nas elli ma3andahash 7oroof 3arabi 3al keyboard w mesh bet7eb telza2 stickers 3al laptop, bas me7tageen yektebo 3arabi tabi3i kol youm. Doos shortcut wa7ed f ay makan 3al Mac, ekteb Franco 3adi, ekhtar bel arrows aw ",
      leadAfterKey:
        ", w doos nafs el shortcut 3ashan tewa2af — b Rust engine <2ms + qamoos el Mac el 3arabi 100% offline.",
      downloadCta: "Download lel Mac (GitHub)",
      sourceCta: "Shoof el Code 3ala GitHub",
      familyPrefix: "Goz2 men 3eilet",
      familySuffix: "el open-source.",
    },
    playground: {
      activeLabel: "Franco SHA8AL",
      pausedLabel: "Mew2af",
      toggleTitle: "Sha8al aw wa2af el Franco",
      outputPlaceholder: "El kalam el 3arabi hayezhar hena...",
      inputPlaceholder: "Ekteb Franco hena (masalan: ezayak, 7abibi, 8alat)...",
      clearBtn: "Emsa7",
      hintKeys: "Space / Enter 3ashan tektar • ↑↓ / Tab lel badayel • Esc yeseeb el English",
      samplesLabel: "Garrab amsela:",
    },
    features: {
      kicker: "Ekteb 3arabi Men 8eir Stickers",
      heading: "7afez 3ala shakl el keyboard beta3ak.. w ekteb 3arabi f ay app.",
      sub: "Kol el momayezat di sha8ala elnaharda f el macOS app el open-source w metgaraba b Rust w Swift FFI tests.",
      liveTag: "Sha8al Delwa2ti",
      items: [
        {
          title: "Open-Vocabulary + Qamoos el Mac el 3arabi",
          body: "Beye7awel ay kelma Franco b K-best phonetic beam search (2→ء/ق, 3→ع, 5→خ, 6→ط, 7→ح, 8→غ, 9→ص, g→ج) w beyrage3 el ektira7at offline b qamoos el Mac el 3arabi (NSSpellChecker) — men 8eir static word list kbeera.",
        },
        {
          title: "App Khafeef Men 8eir Freezing",
          body: "Beyeshta8al f el background b listen-only event tap w kol el processing barra el callback thread — 3ashan ma ye3melsh ay freeze lel keyboard aw el mouse abadan.",
        },
        {
          title: "Lista Ta7t el Cursor 3ala Tool",
          body: "Panel Navy & Gold betet7arak ma3 el cursor f Safari, Chrome, VS Code, Slack, w Notes.",
        },
        {
          title: "Ekhtar el Shortcut Beta3ak",
          body: "Saggel ay key combo (⌥Space, ⌃⇧A) aw double-press (el default: 2× Right Shift). Nafs el shortcut beysha8al w beywa2af.",
        },
        {
          title: "3addel el 7oroof w el Kalemat",
          body: "8ayyar raqam 8 bein غ (default) w ق b click wa7da, aw deef ay kelma/7arf khass beek f Settings.",
        },
        {
          title: "Beye3raf el English w el Code Lewa7do",
          body: "Beyeseeb el English, el links, el emails, camelCase, w snake_case zay ma homma — w Esc dayman beyeseeb el kalam raw.",
        },
        {
          title: "Beyet3allem Men Tare2tak Local",
          body: "Beyefteker el kalemat elli betektarha aktar w yetala3ha awel wa7da, w kol 7aga ma7fooza 3ala gehazak bas.",
        },
        {
          title: "Rust Core Local Asra3 men 2ms",
          body: "100% offline, mafeesh cloud, mafeesh tracking, w sor3a fawreya ma3 kol 7arf.",
        },
      ],
    },
    mappings: {
      kicker: "Qawa3ed el 3ameya el Masreya w el Fos7a",
      heading: "Qawa3ed Franco gahza, w te2dar te3adelha b click",
      subBefore8: "Raqam ",
      subBetween: " beyekteb ",
      subAfterQaf:
        " by default (el este5dam el Masri el ashhar), w te2dar te2lebo ق aw tedeef ay 7arf aw kelma f Settings.",
    },
    download: {
      kicker: "Ebda2 Delwa2ti",
      heading: "Download el app 3ala tool men GitHub Releases",
      sub: "Nazzel el nos5a el gahza lel Mac aw ebniha local f sawani b Apple Command Line Tools w Rust.",
      directTag: "Recommended",
      directTitle: "Download Mobasher (macOS 13+)",
      directBodyBeforeApp: "Nazzel a5er nos5a men ",
      directBodyAfterApp:
        " men GitHub Releases, efta7ha, w eddiha Accessibility permission marra wa7da f System Settings.",
      directCta: "Efta7 GitHub Releases ↗",
      sourceTag: "Men 8eir Xcode",
      sourceTitle: "Build men el Source Code",
      sourceBody:
        "Beye3mel build native b Apple Command Line Tools w Rust bas — mesh me7tag tenazzel Xcode kolo.",
    },
    roadmap: {
      kicker: "Open-Source Roadmap",
      heading: "Sha8al 3ala macOS.. w benedawwar 3ala contributors l Windows & Linux.",
      subBeforeCore: "Kol el engine mabni marra wa7da f ",
      subAfterCore:
        " (Rust + C ABI). Ekhtar issue 3ala GitHub w sa3edna neshaghalo 3ala Windows w Linux.",
      upcomingTag: "Qareeban",
      items: [
        {
          platform: "macOS (13+)",
          status: "Sha8al Delwa2ti — v0.1",
          live: true,
          details:
            "Native Swift/AppKit menu bar app marboot b Rust imhotep-core + qamoos el Mac el 3arabi el offline.",
          ctaLabel: "Download A5er Nos5a",
          ctaHref: GITHUB_RELEASES,
        },
        {
          platform: "Windows",
          status: "Qareeban — Seeking Contributors",
          live: false,
          details:
            "Native Windows Text Services Framework (TSF) IME aw system tray app b nafs el Rust imhotep-core.",
          ctaLabel: "Ekhtar Windows Issue",
          ctaHref: GITHUB_ISSUES,
        },
        {
          platform: "Linux",
          status: "Qareeban — Seeking Contributors",
          live: false,
          details:
            "IBus w Fcitx5 engine b imhotep-core l X11 w Wayland desktops.",
          ctaLabel: "Ekhtar Linux Issue",
          ctaHref: GITHUB_ISSUES,
        },
        {
          platform: "Android & More Dialects",
          status: "Qareeban — Planned",
          live: false,
          details:
            "Android InputMethodService keyboard b JNI (cargo-ndk), ma3 da3m Shami, Khaleeji, w Ma8rebi.",
          ctaLabel: "Shoof el Roadmap 3ala GitHub",
          ctaHref: GITHUB_ISSUES,
        },
      ],
    },
    footer: {
      byPrefix: "— Open-source project men ",
      builtWith: "Mabni b Google Antigravity AI • MIT License",
      github: "GitHub",
      releases: "Releases",
      issues: "Issues",
      contributing: "Contributing",
    },
  },
};
