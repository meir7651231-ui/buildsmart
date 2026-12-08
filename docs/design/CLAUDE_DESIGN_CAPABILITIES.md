# יכולות העיצוב הנטיביות של Claude — עבור BuildSmart

> גרסה 2 · 2026-12-07 · ענף `claude/design-capabilities`
> **ההיקף:** מה ש-Claude (המודל) יודע לעצב, לייצר, לנתח ולשפר **בעצמו**, דרך קוד, טקסט וראייה, **בלי שום connector**. העיקרון: כל פורמט שאפשר לכתוב בקוד או בטקסט הוא יכולת עיצוב.
> **הוכחה, לא רשימה:** לכל יכולת יש דוגמה אמיתית שקשורה ל-BuildSmart. היא נוצרה בסשן, רונדרה (Playwright / PIL / ffmpeg / LibreOffice / Flutter golden) ונבדקה ויזואלית.
> **גלריה:** [`samples/INDEX.html`](samples/INDEX.html) (פותחים בדפדפן, אחרי clone).
> כלים חיצוניים (connectors, plugins, סוגי Artifact, משטחים אחרים): בנספח [`CLAUDE_DESIGN_TOOLS_APPENDIX.md`](CLAUDE_DESIGN_TOOLS_APPENDIX.md).

## במספרים

| | |
|---|---|
| קטגוריות | **30** |
| יכולות מודגמות | **69** |
| הופקו, רונדרו ונבדקו בעין (✅) | **65** |
| קוד שנכתב אבל אין סביבת הרצה ב-container (📝) | **4** (Blender, SwiftUI, Compose, Figma plugin) |
| קבצי דוגמה | **170** (≈7MB) |
| סבבי הרחבה | **3** הופקו + סבב 4 ממופה (סעיף "ידוע, לא הודגם") |

## מה הרינדור תפס (ערך הבדיקה הוויזואלית)

הבדיקה הוויזואלית לא הייתה טקס. היא תפסה באגים אמיתיים, גם בדוגמאות שלי וגם באפליקציה עצמה:

1. **באפליקציה (Flutter, רינדור golden אמיתי של המקלדת):** החץ של "שלח" לא משוקף ל-RTL · התווית "?123" נשברת לשתי שורות ונחתכת · רמזי הספרות בשורה העליונה קטנים ובניגודיות נמוכה. ראה [`samples/21-vision-critique/keyboard-annotated.png`](samples/21-vision-critique/keyboard-annotated.png).
2. **ניגודיות המותג (חושבה בקוד):** `#F26B1D` כטקסט על לבן = **3.0:1**, כלומר AA-large בלבד. לטקסט קטן צריך `#D65A0E` או לבן על כתום כהה. צבעי chain (cyan/brass) נכשלים כטקסט וכצבעי גרף.
3. **Design→Code ב-Flutter:** ה-golden תפס overflow אנכי של 16px, וגם שכל כפתורי "הוסף" יצאו מושבתים כי לא הועבר `onAdd`. שני הבאגים תוקנו לפני שה-golden עבר.
4. **SVG עברי:** `direction="rtl"` עם `text-anchor="end"` גולש לצד הלא נכון, כי ב-RTL הערך `start` הוא הקצה הימני. תוקן במשאית ובדייליין.
5. **SVG שנטען דרך `<img>` לא טוען משאבים חיצוניים**, ולכן הברקוד הוטמע inline בדייליין.

## טקסונומיה מלאה, עם דוגמה לכל יכולת

