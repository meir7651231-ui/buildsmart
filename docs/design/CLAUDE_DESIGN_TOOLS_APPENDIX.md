# נספח: כלים חיצוניים, connectors ומשטחים — יכולות העיצוב של Claude

> הקטלוג הראשי (יכולות נטיביות + דוגמאות): [`CLAUDE_DESIGN_CAPABILITIES.md`](CLAUDE_DESIGN_CAPABILITIES.md). כאן: מה שמחייב כלי, חיבור או משטח אחר.

> נכתב: 2026-12-07 · ענף `claude/design-capabilities` · סשן Claude Code בענן (container).
> **שיטה:** כל שורה סומנה לפי מה שנבדק **בפועל בסשן הזה** (קריאה לכלי / טעינת skill / הרצה).
> מקרא עמודת "נבדק": ✅ נבדק בפועל · 🔎 נמצא בקטלוג/רישום (קריאת-מטא בלבד, לא הופעל) · ❌ נוסה ונחסם · ⚪ לא אומת (והסיבה).
> **לא בוצע שום publish / התקנה / חיבור / שליחה.** כל הבדיקות היו קריאה-בלבד או הרצה מקומית ב-scratchpad.

---

## סיכום מהיר

| קטגוריה | נמצאו | זמין עכשיו בלי פעולה של מאיר |
|---|---|---|
| A. Artifact types (תוצרים מוכנים ב-claude.ai) | 7 | כולם (יצירה = publish → דורש אישור) |
| B. יכולות runtime של Artifact | 14 + `permissions` מובנה | כולן (בתוך Artifact שמפורסם) |
| C. Skills מותקנים רלוונטיים לעיצוב | 13 | כולם |
| D. Plugins בקטלוג (לא מותקנים) | 30 | 0 — כולם דורשים התקנה |
| E. Connectors (MCP) בקטלוג | 24 עיצוביים/סמוכים | 0 — אף אחד לא מחובר |
| F. כלי סשן מיוחדים (DesignSync וכו׳) | 3 | 1 (DesignSync חסום — דורש login) |
| G. כלים מקומיים ב-container | 13 | 12 (Flutter SDK הותקן בסשן; inkscape/rsvg/svgo/gs חסרים) |
| **סה״כ** | **~104 פריטים** (+ ~20 משטחים/מוצרים בסעיף 0) | |

---

## 0. מפת שלוש עמודות — כל יכולות העיצוב של Claude, בכל המשטחים

> לפי הבהרת היקף מהבעלים: כל היכולות של Claude, לא רק מה שמותקן בסשן.
> **1** = זמין ונבדק בפועל בסשן הזה · **2** = זמין ל-Claude אבל דורש הפעלה/התקנה/התחברות של מאיר · **3** = קיים במוצר/משטח אחר של Claude (איפה ואיך).
> פרטים, מגבלות וקישורים: בסעיפים A–I למטה ובסעיף I (מקורות).

### עמודה 1 — זמין ונבדק בפועל בסשן הזה (Claude Code בענן)
| יכולת | הוכחה |
|---|---|
| 7 Artifact types: Design (קנבס מוקאפים), Design System, Slides, Data, Whiteboard, Docs, Sheets + דף HTML חופשי | `list scope:"types"`, `quickstart` ×4, `read type_url` ×2. היצירה עצמה = publish, באישור מאיר |
| 14 יכולות runtime ל-Artifact (db, assets, comments, room, sample, downloads, mcp, dictation, tts, user, files, desktop, artifact) | skill `artifact-capabilities` נטען, roster חי |
| skills: `artifact-design`, `artifact-diagramming`, `artifact-capabilities`, `dataviz` (+ validator פלטה), `screen-reviewer` | נטענו. `validate_palette.js` הורץ על צבעי BuildSmart |
| skills של קבצים: `pptx`, `pdf`, `docx`, `xlsx`, `docs`, `artifact-emulator`, `perfect-recipe` | ברשימת ה-skills (לא הופעלו) |
| ראייה (vision): ניתוח צילומי מסך/תמונות | Claude קרא בסשן את צילום ה-Playwright ואת צילום המקלדת מ-Flutter ובדק אותם בעין |
| Playwright + Chromium: צילומי מסך RTL, light/dark, viewport טלפון | הורץ, עברית תקינה |
| Flutter 3.44 + golden tests | הותקן והורץ (`RUN_GOLDENS=1`: הרינדור תקין, baseline של Windows לא תואם) |
| Pillow, ImageMagick, ffmpeg, LibreOffice, pdftoppm, npm/pip (lucide, cairosvg) | נבדקו ב-shell |
| SVG/HTML/CSS ידני (דיאגרמות, אייקונים, מוקאפים) | מובנה, לפי `artifact-diagramming` |
| מחקר רשת (WebSearch/WebFetch) | הורץ (סוכן web) |

