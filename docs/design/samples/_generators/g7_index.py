# One manifest → docs/design/samples/INDEX.html (gallery) + docs/design/CLAUDE_DESIGN_CAPABILITIES.md (catalog)
import os, html
D='/home/user/buildsmart/docs/design'; S=D+'/samples'
OK,CODE='✅','📝'   # ✅ produced + rendered + looked at · 📝 code/file produced but NOT executable here
M=[
('01-vector','איור וקטורי ואייקונים',[
 ('אייקון אפליקציה (SVG, גרדיאנט, גריד 1024)',['app-icon.svg','app-icon.png'],OK,''),
 ('לוגו: טקסט שהומר ל-paths מתוך קובץ הפונט (fontTools), בלי תלות בפונט, עברית+לטינית',['logo-outlined.svg','logo-outlined.png'],OK,'הגליפים נשלפו מ-Heebo במשקל 800 (instancer של פונט משתנה)'),
 ('סט אייקונים קווי, 12 אייקונים בגריד 24, currentColor (light/dark)',['icon-set.svg','icon-set.png','icons/'],OK,''),
 ('פטרן seamless (לבנים)',['pattern-brick.svg','pattern-brick.png'],OK,''),
 ('איור איזומטרי מחושב (הטלה מתמטית): משטח בלוקים + שקי מלט',['iso-site.svg','iso-site.png'],OK,'')]),
('02-ui','UI/UX: מסכים, זרימות, מצבים',[
 ('מסך אפליקציה מלא RTL 390×844 (קטלוג), light',['catalog-light.html','catalog-light.png'],OK,'נתונים, מחירים ו-₪ אמיתיים, יעדי מגע 44px'),
 ('אותו מסך ב-dark mode',['catalog-dark.html','catalog-dark.png'],OK,''),
 ('מסך מוצר עם איור מוצר ב-SVG',['product-detail.html','product-detail.png'],OK,''),
 ('מצבים: ריק / שגיאה / טעינה (skeleton) / אופליין',['states.html','states.png'],OK,''),
 ('Wireframe low-fi לזרימת checkout',['wireframe-checkout.html','wireframe-checkout.png'],OK,''),
 ('דיאגרמת user-flow עם נתיב כשל',['user-flow.html','user-flow.png'],OK,'')]),
('03-design-system','מערכת עיצוב ו-tokens',[
 ('tokens.json כמקור אמת אחד (light/dark, spacing, radius, type)',['tokens.json'],OK,''),
 ('יצירת קוד אוטומטית מה-tokens: CSS custom properties + קובץ Dart ל-Flutter',['tokens.css','bs_tokens.g.dart'],OK,''),
 ('דף רכיבים: כפתורים בכל המצבים (רגיל/לחוץ/פוקוס/מושבת), chips, שדות קלט כולל שגיאה, בהיר וכהה',['components.html','components.png'],OK,'')]),
('04-typography','טיפוגרפיה',[
 ('סולם טיפוגרפי, משקלים, BiDi עברית+לטינית+מספרים, ספרות tabular',['type-scale.html','type-scale.png'],OK,''),
 ('Subsetting לפונט web (fontTools → WOFF2): חיסכון של 80.3%',['Heebo-Regular-subset.woff2','font-subset-report.json'],OK,'43,956 → 8,644 bytes'),
 ('המרת אותיות ל-outlines (paths)',['../01-vector/logo-outlined.svg'],OK,'ראה 01')]),
('05-color','צבע',[
 ('מטריצת ניגודיות WCAG שחושבה בקוד: 10 צבעי טקסט × 5 רקעים',['contrast-matrix.html','contrast-matrix.png','contrast-matrix.json'],OK,'ממצא: brand כטקסט על לבן = 3.0, כלומר AA-large בלבד'),
 ('סולם brand 50–900 נגזר מצבע אחד + ניגודיות לכל דרגה',['brand-ramp.html','brand-ramp.png'],OK,''),
 ('ולידציית פלטת גרפים לעיוורון צבעים (skill dataviz)',[],OK,'הורץ: צבעי chain נכשלו (ראה נספח)')]),
('06-layout','Layout וגריד',[('גריד 8pt + 4 עמודות מעל מסך אמיתי',['grid-overlay.html','grid-overlay.png'],OK,'')]),
('07-motion','מושן ואנימציה',[
 ('Speed-dial של FAB (הדפוס של האפליקציה): CSS keyframes עם stagger, ‏reduced-motion',['fab-dial.html','fab-dial.png','fab-dial-strip.png','fab-dial.mp4','fab-dial.gif'],OK,'36 פריימים נלכדו ב-Web Animations API → ffmpeg'),
 ('מיקרו-אינטראקציה: הוספה לסל → צ׳קמרק מצויר',['add-to-cart.html','add-to-cart-strip.png','add-to-cart.mp4','add-to-cart.gif'],OK,''),
 ('Lottie JSON שנכתב ידנית (2 שכבות, keyframes) + רינדור ב-lottie-web',['loader.lottie.json','lottie-preview.html','lottie-preview-strip.png'],OK,'')]),
('08-3d','תלת-ממד',[
 ('סצנת three.js פרוצדורלית (צללים, PBR): משטח בלוקים + שקים',['pallet-scene.html','pallet-scene.png'],OK,'WebGL ב-Chromium headless (SwiftShader)'),
 ('ייצוא glTF בינארי (GLB) מהסצנה',['pallet.glb'],OK,'מתאים ל-AR Quick Look / model-viewer'),
 ('מודל OBJ מחושב: בלוק בטון חלול 40×20×20',['concrete-block.obj'],OK,'72 קודקודים'),
 ('סקריפט Blender (bpy) לאותה סצנה',['blender_pallet.py'],CODE,'Blender לא מותקן ב-container')]),
('09-generative','Shaders ואמנות גנרטיבית',[
 ('GLSL fragment shader: מרקם בטון (fbm noise) + סוויפ כתום',['concrete-shader.html','concrete-shader.png'],OK,''),
 ('אמנות גנרטיבית עם seed: קיר לבנים',['brick-wall-seed7.svg','brick-wall-seed7.png'],OK,'')]),
('10-dataviz','ויזואליזציית נתונים',[('גרף עמודות + קו, כותרת = ממצא, צבע מוביל אחד, RTL',['spend-by-category.html','spend-by-category.png'],OK,'')]),
('11-infographic','אינפוגרפיקה',[('"כמה אריחים צריך": 3 צעדים + תוכנית ריצוף, 1080×1350',['tiles-calc.html','tiles-calc.png'],OK,'')]),
('12-branding','מיתוג',[('ספר מותג: מהות, 3 חלופות סלוגן, לוגו + מרווח, קול וטון (כן/לא), צבע',['brand-book.html','brand-book.png'],OK,'')]),
('13-ux-writing','UX writing ומיקרו-קופי',[('7 מצבים × כותרת/גוף/CTA + כללי כתיבה, גם כ-JSON לקוד',['microcopy.html','microcopy.png','microcopy.json'],OK,'')]),
('14-research','מחקר משתמשים',[('2 פרסונות (קבלן, ספקית) עם משמעות עיצובית',['personas.html','personas.png'],OK,'נתונים מומצאים לדוגמה, צריך אימות בראיונות'),
 ('מפת מסע לקוח: 6 שלבים, עקומת רגש, הזדמנויות',['journey-map.html','journey-map.png'],OK,'')]),
('15-print','דפוס ו-PDF',[
 ('כרטיס ביקור 90×50 מ״מ + bleed של 3 מ״מ, עם QR',['business-card.html','business-card.pdf','business-card.png'],OK,'RGB. ל-CMYK אמיתי צריך ghostscript או בית דפוס'),
 ('פלייר A4',['flyer-a4.html','flyer-a4.pdf','flyer-a4.png'],OK,''),
 ('שלט בטיחות לאתר A3 לרוחב',['site-sign-a3.html','site-sign-a3.pdf','site-sign-a3.png'],OK,''),
 ('תווית מדף 70×40 מ״מ עם מחיר, QR ו-EAN-13',['shelf-label.html','shelf-label.pdf','shelf-label.png'],OK,'')]),
('16-image','עיבוד תמונה בקוד',[
 ('מוקאפ טלפון: צילום מסך אמיתי בתוך מסגרת מכשיר עם צל',['phone-mockup.png','phone-frame-transparent.png'],OK,'PIL'),
 ('צנרת תמונת מוצר: חיתוך חכם, תיקון צבע וחדות, דואוטון מותג, טשטוש + תווית RTL',['photo-pipeline.png'],OK,'על תמונה אמיתית מהריפו'),
 ('אופטימיזציה: WebP/AVIF/JPEG ב-3 גדלים + דוח',['optimized/'],OK,'PNG 252KB → AVIF 1600px 32KB')]),
('17-codes','ברקודים ו-QR',[('EAN-13 שקודד מהתקן (parity, ספרת ביקורת), SVG',['ean13-729000123456.svg','ean13-729000123456.png','ean13.json'],OK,''),
 ('QR למוצר (SVG וקטורי)',['qr-product.svg','qr-product.png'],OK,'')]),
('18-app-store','חומרי חנויות אפליקציות',[
 ('צילום מסך לחנות 6.7" ‏(1290×2796) עם כותרת RTL',['screenshot-6.7in-1290x2796.png'],OK,''),
 ('Feature graphic ל-Google Play ‏1024×500',['feature-graphic.html','feature-graphic.png'],OK,''),
 ('ייצוא אייקון ב-8 גדלים (1024…48)',['icons/'],OK,'cairosvg')]),
('19-marketing','שיווק ורשתות',[('פוסט אינסטגרם 1080×1080',['instagram-post.html','instagram-post.png'],OK,''),
 ('מייל טרנזקציוני (table-layout תואם לקוחות מייל)',['email.html','email.png'],OK,'')]),
('20-accessibility','נגישות',[('סימולציית עיוורון צבעים (Machado 2009) על מסך אמיתי: פרוטנופיה/דאוטרנופיה/טריטנופיה',['colorblind-sim.png'],OK,'numpy, מטריצות במרחב לינארי'),
 ('ביקורת יעדי מגע וניגודיות',['a11y-audit.json'],OK,'')]),
('21-vision-critique','ביקורת עיצוב מתמונה (vision)',[
 ('ביקורת על רינדור אמיתי של האפליקציה (מקלדת Flutter מ-golden) עם סימון 3 בעיות',['keyboard-annotated.png'],OK,'1) חץ "שלח" לא משוקף ל-RTL · 2) "?123" נשבר ל-2 שורות ונחתך · 3) רמזי ספרות קטנים בניגודיות נמוכה'),
 ('השוואה ויזואלית (pixel diff) בין light ל-dark',['diff-light-vs-dark.png','diff-report.json'],OK,'')]),
('22-presentation','מצגות',[('דק PPTX ‏(python-pptx, פסקאות RTL) → PDF (LibreOffice) → PNG',['pitch-sample.pptx','pitch-sample.pdf','pitch-sample-slide-1.png','pitch-sample-slide-2.png','pitch-sample-slide-3.png'],OK,'')]),
('23-technical-drawing','שרטוט טכני / אדריכלות',[('תוכנית חדר רחצה ב-DXF (שכבות: קירות/כלים/אינסטלציה/מידות/טקסט) + רינדור',['bathroom-plan.dxf','bathroom-plan.png'],OK,'נפתח ב-AutoCAD. תוויות באנגלית כי פונטי CAD לא תומכים בעברית'),
 ('כתב כמויות שחושב מאותה גיאומטריה',['takeoff.json'],OK,'')]),
('24-video','וידאו',[('סרטון preview אנכי 9:16 עם מעברי fade מרינדורים אמיתיים',['app-preview-9x16.mp4','app-preview-frame.png'],OK,'ffmpeg, ‏8 שניות')]),
('25-design-to-code','Design → Code ו-Code → Design',[
 ('כרטיס מוצר ב-Flutter מה-tokens + golden test (light/dark, RTL, Semantics)',['flutter/product_card.dart','flutter/product_card_golden_test.dart','flutter/product_card_light.png','flutter/product_card_dark.png'],OK,'flutter analyze נקי, 2/2 עוברים. הרינדור תפס 2 באגים: overflow אנכי, וכפתורים מושבתים כי לא הועבר onAdd'),
 ('אותו כרטיס ב-SwiftUI',['other/ProductCard.swift'],CODE,'אין Xcode'),
 ('אותו כרטיס ב-Jetpack Compose',['other/ProductCard.kt'],CODE,'אין Android SDK'),
 ('Code → Design: סקריפט plugin ל-Figma שמצייר את הכרטיס על הקנבס',['other/figma-plugin-code.js'],CODE,'דורש Figma desktop')]),
('26-documents','מסמכים מעוצבים',[('כתב כמויות xlsx: RTL, נוסחאות, סגנונות, גרף native',['boq-ramat-gan.xlsx','boq-ramat-gan.png','boq-ramat-gan-chart.png'],OK,''),
 ('מפרט מוצר docx: ‏RTL (bidi), טבלה, ברקוד',['product-spec.docx','product-spec.png'],OK,'')]),
('27-environmental','גרפיקה סביבתית ורכבים',[('חיפוי (livery) למשאית אספקה, הטלת צד',['truck-livery.svg','truck-livery.png'],OK,'')]),
('28-packaging','אריזה',[('דייליין לשק מלט 25 ק״ג: חיתוך/קיפול/הדבקה/bleed, טקסט אזהרה, ברקוד מוטמע',['cement-bag-dieline.svg','cement-bag-dieline.png'],OK,'סכמטי, לא מידות יצרן')]),
('29-information-architecture','ארכיטקטורת מידע',[('עץ ה-Menu FAB האמיתי (מ-CLAUDE.md) ב-Mermaid → SVG',['menu-ia.mmd','menu-ia.html','menu-ia.png'],OK,'')]),
('30-web-seo','Web, SEO ושיתוף',[('תמונת Open Graph ‏1200×630 לעמוד מוצר',['og-image.html','og-image.png'],OK,''),('תגיות meta: OG, Twitter, theme-color light/dark, אייקונים',['meta-tags.head.txt'],OK,'')]),
]
# ---- verify every referenced file exists ----
miss=[]
for cat,_,caps in M:
    for _,files,_,_ in caps:
        for f in files:
            p=os.path.normpath(os.path.join(S,cat,f))
            if not os.path.exists(p): miss.append(p)