### איור וקטורי ואייקונים · [`samples/01-vector/`](samples/01-vector/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| אייקון אפליקציה (SVG, גרדיאנט, גריד 1024) | [app-icon.svg](samples/01-vector/app-icon.svg) · [app-icon.png](samples/01-vector/app-icon.png) | ✅ |  |
| לוגו: טקסט שהומר ל-paths מתוך קובץ הפונט (fontTools), בלי תלות בפונט, עברית+לטינית | [logo-outlined.svg](samples/01-vector/logo-outlined.svg) · [logo-outlined.png](samples/01-vector/logo-outlined.png) | ✅ | הגליפים נשלפו מ-Heebo במשקל 800 (instancer של פונט משתנה) |
| סט אייקונים קווי, 12 אייקונים בגריד 24, currentColor (light/dark) | [icon-set.svg](samples/01-vector/icon-set.svg) · [icon-set.png](samples/01-vector/icon-set.png) · [icons](samples/01-vector/icons/) | ✅ |  |
| פטרן seamless (לבנים) | [pattern-brick.svg](samples/01-vector/pattern-brick.svg) · [pattern-brick.png](samples/01-vector/pattern-brick.png) | ✅ |  |
| איור איזומטרי מחושב (הטלה מתמטית): משטח בלוקים + שקי מלט | [iso-site.svg](samples/01-vector/iso-site.svg) · [iso-site.png](samples/01-vector/iso-site.png) | ✅ |  |

### UI/UX: מסכים, זרימות, מצבים · [`samples/02-ui/`](samples/02-ui/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| מסך אפליקציה מלא RTL 390×844 (קטלוג), light | [catalog-light.html](samples/02-ui/catalog-light.html) · [catalog-light.png](samples/02-ui/catalog-light.png) | ✅ | נתונים, מחירים ו-₪ אמיתיים, יעדי מגע 44px |
| אותו מסך ב-dark mode | [catalog-dark.html](samples/02-ui/catalog-dark.html) · [catalog-dark.png](samples/02-ui/catalog-dark.png) | ✅ |  |
| מסך מוצר עם איור מוצר ב-SVG | [product-detail.html](samples/02-ui/product-detail.html) · [product-detail.png](samples/02-ui/product-detail.png) | ✅ |  |
| מצבים: ריק / שגיאה / טעינה (skeleton) / אופליין | [states.html](samples/02-ui/states.html) · [states.png](samples/02-ui/states.png) | ✅ |  |
| Wireframe low-fi לזרימת checkout | [wireframe-checkout.html](samples/02-ui/wireframe-checkout.html) · [wireframe-checkout.png](samples/02-ui/wireframe-checkout.png) | ✅ |  |
| דיאגרמת user-flow עם נתיב כשל | [user-flow.html](samples/02-ui/user-flow.html) · [user-flow.png](samples/02-ui/user-flow.png) | ✅ |  |

### מערכת עיצוב ו-tokens · [`samples/03-design-system/`](samples/03-design-system/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| tokens.json כמקור אמת אחד (light/dark, spacing, radius, type) | [tokens.json](samples/03-design-system/tokens.json) | ✅ |  |
| יצירת קוד אוטומטית מה-tokens: CSS custom properties + קובץ Dart ל-Flutter | [tokens.css](samples/03-design-system/tokens.css) · [bs_tokens.g.dart](samples/03-design-system/bs_tokens.g.dart) | ✅ |  |
| דף רכיבים: כפתורים בכל המצבים (רגיל/לחוץ/פוקוס/מושבת), chips, שדות קלט כולל שגיאה, בהיר וכהה | [components.html](samples/03-design-system/components.html) · [components.png](samples/03-design-system/components.png) | ✅ |  |

### טיפוגרפיה · [`samples/04-typography/`](samples/04-typography/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| סולם טיפוגרפי, משקלים, BiDi עברית+לטינית+מספרים, ספרות tabular | [type-scale.html](samples/04-typography/type-scale.html) · [type-scale.png](samples/04-typography/type-scale.png) | ✅ |  |
| Subsetting לפונט web (fontTools → WOFF2): חיסכון של 80.3% | [Heebo-Regular-subset.woff2](samples/04-typography/Heebo-Regular-subset.woff2) · [font-subset-report.json](samples/04-typography/font-subset-report.json) | ✅ | 43,956 → 8,644 bytes |
| המרת אותיות ל-outlines (paths) | [logo-outlined.svg](samples/04-typography/../01-vector/logo-outlined.svg) | ✅ | ראה 01 |