### עמודה 2 — זמין ל-Claude, דורש פעולה של מאיר
| יכולת | מה מאיר צריך לעשות |
|---|---|
| **Figma connector** (design context, tokens/variables, Code Connect, FigJam) | claude.ai/customize/connectors → Figma → Connect (OAuth) → סשן חדש |
| **Canva connector** (חיפוש, יצירה, autofill, export, resize) | כנ״ל → Canva |
| **Adobe for creativity** (Photoshop, Lightroom, Illustrator, Firefly, Premiere, Express, InDesign, Stock: 50+ כלים) | כנ״ל → Adobe |
| connectors יצירתיים נוספים: Blender, SketchUp, Autodesk Fusion, Affinity, Ableton, Splice, Resolume, Moda, Subframe, Wonder, Jitter, Beautiful.ai, Frontify, Miro, Webflow, Orshot, Picsart, Cardboard, Theysaid | כנ״ל. (3D/אודיו לא אומתו ברישום החשבון) |
| plugins: Figma, Canva, Adobe, **Dart and Flutter**, **Design** (Anthropic), **frontend-design** (Anthropic), Flutter Skills, Very Good Flutter, UI Design Review, Mobile App Design iOS, appstore-screenshots, Pitch Deck Advisor, A11y Enforcer, Fairmind, ועוד ~15 | אישור כרטיס התקנה / קטלוג ה-plugins ב-claude.ai |
| skills פתוחים של Anthropic: `canvas-design`, `theme-factory`, `brand-guidelines`, `algorithmic-art`, `slack-gif-creator`, `web-artifacts-builder` | להוסיף מ-github.com/anthropics/skills (העלאת skill לחשבון או plugin) |
| `DesignSync` / `/design-sync` (סנכרון design system בין קוד ל-claude.ai) | להריץ `/design-login` בסשן Claude Code אינטראקטיבי (לא בענן). שים לב: Claude Design העצמאי נסגר 14.12.2026 |
| Design System משלנו כברירת מחדל לכל עיצוב | אישור publish של Artifact |
| Claude in Chrome / built-in browser / computer use **מהסשן הזה** (צילום מהמכשיר האמיתי) | לחבר מחשב דרך Remote Control (Claude desktop › Settings › Claude Code › Remote Control) |
| Flutter SDK קבוע בסביבה | אישור setup script לסביבה |

### עמודה 3 — קיים במוצר/משטח אחר של Claude
| משטח | יכולת עיצובית | איך מגיעים | תוכנית |
|---|---|---|---|
| **claude.ai web/desktop: Artifacts** | אותם 7 סוגים + **Motion** (אנימציות הסבר, גרפים מונפשים, walkthrough → MP4) | צ׳אט › Output › Motion, או טאב Artifacts | Motion: Team (פעיל) / Enterprise (owner מפעיל), בטא. **לא זמין בחשבון של מאיר כרגע** |
| **Claude Design** (claude.ai/design, לשעבר) | קנבס + design systems | עבר לתוך Artifacts ב-1.12.2026, נסגר 14.12.2026. "Move to Claude" או ZIP | כל התוכניות |
| **Claude for PowerPoint / Excel / Word** | בניית שקפים ועיצוב מחדש בתוך PowerPoint, גרפים ומודלים ב-Excel | Microsoft AppSource → התקנה → התחברות ל-Claude | כל תוכנית בתשלום |
| **Claude for Google Workspace** (בטא) | Slides: שקפים חדשים ועיצוב מחדש. Sheets: גרפים native ו-pivot. Docs | Google Workspace Marketplace → Extensions | Pro ומעלה |
| **Claude in Chrome** (תוסף) | בדיקת UI מול מוקאפ, צילומים, GIF, console | Chrome Web Store, או `claude --chrome` ב-Claude Code מקומי | Pro ומעלה |
| **Claude desktop app** | computer use, דפדפן מובנה, Cowork (קבצים מקומיים, PPTX/XLSX) | Settings › Capabilities / Cowork | בתשלום |
| **Claude mobile (iOS/Android)** | voice mode + מצלמה/תמונות לניתוח (לצלם אתר בנייה או מסך) | אפליקציה › "+" | כל התוכניות (voice בטא) |
| **Claude API** | vision (תמונה עד 10MB), PDF (עד 600 עמ׳), Files API, code execution (גרפים/קבצים), Skills pptx/xlsx/docx/pdf, computer use tool | platform.claude.com | מפתח API |
| **Claude Tag (Slack)** | שיתוף תוצרים בערוצים | התקנה ב-Slack | Team/Enterprise |
| **בתוך מוצרי שותפים** | Figma Make מופעל על ידי Claude (case study רשמי). Canva Design Engine בתוך Claude Design (newsroom של Canva) | בתוך Figma / Canva | לפי המוצר |

**לא קיים בשום משטח (מאומת בתיעוד):** יצירת תמונות raster מקוריות (צילומים/איורים) כמו במחוללי תמונה. Claude מייצר HTML/SVG/קוד, דיאגרמות וגרפים, ומנתח תמונות. לתמונות מחוללות צריך connector חיצוני (Adobe Firefly דרך Adobe, AITOPIA וכו׳). מקור: https://support.claude.com/en/articles/9002504-can-claude-generate-images

---

## A. Artifact types — `Artifact action:"list" scope:"types"` + `quickstart` לכל intent

