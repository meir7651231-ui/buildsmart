# BuildSmart — פלייבוק עיצוב עם Claude

> מבוסס על `CLAUDE_DESIGN_CAPABILITIES.md` (יכולות נטיביות + 69 דוגמאות ב-`samples/`, גלריה: `samples/INDEX.html`) ועל `CLAUDE_DESIGN_TOOLS_APPENDIX.md` (כלים חיצוניים). כל המלצה כאן משתמשת רק ביכולת שנבדקה או שסומנה במפורש כדורשת פעולה.
> הקשר: אפליקציית רכש וקטלוג לאתרי בנייה · Flutter (`app_flutter/`, פעיל) + Preact (`app/`, חי) · עברית RTL · light/dark.
> צבעי המותג מהקוד (`app_flutter/lib/theme/tokens.dart`): brand `#F26B1D`, brandDark `#D65A0E`, success `#1F9D57`, danger `#CE3A32`, רקע כהה `#141009`, ink כהה `#F4EEE4`. פונט: Heebo (בריפו).

---

## ★ נקודת פתיחה: כבר קיים בריפו, אפשר להשתמש מיד
ב-`docs/design/samples/`: tokens.json עם יצירה אוטומטית ל-CSS ול-Dart (03), כרטיס מוצר ב-Flutter עם golden (25), אייקון בכל גדלי החנות (18), צילום מסך לחנות ו-feature graphic (18), מטריצת ניגודיות (05), ביקורת על המקלדת עם 3 באגים לתיקון (21), כתב כמויות xlsx (26), שלט אתר ותווית מדף (15).

## 0. מה דורש פעולה של מאיר (לפי עדיפות)

| # | פעולה | למה | איפה |
|---|---|---|---|
| 1 | **להחליט על Design System רשמי ב-claude.ai** (אני בונה; מאיר מאשר publish) | כרגע בחשבון **אין אף Design System**, אז כל מוקאפ/מצגת יוצא "בלי מותג" | אישור publish בסשן |
| 2 | **לחבר Figma** (אם עובדים ב-Figma) | פותח `get_design_context`, `get_variable_defs` (tokens), Code Connect, FigJam | https://claude.ai/customize/connectors → Figma → Connect (OAuth) → **סשן חדש** |
| 3 | **לחבר Canva** | חומרי שיווק, פוסטים, התאמת גדלים לחנויות/רשתות, brand-check | אותו מסך → Canva |
| 4 | להתקין plugin **Dart and Flutter** (רשמי) + **Flutter Skills** | widget previews, layout fixes, `i18n-rtl-l10n`, `widget-golden-and-a11y-testing` | כרטיס התקנה מ-Claude (`SuggestPluginInstall`) או קטלוג ה-plugins |
| 5 | להתקין plugin **Design** של Anthropic | design-critique, design-system, handoff, accessibility-review, ux-copy | כנ״ל |
| 6 | (אופציונלי) לחבר **Adobe** | עיבוד אצווה לתמונות מוצר בקטלוג, וידאו קצר | connectors |
| 7 | (אופציונלי) אם יש פרויקט ישן ב-claude.ai/design — **Move to Claude או הורדת ZIP לפני 14.12.2026** | האתר העצמאי נסגר; צ׳אטים ותגובות לא עוברים | claude.ai/design |
| 8 | להוסיף התקנת Flutter SDK 3.44.0 ל-setup script של הסביבה | ה-SDK לא היה ב-container (הותקן ידנית בסשן הזה). בלעדיו גם ה-pre-commit hook חוסם כל commit, אפילו של docs, כי הוא בודק `flutter` לפני שהוא בודק את הענף | הגדרות הסביבה (אפשר להציע עם `update_environment`, באישורו) |
| 9 | להחליט על baseline ל-goldens: Windows או Linux/CI | `kb_golden_test` נכשל 4/4 על Linux כי ה-PNG-ים מ-Windows | החלטה של מאיר |

**אסור בלי אישור מפורש:** publish של Artifact, הזמנה מ-VistaPrint/Print.com (תשלום), פרסום ברשתות דרך Canva/Adobe.

---

## 1. Design System לאפליקציה (עדיפות 1)

**יכולת:** Artifact type **Design System** + מסלול `from-code.md` (בנייה מקוד קיים).
**איך:**
1. מקורות: `app_flutter/lib/theme/tokens.dart`, `app_theme.dart`, `config_theme.dart`, `app/src/styles/tokens.css`, פונטי Heebo מ-`app_flutter/assets/fonts/`.
2. `tokens.json` עם שני themes (`light` ראשון, `dark`), צבעים לפי שם הטוקן בקוד (`brand`, `inkLight`, `bgDark`…), `type.fonts` עם קבצי Heebo אמיתיים.
3. README = ספר-מותג בעברית: קול (ישיר, מקצועי, לבעלי-מקצוע), RTL, אייקונים, ₪ ויחידות (ק״ג, מ״ר, צול).
4. רכיבים עם preview: כפתור FAB/dial, כרטיס מוצר, שורת סל, badge מלאי, toast.
5. אחרי publish → כל קנבס Design ומצגת Slides "יתקינו" אותו אוטומטית כברירת מחדל.