### צבע · [`samples/05-color/`](samples/05-color/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| מטריצת ניגודיות WCAG שחושבה בקוד: 10 צבעי טקסט × 5 רקעים | [contrast-matrix.html](samples/05-color/contrast-matrix.html) · [contrast-matrix.png](samples/05-color/contrast-matrix.png) · [contrast-matrix.json](samples/05-color/contrast-matrix.json) | ✅ | ממצא: brand כטקסט על לבן = 3.0, כלומר AA-large בלבד |
| סולם brand 50–900 נגזר מצבע אחד + ניגודיות לכל דרגה | [brand-ramp.html](samples/05-color/brand-ramp.html) · [brand-ramp.png](samples/05-color/brand-ramp.png) | ✅ |  |
| ולידציית פלטת גרפים לעיוורון צבעים (skill dataviz) | — | ✅ | הורץ: צבעי chain נכשלו (ראה נספח) |

### Layout וגריד · [`samples/06-layout/`](samples/06-layout/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| גריד 8pt + 4 עמודות מעל מסך אמיתי | [grid-overlay.html](samples/06-layout/grid-overlay.html) · [grid-overlay.png](samples/06-layout/grid-overlay.png) | ✅ |  |

### מושן ואנימציה · [`samples/07-motion/`](samples/07-motion/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| Speed-dial של FAB (הדפוס של האפליקציה): CSS keyframes עם stagger, ‏reduced-motion | [fab-dial.html](samples/07-motion/fab-dial.html) · [fab-dial.png](samples/07-motion/fab-dial.png) · [fab-dial-strip.png](samples/07-motion/fab-dial-strip.png) | ✅ | 36 פריימים נלכדו ב-Web Animations API → ffmpeg |
| מיקרו-אינטראקציה: הוספה לסל → צ׳קמרק מצויר | [add-to-cart.html](samples/07-motion/add-to-cart.html) · [add-to-cart-strip.png](samples/07-motion/add-to-cart-strip.png) · [add-to-cart.mp4](samples/07-motion/add-to-cart.mp4) | ✅ |  |
| Lottie JSON שנכתב ידנית (2 שכבות, keyframes) + רינדור ב-lottie-web | [loader.lottie.json](samples/07-motion/loader.lottie.json) · [lottie-preview.html](samples/07-motion/lottie-preview.html) · [lottie-preview-strip.png](samples/07-motion/lottie-preview-strip.png) | ✅ |  |

### תלת-ממד · [`samples/08-3d/`](samples/08-3d/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| סצנת three.js פרוצדורלית (צללים, PBR): משטח בלוקים + שקים | [pallet-scene.html](samples/08-3d/pallet-scene.html) · [pallet-scene.png](samples/08-3d/pallet-scene.png) | ✅ | WebGL ב-Chromium headless (SwiftShader) |
| ייצוא glTF בינארי (GLB) מהסצנה | [pallet.glb](samples/08-3d/pallet.glb) | ✅ | מתאים ל-AR Quick Look / model-viewer |
| מודל OBJ מחושב: בלוק בטון חלול 40×20×20 | [concrete-block.obj](samples/08-3d/concrete-block.obj) | ✅ | 72 קודקודים |
| סקריפט Blender (bpy) לאותה סצנה | [blender_pallet.py](samples/08-3d/blender_pallet.py) | 📝 | Blender לא מותקן ב-container |

### Shaders ואמנות גנרטיבית · [`samples/09-generative/`](samples/09-generative/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| GLSL fragment shader: מרקם בטון (fbm noise) + סוויפ כתום | [concrete-shader.html](samples/09-generative/concrete-shader.html) · [concrete-shader.png](samples/09-generative/concrete-shader.png) | ✅ |  |
| אמנות גנרטיבית עם seed: קיר לבנים | [brick-wall-seed7.svg](samples/09-generative/brick-wall-seed7.svg) · [brick-wall-seed7.png](samples/09-generative/brick-wall-seed7.png) | ✅ |  |