נבדק: ✅ `list scope:"types"` החזיר 7 סוגים (כולם `[core]` של Anthropic). ✅ `quickstart` הורץ ל-`design`, `slides`, `document`, `other`. ✅ `read type_url` להוראות המלאות של Design ו-Design System.
ממצא חשוב: **אין לחשבון אף Design System** ("the account lists no design systems") — כל דיזיין יוצא כרגע "בלי מערכת עיצוב".

| יכולת | איך מפעילים | תוצר | זמין? | נבדק | דורש |
|---|---|---|---|---|---|
| **Design** (קנבס) | `Artifact` publish עם `type_url` …/QKN21svewxgyPb6SYRqWnd + `title`, ואז קבצי `project/canvas.json` + `project/*.dc.html` | קנבס של artboards חיים: מסכי אפליקציה (390×844), דפי נחיתה, פוסטרים, פוסטים לרשתות, מודעות. Export ל-PDF/תמונה, "Send to" ל-Canva. תומך prototype flows, `data-props` (tweaks), תגובות, db, assets | כן | ✅ quickstart + read type | publish (אישור מאיר), Artifact פרטי כברירת מחדל |
| **Design System** | `type_url` …/5M7UeXXcx16TP3vzVFNDzd | ספר-מותג חי: `README.md`, `tokens.json` (צבעים לפי theme light/dark, טיפוגרפיה, spacing, radius), רכיבים עם preview חי, נכסים (לוגו/אייקונים/פונטים). קנבסי Design "מתקינים" אותו | כן | ✅ read type | publish. יש מסלול `from-code.md` — בנייה מתוך קוד הריפו |
| **Slides** | `type_url` …/8jTsAFQMFDb2oA8MsPJ2eL | מצגת 16:9 / 4:3, הורדה כ-PPTX או PDF | כן | ✅ quickstart | publish |
| **Data** (דשבורד) | `type_url` …/GZLZthZ2sQjn7T16skfdeF | דשבורד / KPI / דוח עם מקור לכל מספר | כן | ✅ list | publish |
| **Whiteboard** | `type_url` …/PLsEyfjXbDUM1iasW7rjLR | לוח אינסופי שיתופי (בלוקים, חצים, sticky) — flowcharts, ארכיטקטורה, retro | כן | ✅ list + quickstart | publish |
| **Docs** | `type_url` …/Rp9naXUCj2xozpUkyQy19W + connector "Claude Docs" | מסמך עריך, export ל-DOCX/PDF/MD | כן (connector ה-Docs טעון בסשן) | ✅ quickstart document | publish |
| **Sheets** | `type_url` …/RoVz4QPcPto4DDQBtvX1Jf | גיליון עם נוסחאות, הורדה כ-xlsx | כן | ✅ list | publish |
| **דף HTML חופשי** (ללא type) | `Artifact` publish על קובץ `.html` | כל דף/כלי/הסבר/מוקאפ. CDNs מותרים: cdnjs, jsdelivr, unpkg, tailwind, jquery; פונטים: Google Fonts | כן | ✅ quickstart other (החזיר את הנחיות artifact-design) | publish |

**Artifacts קיימים של מאיר** (✅ `list scope:"all"`): 25+ דפים, ביניהם `סיפור · BuildSmart`, `פנקס→שער · BuildSmart`, `3 עולמות · BuildSmart`, `עולם · BuildSmart`, `Pipe Photo Transfer`, `Gabi Logo Tuner`. כלומר כבר יש היסטוריה של דפי-מצגת ל-BuildSmart (כולם דפי web, אף אחד לא מסוג Design/Slides).

**הערה — Claude Design העצמאי נסגר:** תיאור הכלי `DesignSync` בסשן קובע: "Standalone Claude Design (claude.ai/design) closes by December 14, 2026. Claude Design now lives in Claude." כלומר הקנבס/ה-Design System עברו לתוך ה-Artifact types שלמעלה.

---

## B. יכולות runtime של Artifact — skill `artifact-capabilities`

נבדק: ✅ ה-skill נטען, ה-roster החי של המשתמש: `artifact, assets, comments, db, desktop, dictation, downloads, files, mcp, room, sample, self, tts, user` + `permissions` מובנה. contract 0.2.103. קבצי `.d.ts` קיימים ב-bundle.

| יכולת | מה זה נותן לדף | רלוונטיות ל-BuildSmart |
|---|---|---|
| `artifact` | הדף מפרסם את עצמו מחדש (polls, checklists) | צ׳קליסט החלטות עיצוב שמאיר מסמן |
| `db` | DB משותף עם הרשאות לפי path | אוסף פידבק על מוקאפים מבעלי-מקצוע |
| `assets` | העלאת תמונות/SVG/פונטים/וידאו (≤20MB) | ספריית אייקונים ותמונות מוצר |
| `comments` | תגובות מעוגנות לאלמנטים | ביקורת מסך-מסך |
| `room` | נוכחות חיה/cursors | סשן עיצוב משותף |
| `sample` | הדף שואל את Claude (כולל תמונות) | מחולל וריאציות טקסט/UX copy בתוך הדף |
| `downloads` | הדף מוריד קובץ שנוצר | ייצוא tokens / PNG |
| `mcp` | הדף קורא ל-connectors של הצופה | (אחרי חיבור Figma/Canva) |
| `dictation` / `tts` | דיבור→טקסט / הקראה | בדיקת UX קולי (BuildSmart יש חיפוש קולי) |
| `user` | מי צופה | ייחוס פידבק |
| `files` | קריאת קבצי פרויקט Claude Code | הצגת קבצי עיצוב מהריפו |
| `desktop` | התקנה כאפליקציית דסקטופ | פחות רלוונטי |
| `self` | שם ישן של `artifact` | — |