**לבדוק כבר עכשיו (ממצא אמיתי):** הרצתי את ה-validator של `dataviz` על brand + success + chainCyan + chainBrass:
- **נכשל**: cyan (`#22D3EE`) ו-brass (`#EAB308`) עם ניגודיות 1.81 / 1.92 על לבן, מחוץ לטווח הבהירות.
- brand↔success ΔE 6.3 (protan): מותר רק עם קידוד משני.
- **המלצה:** לגרפים (מרכז פיננסים, דשבורדים) להגדיר פלטה נפרדת ומאומתת (`node scripts/validate_palette.js`), ולא להשתמש בצבעי ה-chain כמו שהם. לטקסט/אייקונים בצבעים האלה צריך גרסה כהה יותר ב-light.

## 2. מוקאפים למסכים

| מטרה | כלי | הערות |
|---|---|---|
| מוקאפ מהיר של מסך חדש (לפני Flutter) | Artifact **Design** — artboard 390×844, `is_interactive` ל-prototype | כל ה-copy בעברית אמיתית מהקוד (verbatim), `dir="rtl"`, Heebo |
| כמה וריאציות לאותו מסך | אותו קנבס, artboard לכל וריאציה + `data-props` לצבע/צפיפות | מאיר משווה ומגיב ב-comments |
| flow (חיפוש → מוצר → סל → הזמנה) | קנבס Design עם `pages` + prototype links | |
| מסך מ-Figma לקוד Flutter | connector **Figma** + plugin Figma (`figma-design-to-code`) | **דורש חיבור**. הקוד יוצא React/HTML; ל-Flutter צריך תרגום ידני + PARITY |
| וויירפריים/ארכיטקטורת מידע | Artifact **Whiteboard** | עץ ה-dial (4 טאבים × sub-trees) מתאים ללוח |

## 3. אייקונים ולוגו

- **SVG בקוד** (זמין עכשיו): SVG inline לפי `artifact-diagramming` (stroke, `currentColor` כדי שיעבוד ב-light/dark).
- ספריית אייקונים פתוחה: `npm i lucide-static` (נבדק: 1.88.0 זמין) → המרה ל-PNG עם `cairosvg` (pip, נבדק שזמין) או Playwright.
- **אייקון אפליקציה לחנויות**: מקור SVG → ייצוא PNG בכל הגדלים (1024 iOS, 512 Play, adaptive foreground/background) עם Pillow/ImageMagick (שניהם קיימים).
- לוגו: כבר קיים Artifact בשם `Gabi Logo Tuner` (דף של מאיר) — אפשר דף דומה ל-BuildSmart. ה-plugin `AI Logo Maker` מחזיר PNG בלבד ודורש חשבון חיצוני. **לא מומלץ** למותג סופי.

## 4. צילומי מסך והשוואת light/dark (QA ויזואלי)