### ויזואליזציית נתונים · [`samples/10-dataviz/`](samples/10-dataviz/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| גרף עמודות + קו, כותרת = ממצא, צבע מוביל אחד, RTL | [spend-by-category.html](samples/10-dataviz/spend-by-category.html) · [spend-by-category.png](samples/10-dataviz/spend-by-category.png) | ✅ |  |

### אינפוגרפיקה · [`samples/11-infographic/`](samples/11-infographic/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| "כמה אריחים צריך": 3 צעדים + תוכנית ריצוף, 1080×1350 | [tiles-calc.html](samples/11-infographic/tiles-calc.html) · [tiles-calc.png](samples/11-infographic/tiles-calc.png) | ✅ |  |

### מיתוג · [`samples/12-branding/`](samples/12-branding/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| ספר מותג: מהות, 3 חלופות סלוגן, לוגו + מרווח, קול וטון (כן/לא), צבע | [brand-book.html](samples/12-branding/brand-book.html) · [brand-book.png](samples/12-branding/brand-book.png) | ✅ |  |

### UX writing ומיקרו-קופי · [`samples/13-ux-writing/`](samples/13-ux-writing/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| 7 מצבים × כותרת/גוף/CTA + כללי כתיבה, גם כ-JSON לקוד | [microcopy.html](samples/13-ux-writing/microcopy.html) · [microcopy.png](samples/13-ux-writing/microcopy.png) · [microcopy.json](samples/13-ux-writing/microcopy.json) | ✅ |  |

### מחקר משתמשים · [`samples/14-research/`](samples/14-research/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| 2 פרסונות (קבלן, ספקית) עם משמעות עיצובית | [personas.html](samples/14-research/personas.html) · [personas.png](samples/14-research/personas.png) | ✅ | נתונים מומצאים לדוגמה, צריך אימות בראיונות |
| מפת מסע לקוח: 6 שלבים, עקומת רגש, הזדמנויות | [journey-map.html](samples/14-research/journey-map.html) · [journey-map.png](samples/14-research/journey-map.png) | ✅ |  |

### דפוס ו-PDF · [`samples/15-print/`](samples/15-print/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| כרטיס ביקור 90×50 מ״מ + bleed של 3 מ״מ, עם QR | [business-card.html](samples/15-print/business-card.html) · [business-card.pdf](samples/15-print/business-card.pdf) · [business-card.png](samples/15-print/business-card.png) | ✅ | RGB. ל-CMYK אמיתי צריך ghostscript או בית דפוס |
| פלייר A4 | [flyer-a4.html](samples/15-print/flyer-a4.html) · [flyer-a4.pdf](samples/15-print/flyer-a4.pdf) · [flyer-a4.png](samples/15-print/flyer-a4.png) | ✅ |  |
| שלט בטיחות לאתר A3 לרוחב | [site-sign-a3.html](samples/15-print/site-sign-a3.html) · [site-sign-a3.pdf](samples/15-print/site-sign-a3.pdf) · [site-sign-a3.png](samples/15-print/site-sign-a3.png) | ✅ |  |
| תווית מדף 70×40 מ״מ עם מחיר, QR ו-EAN-13 | [shelf-label.html](samples/15-print/shelf-label.html) · [shelf-label.pdf](samples/15-print/shelf-label.pdf) · [shelf-label.png](samples/15-print/shelf-label.png) | ✅ |  |