---

## C. Skills מותקנים (רלוונטיים לעיצוב) — `ListSkills` + טעינה

נבדק: ✅ `ListSkills` (17 skills בחשבון). ✅ `SearchSkills` ב-~30 מילות מפתח (כולל עברית: עיצוב/מצגת/לוגו) — כל חיפוש עיצובי החזיר רק את `screen-reviewer` (ו-`perfect-recipe`). כלומר **אין בחשבון skills של figma:* / canva:* / adobe-for-creativity:* מותקנים** — הם קיימים רק בתוך plugins לא מותקנים (סעיף D).

| Skill | איך מפעילים | תוצר | נבדק |
|---|---|---|---|
| `artifact-design` | נטען אוטומטית לפני כל Artifact / דרך `quickstart intent:"other"` | חוזה דף + עקרונות עיצוב (VOICE/IDEA/PICTURE/COLOUR/TYPE/LAYOUT), דרישות 400px/dark/RTL-safe | ✅ (תוכנו התקבל דרך quickstart) |
| `artifact-diagramming` | `Skill` | הנחיות דיאגרמות SVG inline (viewBox, currentColor, חיצים מתויגים) | ✅ נטען |
| `artifact-capabilities` | `Skill` | ראה B | ✅ נטען |
| `dataviz` | `Skill` | שיטת גרפים + **סקריפט ולידציה לפלטה** (`scripts/validate_palette.js`) | ✅ נטען + **הורץ** על צבעי BuildSmart (ראה ממצא למטה) |
| `anthropic-skills:screen-reviewer` | `Skill` | ציון 1–10 למסכים: עקביות, RTL/עברית, נגישות, רספונסיביות, מצבי ריק/שגיאה, ביצועים; טבלה + merge/fix | ✅ נטען (לא הורצה סקירה) |
| `anthropic-skills:artifact-emulator` | `Skill` | פתיחת Artifact ב-viewer אמיתי + צילום מסך Playwright + שגיאות console | 🔎 ברשימה (לא הורץ — אין Artifact לבדוק) |
| `anthropic-skills:perfect-recipe` | `Skill` | מתכון "התוצאה הטובה ביותר" לעיצוב/מצגת/אפליקציה (skill של מאיר) | 🔎 ברשימה |
| `anthropic-skills:pptx` | `Skill` | יצירה/עריכת PowerPoint | 🔎 ברשימה |
| `anthropic-skills:pdf` | `Skill` | יצירה/מיזוג/watermark/OCR ל-PDF | 🔎 ברשימה |
| `anthropic-skills:docx` / `xlsx` | `Skill` | Word / Excel | 🔎 ברשימה |
| `anthropic-skills:docs` | `Skill` + connector Claude Docs | מסמך עריך | 🔎 ברשימה |
| `anthropic-skills:chrome-browser` / `built-in-browser` / `computer-use` | `Skill` | שליטה בדפדפן/מחשב של מאיר (צילומי מסך מהמכשיר האמיתי) | ⚪ לא אומת — דורש מחשב מחובר (Remote Control); אין מכונה מחוברת |

**ממצא אמיתי מ-`dataviz` (הורץ):** הפלטה `#F26B1D, #1F9D57, #22D3EE, #EAB308` (brand + success + chainCyan + chainBrass מ-`app_flutter/lib/theme/tokens.dart`) **נכשלה** כפלטת גרפים על רקע לבן: Lightness band FAIL ל-cyan ול-brass, ניגודיות 1.81 ו-1.92 (מתחת ל-3:1), והפרדת עיוורון-צבעים בין brand לירוק ΔE 6.3 (protan, מותר רק עם קידוד משני). כלומר צבעי ה-chain לא מתאימים לגרפים כמו שהם.

---

## D. Plugins בקטלוג (לא מותקנים) — `SearchPlugins`

נבדק: 🔎 `SearchPlugins` ב-5 סבבי מילות מפתח. `ListPlugins` = **ריק** (אין plugin מותקן בחשבון). התקנה = כרטיס `SuggestPluginInstall` → אישור מאיר. **לא הותקן כלום.**