**זמין עכשיו בלי שום התקנה. נבדק: Playwright + Chromium, עברית RTL מוצגת נכון:**
```js
// דפוס בסיסי — 390px, light+dark
const {chromium}=require('playwright');
const b=await chromium.launch();
for (const s of ['light','dark']) {
  const p=await b.newPage({viewport:{width:390,height:844},colorScheme:s,deviceScaleFactor:2});
  await p.goto(URL); await p.screenshot({path:`shot-${s}.png`,fullPage:true});
}
```
- **Preact (`app/`)**: `npm run build && npx vite preview` → Playwright.
- **Flutter web**: `flutter build web --release` → שרת סטטי → Playwright. **דורש Flutter SDK** (חסר כרגע, ראה סעיף 0 #8).
- **Flutter golden tests**: יש דפוס קיים `test/smart_input/keyboard/kb_golden_test.dart` (`matchesGoldenFile`, `RUN_GOLDENS=1`). **הורץ בסשן:** הרינדור על Linux תקין, אבל 4/4 נכשלים מול PNG-ים שהוקלטו ב-Windows. לפני הרחבה צריך baseline אחיד (מומלץ Linux/CI). אחר כך להרחיב למסכי מפתח × {light, dark} × {textScale 1.0, 1.3}. רענון: `RUN_GOLDENS=1 flutter test --update-goldens`.
- **ביקורת מסך**: skill `screen-reviewer` (מותקן) → טבלת ציונים RTL/נגישות/מצבי ריק. לשלב בכל PR שנוגע ב-UI. אפשר להוסיף את ה-plugin `UI Design Review` לביקורת "כמו מעצב בכיר".
- השוואה: Pillow/ImageMagick `compare` לפיקסל-diff בין light ל-dark או לפני/אחרי.

## 5. מצגות למשקיעים / שותפים

- **Artifact Slides** (16:9) → הורדה כ-PPTX/PDF. עם Design System מותקן היא תהיה במותג אוטומטית.
- מבנה: plugin `Pitch Deck Advisor` (קהילתי) או ידנית: בעיה → קבלן באתר → פתרון (3 FABs) → קטלוג/שרשרת אספקה → מודל → traction → צוות → ask.
- גרפים בתוך המצגת לפי `dataviz` (פלטה מאומתת, ציר אחד, כותרת = הממצא).
- קיימים כבר דפי סיפור (`סיפור · BuildSmart`, `3 עולמות · BuildSmart`) — אפשר להמיר את התוכן שלהם לדק Slides.
- קובץ PPTX מקומי (בלי publish): skill `pptx` + `soffice` להמרה ל-PDF ו-`pdftoppm` לבדיקה ויזואלית (כולם קיימים).

## 6. חומרי חנויות אפליקציות (App Store / Google Play)

| נכס | איך |
|---|---|
| צילומי מסך (6.7"/6.5"/5.5", Android phone/tablet) | Playwright על Flutter web בגודל המכשיר + Pillow: מסגרת מכשיר, כותרת עברית RTL, רקע במותג. (`appstore-screenshots` plugin מניח Expo/RN, אז הרעיון רלוונטי והצנרת לא) |
| Feature graphic 1024×500 (Play) | Artifact Design artboard בגודל מדויק → export PNG, או Canva (אחרי חיבור) עם `canva-resize-for-social-media` |
| אייקון | סעיף 3 |
| וידאו preview קצר | ffmpeg (קיים) מהקלטת Playwright (`recordVideo`), או Adobe `adobe-edit-quick-cut` (אחרי חיבור). Motion artifact **לא זמין** בחשבון |
| טקסטים (כותרת/תיאור) | plugin Design → `ux-copy`; בעברית, בלי הבטחות שלא קיימות |

## 7. נגישות ו-RTL

- כבר יש בריפו `a11y_contrast_theme_test.dart` ו-`accessibility_test.dart`. להמשיך את הקו.
- כלים: `screen-reviewer` (מותקן); `Design` plugin → `accessibility-review`; Flutter Skills → `i18n-rtl-l10n`, `widget-golden-and-a11y-testing`.
- כללים מהקנבס/ה-Design System: ניגודיות טקסט 4.5:1 גם ל-11px; צבעים מובחנים גם בבהירות, לא רק בגוון; יעדי מגע ≥44px.

## 8. דשבורדים פנימיים (מרכז פיננסים, אנליטיקה)

- Artifact **Data** (כל מספר עם מקור) או דף HTML לפי `dataviz`.
- עם יכולת `mcp` הדף יכול לקרוא connectors של הצופה. עם `db` אפשר לשמור נתונים משותפים.

## 9. סדר עבודה מומלץ (צעד אחר צעד)

1. מאיר: חיבור Figma/Canva (אם רלוונטי) + התקנת Dart and Flutter + Design plugins → סשן חדש.
2. Claude: Design System מהקוד → **publish באישור מאיר**.
3. Claude: פלטת גרפים מאומתת + עדכון tokens (ענף נפרד, דרך נחיל 9×9 לפי CLAUDE.md).
4. Claude: golden tests light/dark למסכי מפתח (אחרי שיהיה Flutter SDK).
5. Claude: קנבס Design למסכים חדשים לפני מימוש.
6. Claude: Slides למשקיעים + חומרי חנות.

---

## 10. משטחים אחרים של Claude ששווים ל-BuildSmart

| משטח | שימוש ב-BuildSmart |
|---|---|
| Claude for PowerPoint | ליטוש סופי של מצגת משקיעים אחרי ייצוא PPTX מ-Slides |
| Claude for Google Slides/Sheets | אם עובדים עם שותפים ב-Google: גרפי פיננסים native |
| Claude mobile + מצלמה | לצלם באתר בנייה (מדף, מוצר, תווית) ולקבל ניתוח, כהשראה לזרימות ברקוד/קטלוג |
| Claude in Chrome / desktop | QA ויזואלי של ה-web app החי (GitHub Pages) מהמחשב של מאיר עם הלוגין שלו |
| Motion (Team/Enterprise בלבד) | וידאו preview לחנויות. בחשבון הנוכחי אין גישה, אז החלופה היא הקלטת Playwright + ffmpeg |
| API (vision) | בעתיד: זיהוי מוצר מתמונה בתוך האפליקציה עצמה |

**תזכורת:** Claude לא מחולל תמונות raster. תמונות מוצר ושיווק צריכות צילום אמיתי או Adobe Firefly (connector).

### נספח: מה **לא** לעשות
- לא לפרסם Artifact, לא להזמין דפוס, ולא לפרסם ברשתות בלי אישור מפורש.
- לא להשתמש ב-"Copy Any Design" (העתקת עיצוב של אחרים).
- לא לסמוך על `get_screenshot` של Figma לבדיקה ויזואלית: לפי התיעוד הוא מחזיר בתוך Claude רק תיאור. לצילומים לבדוק עם Playwright.
- לא לשנות קוד אפליקציה בלי הנחיל 9×9 (חוק-על #0 ב-CLAUDE.md).