### עיבוד תמונה בקוד · [`samples/16-image/`](samples/16-image/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| מוקאפ טלפון: צילום מסך אמיתי בתוך מסגרת מכשיר עם צל | [phone-mockup.png](samples/16-image/phone-mockup.png) · [phone-frame-transparent.png](samples/16-image/phone-frame-transparent.png) | ✅ | PIL |
| צנרת תמונת מוצר: חיתוך חכם, תיקון צבע וחדות, דואוטון מותג, טשטוש + תווית RTL | [photo-pipeline.png](samples/16-image/photo-pipeline.png) | ✅ | על תמונה אמיתית מהריפו |
| אופטימיזציה: WebP/AVIF/JPEG ב-3 גדלים + דוח | [optimized](samples/16-image/optimized/) | ✅ | PNG 252KB → AVIF 1600px 32KB |

### ברקודים ו-QR · [`samples/17-codes/`](samples/17-codes/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| EAN-13 שקודד מהתקן (parity, ספרת ביקורת), SVG | [ean13-729000123456.svg](samples/17-codes/ean13-729000123456.svg) · [ean13-729000123456.png](samples/17-codes/ean13-729000123456.png) · [ean13.json](samples/17-codes/ean13.json) | ✅ |  |
| QR למוצר (SVG וקטורי) | [qr-product.svg](samples/17-codes/qr-product.svg) · [qr-product.png](samples/17-codes/qr-product.png) | ✅ |  |

### חומרי חנויות אפליקציות · [`samples/18-app-store/`](samples/18-app-store/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| צילום מסך לחנות 6.7" ‏(1290×2796) עם כותרת RTL | [screenshot-6.7in-1290x2796.png](samples/18-app-store/screenshot-6.7in-1290x2796.png) | ✅ |  |
| Feature graphic ל-Google Play ‏1024×500 | [feature-graphic.html](samples/18-app-store/feature-graphic.html) · [feature-graphic.png](samples/18-app-store/feature-graphic.png) | ✅ |  |
| ייצוא אייקון ב-8 גדלים (1024…48) | [icons](samples/18-app-store/icons/) | ✅ | cairosvg |

### שיווק ורשתות · [`samples/19-marketing/`](samples/19-marketing/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| פוסט אינסטגרם 1080×1080 | [instagram-post.html](samples/19-marketing/instagram-post.html) · [instagram-post.png](samples/19-marketing/instagram-post.png) | ✅ |  |
| מייל טרנזקציוני (table-layout תואם לקוחות מייל) | [email.html](samples/19-marketing/email.html) · [email.png](samples/19-marketing/email.png) | ✅ |  |

### נגישות · [`samples/20-accessibility/`](samples/20-accessibility/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| סימולציית עיוורון צבעים (Machado 2009) על מסך אמיתי: פרוטנופיה/דאוטרנופיה/טריטנופיה | [colorblind-sim.png](samples/20-accessibility/colorblind-sim.png) | ✅ | numpy, מטריצות במרחב לינארי |
| ביקורת יעדי מגע וניגודיות | [a11y-audit.json](samples/20-accessibility/a11y-audit.json) | ✅ |  |

### ביקורת עיצוב מתמונה (vision) · [`samples/21-vision-critique/`](samples/21-vision-critique/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| ביקורת על רינדור אמיתי של האפליקציה (מקלדת Flutter מ-golden) עם סימון 3 בעיות | [keyboard-annotated.png](samples/21-vision-critique/keyboard-annotated.png) | ✅ | 1) חץ "שלח" לא משוקף ל-RTL · 2) "?123" נשבר ל-2 שורות ונחתך · 3) רמזי ספרות קטנים בניגודיות נמוכה |
| השוואה ויזואלית (pixel diff) בין light ל-dark | [diff-light-vs-dark.png](samples/21-vision-critique/diff-light-vs-dark.png) · [diff-report.json](samples/21-vision-critique/diff-report.json) | ✅ |  |