assert not miss, miss
ncat=len(M); ncap=sum(len(c) for _,_,c in M); nok=sum(1 for _,_,c in M for x in c if x[2]==OK)
nfiles=sum(1 for r,_,fs in os.walk(S) for f in fs if '_shared' not in r and f!='INDEX.html')
print(ncat,ncap,nok,nfiles)

# ---- gallery ----
cards=''
for cat,title,caps in M:
    items=''
    for name,files,st,note in caps:
        img=next((f for f in files if f.endswith('.png')),None)
        th=f'<a href="{cat}/{img}"><img loading="lazy" src="{cat}/{img}" alt=""></a>' if img else '<div class="noimg">קוד / נתונים</div>'
        links=' · '.join(f'<a href="{cat}/{f}">{html.escape(os.path.basename(f.rstrip("/")) or f)}</a>' for f in files)
        items+=f'<figure>{th}<figcaption><b>{st} {html.escape(name)}</b><small>{html.escape(note)}</small><span>{links}</span></figcaption></figure>'
    cards+=f'<section id="{cat}"><h2>{html.escape(title)} <code dir="ltr">{cat}</code></h2><div class="grid">{items}</div></section>'
toc=''.join(f'<a href="#{c}">{html.escape(t)}</a>' for c,t,_ in M)
open(S+'/INDEX.html','w',encoding='utf-8').write(f'''<!doctype html><html lang="he" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>גלריית יכולות עיצוב · BuildSmart</title>
<link rel="stylesheet" href="_shared/bs.css"><style>body{{padding:24px max(4vw,16px);max-width:1400px;margin:auto}}h1{{font-size:clamp(28px,4vw,44px);margin:0}}
nav{{display:flex;flex-wrap:wrap;gap:6px;margin:16px 0 8px}}nav a{{font-size:14px;padding:4px 10px;border:1px solid var(--div);border-radius:99px;color:var(--ink);text-decoration:none}}
section{{border-top:2px solid var(--ink);padding:14px 0 6px;margin-top:18px}}h2{{margin:0 0 12px;font-size:22px}}h2 code{{font-size:13px;color:var(--muted)}}
.grid{{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,300px),1fr));gap:14px}}figure{{margin:0;background:var(--card);border:1px solid var(--div);border-radius:14px;overflow:hidden;display:grid;grid-template-rows:220px auto}}
figure img{{width:100%;height:220px;object-fit:contain;background:#f3efe9;display:block}}.noimg{{display:grid;place-items:center;background:#f3efe9;color:var(--muted)}}
figcaption{{padding:10px 12px;display:grid;gap:4px;font-size:14px}}figcaption small{{color:var(--muted)}}figcaption span{{font-size:12px;overflow-wrap:anywhere}}figcaption a{{color:var(--brand-dk)}}
.stats{{display:flex;gap:28px;flex-wrap:wrap;margin-top:10px}}.stats b{{font-size:34px;display:block;color:var(--brand-dk)}}</style></head><body>
<h1>יכולות העיצוב הנטיביות של Claude: דוגמאות BuildSmart</h1><p class="muted">כל דוגמה נוצרה בסשן, בקוד בלבד, בלי connector חיצוני, ורונדרה ונבדקה ויזואלית. ✅ = הופק ורונדר · 📝 = קוד שנכתב אבל אין סביבת הרצה ב-container.</p>
<div class="stats"><div><b>{ncat}</b>קטגוריות</div><div><b>{ncap}</b>יכולות מודגמות</div><div><b>{nok}</b>הופקו ורונדרו</div><div><b>{nfiles}</b>קבצי דוגמה</div></div>
<nav>{toc}</nav>{cards}</body></html>''')
open('/tmp/claude-0/s/552415230352/scratchpad/manifest_counts.txt','w').write(f'{ncat} {ncap} {nok} {nfiles}')
# markdown table rows for catalog
md=''
for cat,title,caps in M:
    md+=f'\n### {title} · [`samples/{cat}/`](samples/{cat}/)\n\n| יכולת | דוגמה | מצב | הערה |\n|---|---|---|---|\n'
    for name,files,st,note in caps:
        link=' · '.join(f'[{os.path.basename(f.rstrip("/"))}](samples/{cat}/{f})' for f in files[:3]) or '—'
        md+=f'| {name} | {link} | {st} | {note} |\n'
open('/tmp/claude-0/s/552415230352/scratchpad/catalog_rows.md','w').write(md)