### D1. רשמיים / שותפים (מומלצים ראשונים)
| Plugin | מפרסם | מה בפנים | רלוונטיות |
|---|---|---|---|
| **Figma** | Figma (קטלוג Knowledge Work) | 17 skills: `figma-use`, `figma-generate-design`, `figma-generate-library`, `figma-design-to-code`, `figma-code-connect`, `figma-spec`, `figma-use-figjam`, `figma-use-slides`, `figma-use-motion`, `figma-implement-motion`, `figma-3d-transforms`, `figma-shaders`, `figma-generate-diagram`, `figma-swiftui`… + MCP | גבוהה מאוד |
| **Canva** | Canva | `canva-brand-check`, `canva-bulk-create`, `canva-design-feedback`, `canva-edit-design`, `canva-implement-feedback`, `canva-resize-for-social-media` + MCP | גבוהה (שיווק/חנויות) |
| **Adobe for Creativity** | Adobe | 15 skills: `adobe-batch-edit-photos`, `adobe-create-social-variations`, `adobe-design-from-template`, `adobe-design-to-pdf`, `adobe-edit-quick-cut` (וידאו), `adobe-fonts`, `adobe-resize-photos-and-videos`, `adobe-retouch-portraits`, `adobe-anypdf/anypptx/anydocx/anyexcel`… + MCP | בינונית-גבוהה (תמונות מוצר, וידאו) |
| **Design** | Anthropic | `design-critique`, `design-system`, `design-handoff`, `accessibility-review`, `ux-copy`, `user-research`, `research-synthesis` | גבוהה |
| **frontend-design** | Anthropic | skill `frontend-design` (UI ברמה גבוהה, נגד "AI look") | בינונית (Preact/web) |
| **Dart and Flutter** | Flutter (partner) | 25 skills כולל `flutter-add-widget-preview`, `flutter-build-responsive-layout`, `flutter-fix-layout-issues`, `flutter-setup-localization` + Dart MCP | גבוהה מאוד (הסטאק שלנו) |

### D2. קהילה (Anthropic Directory, `tier: community`)
| Plugin | עיקר | רלוונטיות |
|---|---|---|
| Flutter Skills (Zakaria Fatahi) | `i18n-rtl-l10n`, `widget-golden-and-a11y-testing`, `run-goldens-rebaseline`, `design-system-structure`, `design-review-workflow`, `motion-and-haptics`, Riverpod 3 | גבוהה מאוד |
| Very Good AI Flutter Plugin | `accessibility`, `animations`, `material-theming`, `internationalization`, `green-gate` | גבוהה |
| flutter-skills (Andrea D.) | `flutter-screen`, Riverpod 3, go_router | בינונית |
| Mobile Design System | design system לאפליקציה חדשה ב-HTML+CSS + inspector | בינונית (greenfield בלבד) |
| Mobile App Design (iOS) — UXKIN | מסכי iOS native, onboarding/paywall, review | בינונית |
| UI Design Review — UXKIN | ביקורת מסך בטלפון+דסקטופ, ui-polish, ui-compare | גבוהה |
| design-superpowers | direction, ds-make/manage, design-review, Figma אופציונלי | בינונית |
| design-dev-bridge | `code-to-figma`, `figma-to-code`, `write-design-system-doc` | בינונית |
| Figma to Code (React/Vue/HTML) | frame→רכיבים | נמוכה (לא Flutter) |
| Fairmind Design | אימות Figma↔קוד, tokens, WCAG 2.1 AA, 10 subagents | בינונית |
| A11y Enforcer | WCAG 2.2 ל-HTML/React (contrast, labels) | בינונית (ל-`app/`) |
| audit-suite | 10 עדשות כולל Design/UX/A11y, `web-animation-design` | בינונית |
| Intent | 17 skills UX (wireframe, journey, localize, evaluate) | בינונית |
| Codesign (IMG.LY) | מנוע עיצוב מקומי, PDF הדפסה CMYK, וידאו, `localize`, `resize` | בינונית |
| appstore-screenshots | צילומי חנות (Expo/RN: Maestro + fastlane + Pillow) | בינונית — הרעיון רלוונטי, הצנרת לא Flutter |
| AnimatedWebs | אתרים מונפשים, WebGL gradients | נמוכה |
| AI Logo Maker (ManyMotions) | 4 קונספטים ללוגו PNG | נמוכה-בינונית |
| AITOPIA | תמונות/וידאו/מוזיקה, brand kit, מודעות מוצר | בינונית (שיווק) |
| Social Media Skills (106) | `thumbnail-design`, `carousel-writer`, `infographic`, `ai-video`, `suno`, `runway`… | נמוכה-בינונית |
| ScreenshotOne | צילומי מסך אתרים (שירות חיצוני) | נמוכה — יש Playwright מקומי |
| Pitch Deck Advisor | מבנה מצגת משקיעים (YC/Sequoia/a16z) | בינונית |
| Social/others: Deck, cartographer, Voice Messages, Agent Design, Backend Design, Factory, guide, story | לא עיצוביים — הופיעו בחיפוש, הוצאו | — |

---

## E. Connectors (MCP) — `ListConnectors` + `SearchMcpRegistry`