### מצגות · [`samples/22-presentation/`](samples/22-presentation/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| דק PPTX ‏(python-pptx, פסקאות RTL) → PDF (LibreOffice) → PNG | [pitch-sample.pptx](samples/22-presentation/pitch-sample.pptx) · [pitch-sample.pdf](samples/22-presentation/pitch-sample.pdf) · [pitch-sample-slide-1.png](samples/22-presentation/pitch-sample-slide-1.png) | ✅ |  |

### שרטוט טכני / אדריכלות · [`samples/23-technical-drawing/`](samples/23-technical-drawing/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| תוכנית חדר רחצה ב-DXF (שכבות: קירות/כלים/אינסטלציה/מידות/טקסט) + רינדור | [bathroom-plan.dxf](samples/23-technical-drawing/bathroom-plan.dxf) · [bathroom-plan.png](samples/23-technical-drawing/bathroom-plan.png) | ✅ | נפתח ב-AutoCAD. תוויות באנגלית כי פונטי CAD לא תומכים בעברית |
| כתב כמויות שחושב מאותה גיאומטריה | [takeoff.json](samples/23-technical-drawing/takeoff.json) | ✅ |  |

### וידאו · [`samples/24-video/`](samples/24-video/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| סרטון preview אנכי 9:16 עם מעברי fade מרינדורים אמיתיים | [app-preview-9x16.mp4](samples/24-video/app-preview-9x16.mp4) · [app-preview-frame.png](samples/24-video/app-preview-frame.png) | ✅ | ffmpeg, ‏8 שניות |

### Design → Code ו-Code → Design · [`samples/25-design-to-code/`](samples/25-design-to-code/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| כרטיס מוצר ב-Flutter מה-tokens + golden test (light/dark, RTL, Semantics) | [product_card.dart](samples/25-design-to-code/flutter/product_card.dart) · [product_card_golden_test.dart](samples/25-design-to-code/flutter/product_card_golden_test.dart) · [product_card_light.png](samples/25-design-to-code/flutter/product_card_light.png) | ✅ | flutter analyze נקי, 2/2 עוברים. הרינדור תפס 2 באגים: overflow אנכי, וכפתורים מושבתים כי לא הועבר onAdd |
| אותו כרטיס ב-SwiftUI | [ProductCard.swift](samples/25-design-to-code/other/ProductCard.swift) | 📝 | אין Xcode |
| אותו כרטיס ב-Jetpack Compose | [ProductCard.kt](samples/25-design-to-code/other/ProductCard.kt) | 📝 | אין Android SDK |
| Code → Design: סקריפט plugin ל-Figma שמצייר את הכרטיס על הקנבס | [figma-plugin-code.js](samples/25-design-to-code/other/figma-plugin-code.js) | 📝 | דורש Figma desktop |

### מסמכים מעוצבים · [`samples/26-documents/`](samples/26-documents/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| כתב כמויות xlsx: RTL, נוסחאות, סגנונות, גרף native | [boq-ramat-gan.xlsx](samples/26-documents/boq-ramat-gan.xlsx) · [boq-ramat-gan.png](samples/26-documents/boq-ramat-gan.png) · [boq-ramat-gan-chart.png](samples/26-documents/boq-ramat-gan-chart.png) | ✅ |  |
| מפרט מוצר docx: ‏RTL (bidi), טבלה, ברקוד | [product-spec.docx](samples/26-documents/product-spec.docx) · [product-spec.png](samples/26-documents/product-spec.png) | ✅ |  |

### גרפיקה סביבתית ורכבים · [`samples/27-environmental/`](samples/27-environmental/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| חיפוי (livery) למשאית אספקה, הטלת צד | [truck-livery.svg](samples/27-environmental/truck-livery.svg) · [truck-livery.png](samples/27-environmental/truck-livery.png) | ✅ |  |

### אריזה · [`samples/28-packaging/`](samples/28-packaging/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| דייליין לשק מלט 25 ק״ג: חיתוך/קיפול/הדבקה/bleed, טקסט אזהרה, ברקוד מוטמע | [cement-bag-dieline.svg](samples/28-packaging/cement-bag-dieline.svg) · [cement-bag-dieline.png](samples/28-packaging/cement-bag-dieline.png) | ✅ | סכמטי, לא מידות יצרן |