נבדק: ✅ `ListConnectors` — מותקן רק **Gmail** (`needs_reconnect`, לא עיצובי). 🔎 `SearchMcpRegistry` ב-6 סבבים. ✅ `ToolSearch "figma canva adobe design image"` — **אין שום כלי Figma/Canva/Adobe טעון בסשן**. ❌ ניסיון חיבור: אין דרך להתחבר מתוך הסשן — חיבור נעשה רק ב-`https://claude.ai/customize/connectors` ואז **סשן חדש** (מתועד ב-`read_documentation connectors.add`).

| Connector | מה נפתח אחרי חיבור (כלים לדוגמה מהרישום) | מצב |
|---|---|---|
| **Figma** | `get_design_context`, `get_screenshot`, `get_variable_defs` (tokens), `get_code_connect_map`, `create_design_system_rules`, `generate_diagram`, `get_figjam` | לא מותקן — דורש OAuth של מאיר |
| **Canva** | `search-designs`, `get-design-content`, `import-design-from-url`, autofill, export (+9) | לא מותקן |
| **Adobe** | 109 כלים: `animate_design`, assets, Acrobat proxy, Photoshop/Express | לא מותקן |
| Moda — Slides and Designs | PowerPoint עריך, מודעות, motion, brand | לא מותקן |
| Subframe | עיצוב UI על קנבס בצ׳אט, רכיבים, אייקונים, פונטים | לא מותקן |
| Wonder | קנבס שבו כל עיצוב הוא קוד | לא מותקן |
| Jitter | וידאו motion on-brand | לא מותקן |
| Beautiful.ai | מצגות | לא מותקן |
| Frontify | brand guidelines + נכסים | לא מותקן |
| Miro | לוחות, `diagram_create` | לא מותקן |
| Webflow | בניית אתרים | לא מותקן |
| Orshot | תמונות/PDF/וידאו מתבניות | לא מותקן |
| Picsart Media Studio | עריכת וידאו/תמונות | לא מותקן |
| Cardboard | עריכת וידאו בצ׳אט | לא מותקן |
| Theysaid | בדיקות שמישות AI על אפליקציה/פרוטוטייפ | לא מותקן |
| VistaPrint (authless) / Print.com | מוצרי דפוס (כרטיסי ביקור, שלטים) | לא מותקן — **כרוך בתשלום, אסור בלי אישור** |
| Copy Any Design (WeInc) | העתקת עיצוב אתר | לא מומלץ — חשש העתקה/פרסום |
| Zoom Canvas, Pega Blueprint, Adobe AEM/Workfront/Journey/CX | לא עיצוביים ישירות | — |

---

## F. כלי סשן מיוחדים

| כלי | מה | נבדק | תוצאה |
|---|---|---|---|
| `DesignSync` (+ `/design-sync`) | סנכרון ספריית רכיבים מקומית ↔ פרויקט design-system ב-claude.ai/design | ❌ `list_projects` | "needs design-system authorization… /design-login cannot run in this non-interactive session". דורש `/design-login` מסשן אינטראקטיבי, או "Send to Claude Code Web" מ-Claude Design. **ושים לב: Claude Design העצמאי נסגר ב-14.12.2026** |
| Claude Docs connector (`mcp__1a59…`) | מסמכים עריכים | ✅ טעון בסשן (לא נוצר מסמך) | זמין |
| `ArtifactData` / `ArtifactComments` | DB ותגובות של Artifact | 🔎 deferred | זמין אחרי publish |

---

## G. כלים מקומיים ב-container — הורצו בפועל

| כלי | נבדק | תוצאה |
|---|---|---|
| **Playwright 1.63 + Chromium** | ✅ הורץ: דף RTL עברי 390px, צילום light+dark | עובד. עברית RTL, ₪ וגרשיים מוצגים נכון (צילום ב-scratchpad) |
| ffmpeg (גם בגרסת Playwright) | ✅ `command -v` | קיים — הקלטות/GIF/וידאו קצר |
| ImageMagick (`convert`) | ✅ | קיים (ללא `magick` v7) |
| Pillow 13.0 | ✅ import | קיים — compositing (מסגרות מכשיר, טקסט על צילומים) |
| LibreOffice (`soffice`) | ✅ | קיים — המרת PPTX/DOCX→PDF |
| `pdftoppm` | ✅ | קיים — PDF→PNG לבדיקה ויזואלית |
| פונטים מערכת | ✅ `fc-list :lang=he` | DejaVu, Free*, Liberation (עברית בסיסית). Heebo קיים בריפו: `app_flutter/assets/fonts/Heebo-*.ttf` |
| npm registry | ✅ `npm view lucide-static` → 1.88.0 | ניתן להתקין ספריות אייקונים/SVG |
| pip registry | ✅ `pip download cairosvg` | ניתן להתקין (cairosvg, svg→png) |
| inkscape / rsvg-convert / svgo / ghostscript | ✅ בדיקה | **חסרים** (ניתנים להתקנה דרך apt/npm/pip) |
| **Flutter SDK** | ✅ הותקן בסשן | בהתחלה **לא היה קיים ב-container** (`/home/user/flutter` חסר) למרות ש-CLAUDE.md מציין אותו. הותקן 3.44.0 (כמו ב-CI) ל-`/home/user/flutter` → `Flutter 3.44.0 · Dart 3.12.0`. **ייעלם בסשן הבא** אם לא יתווסף ל-setup script |
| Flutter golden tests | ✅ **הורץ** | `kb_golden_test.dart` (`matchesGoldenFile`): בריצה רגילה 4/4 **skipped** (מכוון, דורש `RUN_GOLDENS=1`). עם `RUN_GOLDENS=1` על Linux: 4/4 **נכשלו בהשוואה**. הסיבה: ה-PNG-ים הוקלטו על host ה-reference (Windows), וזה מתועד בקוד עצמו. הרינדור עצמו עובד: המקלדת העברית ב-Heebo נבדקה בעין, תקינה. מסקנה: goldens ב-BuildSmart תלויי-host. צריך baseline ל-Linux/CI או סף tolerance |

---

## H. סבב שני — מה נוסף

חיפשתי שוב בכוונה במילים שלא השתמשתי בהן: עברית (עיצוב/מצגת/לוגו), RTL/i18n, app store screenshots, design tokens, storybook, lottie, flutter, mobile app design, pitch deck, music/audio, AR, print, branding, whiteboard, photo editing, vector/SVG, font, color palette, prototype, device frame, video generation, ושמות skills רשמיים (frontend-design, canvas-design, theme-factory, brand-guidelines, algorithmic-art).

**מה נוסף בסבב השני (לא הופיע בסבב 1):**
1. **Dart and Flutter** (plugin רשמי של Flutter) — הכי רלוונטי לסטאק.
2. **Flutter Skills** (`i18n-rtl-l10n`, `widget-golden-and-a11y-testing`, `run-goldens-rebaseline`).
3. **Very Good AI Flutter Plugin**.
4. **Design** של Anthropic (critique / design-system / handoff / a11y / ux-copy).
5. **frontend-design** של Anthropic.
6. **appstore-screenshots**, **Mobile App Design (iOS)**, **Pitch Deck Advisor**, **Fairmind Design**.
7. Connectors: **Subframe, Wonder, Jitter, Beautiful.ai, Frontify, Miro, Webflow, Orshot, Picsart, Cardboard, Theysaid, VistaPrint, Print.com**.
8. ממצא מקומי: Flutter SDK **חסר** (סתירה ל-CLAUDE.md).
10. ממחקר הרשת: artifact type **Motion** (וידאו MP4, לא זמין בחשבון), connectors ל-**3D/CAD** (Blender, SketchUp, Fusion) ולאודיו (Ableton, Splice), וה-skills הפתוחים `canvas-design` / `theme-factory` / `algorithmic-art` / `web-artifacts-builder`.
9. ממצא פלטה: צבעי chain נכשלים כפלטת גרפים.

**חיפשתי ולא נמצא:** skills רשמיים בשם `canvas-design`, `theme-factory`, `brand-guidelines`, `algorithmic-art` — לא בקטלוג ה-plugins ולא בחשבון (ראה סעיף מקורות — קיימים כ-skills פתוחים ב-GitHub של Anthropic, לפי מחקר הרשת). אין connectors ל-AR/3D ייעודיים, ולא ליצירת מוזיקה (רק דרך AITOPIA/Social Media Skills).

---

## I. מקורות רשמיים

מחקר רשת (סוכן web, 2026-12-07). [נקרא] = הדף נקרא במלואו; השאר מתקצירי חיפוש.