### ארכיטקטורת מידע · [`samples/29-information-architecture/`](samples/29-information-architecture/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| עץ ה-Menu FAB האמיתי (מ-CLAUDE.md) ב-Mermaid → SVG | [menu-ia.mmd](samples/29-information-architecture/menu-ia.mmd) · [menu-ia.html](samples/29-information-architecture/menu-ia.html) · [menu-ia.png](samples/29-information-architecture/menu-ia.png) | ✅ |  |

### Web, SEO ושיתוף · [`samples/30-web-seo/`](samples/30-web-seo/)

| יכולת | דוגמה | מצב | הערה |
|---|---|---|---|
| תמונת Open Graph ‏1200×630 לעמוד מוצר | [og-image.html](samples/30-web-seo/og-image.html) · [og-image.png](samples/30-web-seo/og-image.png) | ✅ |  |
| תגיות meta: OG, Twitter, theme-color light/dark, אייקונים | [meta-tags.head.txt](samples/30-web-seo/meta-tags.head.txt) | ✅ |  |

## סבבי הרחבה ("מה עוד אני יודע לעשות שלא כתבתי?")

| סבב | מה נוסף |
|---|---|
| 1 | 01–14: וקטור, UI/UX, design system, טיפוגרפיה, צבע, layout, מושן, 3D, shaders/גנרטיבי, dataviz, אינפוגרפיקה, מיתוג, UX writing, מחקר |
| 2 | 15–26: דפוס/PDF, עיבוד תמונה, ברקוד/QR, חנויות אפליקציות, שיווק, נגישות (סימולציית עיוורון צבעים), ביקורת מתמונה, מצגות PPTX, שרטוט DXF, וידאו, Design↔Code ב-4 שפות, מסמכים xlsx/docx. גם: subsetting לפונט, אופטימיזציית תמונות, pixel diff |
| 3 | 27–30: livery לרכב, דייליין אריזה, ארכיטקטורת מידע (Mermaid), OG/SEO |
| 4 | ממופה בטבלה הבאה: יכולות שאני יודע לבצע ולא הופקה להן דוגמה בסבב הזה |

## ידוע, לא הודגם (סבב 4): עם השיטה

| תחום | יכולת | איך (בקוד) | למה לא הודגם עכשיו |
|---|---|---|---|
| AR | צפייה במוצר בחלל אמיתי | `<model-viewer>` + ה-`pallet.glb` שכבר הופק · USDZ ל-iOS | צריך מכשיר אמיתי לבדיקה |
| BIM/CAD | מודל IFC של קיר/חדר, STL להדפסת תלת-ממד | IfcOpenShell · numpy-stl | לא נדרש כרגע ל-BuildSmart |
| חיתוך לייזר/CNC | שלטים ותבניות ב-SVG עם קווי חיתוך | SVG עם stroke 0.01mm, שכבות cut/engrave | — |
| טפסים | תעודת משלוח PDF למילוי (AcroForm) | pypdf/reportlab. עברית דורשת shaping (python-bidi) | ספריית shaping לא מותקנת |
| ספריית רכיבים חיה | Widgetbook (Flutter) / Storybook | קוד קטלוג רכיבים + golden לכל מצב | שינוי קוד אפליקציה, צריך נחיל 9×9 |
| Tokens בתקן DTCG + Style Dictionary | pipeline אחד → CSS/Dart/Swift/Kotlin | Style Dictionary (npm) | ה-generator הפשוט כבר מודגם ב-03 |
| וידאו מתוכנת | Remotion (React→MP4), אנימציית canvas | npm remotion + ffmpeg | ffmpeg כבר מודגם ב-24 |
| Rive | state machines אינטראקטיביים | פורמט בינארי שנוצר בעורך Rive. Lottie הוא החלופה הפתוחה (מודגמת) | **מגבלה:** לא ניתן לכתוב `.riv` ישירות |
| ספרות/פונט | עיצוב גליפים חדשים ובניית פונט (TTF) | fontTools pens / FontForge script | ייעודי. ההמרה לגליפים מודגמת ב-01 |
| אייקון-פונט / SVG sprite | `<symbol>` sprite או TTF של אייקונים | fontTools / svg sprite | — |
| מפות | מפת אזורי אספקה סכמטית, D3 geo | D3 + GeoJSON | דורש נתוני גבולות |
| PWA | splash screens, manifest, maskable icons | cairosvg + JSON | ייצוא האייקונים מודגם ב-18 |
| בדיקת UX אוטומטית | axe-core על דפים, ‏pseudo-localization (מחרוזות ארוכות ×1.4) | Playwright + axe | — |
| מחקר | ניתוח card-sorting, תסריט ראיון, SUS, heuristic evaluation | Python/מסמכים | אין נתוני משתמשים |
| A/B | יצירת וריאנטים (צבע/קופי/layout) לכל מסך, אוטומטית | תבנית + נתונים → N רינדורים | — |
| מרצ׳נדייז | חולצות/קסדות/אפוד ממותג, מדבקות | SVG על תבנית מוצר | — |
| סאונד | sonic logo / צליל אישור | WebAudio / sox → WAV | לא עיצוב חזותי. Claude לא שומע את התוצאה |