| נושא | מה התיעוד אומר | קישור |
|---|---|---|
| Artifacts — סוגים [נקרא] | 8 סוגים: Docs, Slides, Design (כל התוכניות), Data (Pro+), Sheets ו-Whiteboards (Pro+, בטא), **Motion** (הסברים מונפשים → MP4, Team/Enterprise, בטא), Chat artifacts. Design מייצא ל-zip/PDF/PowerPoint/HTML עצמאי. DB עד 100MB/25K מסמכים; assets עד 20MB לקובץ, 1GB סה״כ | https://support.claude.com/en/articles/17153992-what-are-artifacts-and-how-do-i-use-them · https://claude.com/features/artifacts |
| Claude Design עבר ל-Claude [נקרא] | 1.12.2026: Design הוא artifact type בכל התוכניות; האתר העצמאי נסגר ב-14.12.2026. "Move to Claude" (בלתי הפיך) או הורדת ZIP; צ׳אטים ותגובות לא עוברים | https://claude.com/changelog/claude-design-has-moved-into-claude |
| Design systems + `/design-sync` [נקרא] | 17.6.2026: Design שומר על מערכת העיצוב בין פרויקטים, תפקיד admin שנועל מערכת; `/design-sync` מושך מערכת עיצוב מ-Claude Code, `/design` מתחיל עיצוב מ-Claude Code | https://claude.com/changelog/claude-design-design-systems |
| Plugins ב-Claude Code | marketplace רשמי מתווסף אוטומטית; `/plugin marketplace add` | https://code.claude.com/docs/en/plugins/overview · https://code.claude.com/docs/en/plugins/anthropic-marketplaces · https://support.claude.com/en/articles/13837440-use-plugins-in-claude |
| Claude in Chrome [נקרא] | `claude --chrome` / `/chrome`; "design verification" — בונים UI ממוקאפ Figma ובודקים בדפדפן; צילומים, GIF, console | https://code.claude.com/docs/en/chrome |
| Computer use | toggle באפליקציית הדסקטופ | https://code.claude.com/docs/en/computer-use · https://code.claude.com/docs/en/desktop |
| Connector Figma [נקרא] | של Figma, "Anthropic verified": frames→קוד, variables/components, Code Connect, FigJam. `get_screenshot` מחזיר בתוך Claude רק תיאור | https://claude.com/marketplace/connectors/figma · https://help.figma.com/hc/en-us/articles/35281350665623 · https://developers.figma.com/docs/figma-mcp-server/remote-server-installation |
| Connector Canva | חיפוש, יצירה, autofill, export | https://claude.com/marketplace/connectors/canva |
| Connectors יצירתיים [נקרא] | 28.4.2026: Adobe for creativity (Photoshop, Lightroom, Illustrator, Firefly, Premiere, Express, InDesign, Stock; 50+ כלים) + **Blender, Autodesk Fusion, Affinity by Canva, SketchUp, Ableton, Splice, Resolume** | https://claude.com/changelog/creative-tool-connectors · https://claude.com/marketplace/connectors-plugins?categories=creative |
| חיבור connectors | Settings › Connectors / claude.ai/customize/connectors → Connect → OAuth. ב-Team/Enterprise admin מוסיף קודם | https://support.claude.com/en/articles/11176164-use-connectors · https://support.claude.com/en/articles/11175166-get-started-with-custom-connectors-using-remote-mcp |
| Agent Skills רשמיים | `frontend-design`, `canvas-design` (פוסטרים PNG/PDF), `brand-guidelines` (מותג Anthropic), `theme-factory` (10 ערכות צבע/פונט), `algorithmic-art` (p5.js), `slack-gif-creator`, `web-artifacts-builder` (React+Tailwind+shadcn), docx/pptx/pdf/xlsx | https://github.com/anthropics/skills |

| Motion artifact [נקרא] | אנימציות מבוססות-קוד, export MP4 בלבד, בלי מודל וידאו | https://support.claude.com/en/articles/17454997-get-started-with-claude-motion |
| Office add-ins | PowerPoint/Excel/Word, GA, כל תוכנית בתשלום | https://claude.com/changelog/claude-for-excel-powerpoint-word-generally-available · https://claude.com/docs/office-agents/powerpoint · https://support.claude.com/en/articles/13521390 |
| Google Workspace | Docs/Sheets/Slides add-on (בטא) | https://support.claude.com/en/articles/16951679-use-claude-in-google-docs-sheets-and-slides · https://workspace.google.com/marketplace/app/claude/12459801340 |
| Desktop / Cowork / דפדפן מובנה | computer use, built-in browser, Cowork | https://support.claude.com/en/articles/13345190-get-started-with-claude-cowork · https://support.claude.com/en/articles/16607400-use-the-built-in-browser-in-claude-cowork · https://claude.com/product/cowork |
| Mobile voice + מצלמה | voice בטא, "+" למצלמה/תמונות | https://support.claude.com/en/articles/11101966-using-voice-mode-on-claude-mobile-apps |
| יצירת תמונות | לא נתמך. HTML/SVG בלבד | https://support.claude.com/en/articles/9002504-can-claude-generate-images |
| API | vision, PDF, Files, code execution, Skills | https://platform.claude.com/docs/en/build-with-claude/vision · https://platform.claude.com/docs/en/build-with-claude/pdf-support · https://platform.claude.com/docs/en/build-with-claude/files · https://platform.claude.com/docs/en/agents-and-tools/tool-use/code-execution-tool · https://platform.claude.com/docs/en/build-with-claude/skills-guide |
| Claude in Chrome | GA, Pro ומעלה | https://support.claude.com/en/articles/12012173-get-started-with-claude-in-chrome |
| Claude Tag (Slack) | Team/Enterprise | https://support.claude.com/en/articles/11506255-get-started-with-claude-in-slack |
| שותפים | Figma Make על Claude, Canva בתוך Claude Design | https://claude.com/customers/figma · https://canva.com/newsroom/news/canva-claude-design/ |

**לא אומת ברשת:** פרטי `/design-login` (מופיע בהודעת השגיאה של `DesignSync` בסשן, לא בדף הרשמי שנקרא); דף רשמי של Anthropic על צילומי Playwright; זמינות connectors ב-Free plan.

### פערים בין התיעוד לחשבון
- **Motion** מופיע בתיעוד אבל **לא** ב-`list scope:"types"` של החשבון (מוגבל ל-Team/Enterprise בטא) → לא זמין למאיר כרגע.
- Blender / SketchUp / Fusion / Affinity / Ableton (מה-changelog) **לא עלו** ב-`SearchMcpRegistry` שהרצתי (החיפוש מכסה רק חלק מהרישום) → ⚪ לא אומתו בחשבון; לבדוק בעמוד ה-connectors.