## מגבלות אמיתיות (מאומתות)

- **אין יצירת תמונות raster "מצולמות" או איורים מציוריים** (diffusion). כל הוויזואל כאן בנוי מקוד: SVG, HTML/CSS, WebGL, PIL. לצילומי מוצר אמיתיים צריך צילום, או מחולל תמונות חיצוני (נספח).
- **ראייה = פריימים, לא זמן:** אנימציה נבדקת בפריימים ובפס-פריימים, לא בצפייה רציפה.
- **אין סביבות native:** Blender, Xcode, Android SDK ו-Figma desktop לא זמינים ב-container. הקוד שלהם נכתב (📝) ולא הורץ.
- **CMYK אמיתי לדפוס** דורש ghostscript או בית דפוס. ה-PDF כאן הוא RGB עם bleed.
- **CAD:** פונטי ה-SHX של DXF לא תומכים בעברית, ולכן התוויות בשרטוט באנגלית.
- הנתונים בדוגמאות (מחירים, פרסונות, "6 שעות בשבוע") הם **לדוגמה** ודורשים אימות לפני שימוש חיצוני.

## איך לשחזר

הסקריפטים שייצרו את הכל שמורים ב-[`samples/_generators/`](samples/_generators/). הם רצו מ-scratchpad, ולכן יש בהם נתיבים מוחלטים: `g1`–`g8` מייצרים, `render.js` מרנדר, ו-`g7_index.py` בונה את הגלריה והטבלאות מתוך manifest אחד. כל דוגמה שמורה עם קובץ המקור שלה (HTML/SVG/JSON/py/dart) לצד הרינדור, כך שאפשר לערוך את המקור ולרנדר מחדש. הכלים שנדרשו: Playwright+Chromium, Pillow, numpy, ffmpeg, ImageMagick, LibreOffice, pdftoppm, fontTools, ezdxf, qrcode, cairosvg, python-pptx, python-docx, openpyxl, three.js, lottie-web, mermaid (CDN), Flutter 3.44.

## נספח

כל הכלים החיצוניים (7 סוגי Artifact, 14 יכולות runtime, ‏skills, ‏30 plugins, ‏24 connectors, מפת 3 עמודות לכל משטחי Claude, ומקורות רשמיים): [`CLAUDE_DESIGN_TOOLS_APPENDIX.md`](CLAUDE_DESIGN_TOOLS_APPENDIX.md).
