# Round 3: vehicle livery, packaging dieline, information architecture (Mermaid), OG/social-share image
import os
S='/home/user/buildsmart/docs/design/samples'
def w(rel,t):
    p=os.path.join(S,rel); os.makedirs(os.path.dirname(p),exist_ok=True); open(p,'w',encoding='utf-8').write(t); print('wrote',rel)
OR,ORD,INK,DK='#F26B1D','#D65A0E','#1A1A1A','#141009'
HAT='<path d="M232 600 C232 420 352 300 512 300 C672 300 792 420 792 600 Z" fill="#fff"/><rect x="472" y="270" width="80" height="150" rx="24" fill="#fff"/><rect x="180" y="590" width="664" height="78" rx="39" fill="#fff"/>'
# ---- 27 environmental: delivery-truck livery (side elevation) ----
w('27-environmental/truck-livery.svg', f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 520" width="1200" height="520" role="img" aria-label="חיפוי משאית אספקה" font-family="Heebo">
<rect width="1200" height="520" fill="#EEF0F2"/><rect x="0" y="440" width="1200" height="80" fill="#C9CDD2"/>
<rect x="60" y="110" width="760" height="300" rx="10" fill="#fff" stroke="#9AA0A6" stroke-width="3"/>
<path d="M60 370 L820 290 L820 410 L60 410Z" fill="{OR}"/><path d="M60 395 L820 345 L820 410 L60 410Z" fill="{ORD}"/>
<g transform="translate(110 150) scale(.12)"><rect width="1024" height="1024" rx="228" fill="{OR}"/>{HAT}</g>
<text x="780" y="200" text-anchor="end" font-size="64" font-weight="900" fill="{INK}">BuildSmart</text>
<text x="780" y="250" text-anchor="start" font-size="34" font-weight="700" fill="{ORD}" direction="rtl">חומרי בניין · ישר לאתר</text>
<text x="780" y="300" text-anchor="end" font-size="26" font-weight="700" fill="#141009">buildsmart.example · *5555</text>
<path d="M830 190 H990 L1080 290 V410 H830Z" fill="{DK}"/><path d="M850 210 H980 L1050 290 H850Z" fill="#9CC3E6"/>
<rect x="830" y="330" width="250" height="16" fill="{OR}"/>
{''.join(f'<circle cx="{x}" cy="420" r="46" fill="#222"/><circle cx="{x}" cy="420" r="20" fill="#888"/>' for x in (180,320,700,960))}
<text x="600" y="495" text-anchor="middle" font-size="18" fill="#555" direction="rtl">דוגמת חיפוי (livery) · צד שמאל · קנה מידה סכמטי</text></svg>''')
# ---- 28 packaging: cement-bag dieline (flat, with cut/fold/glue/bleed lines) ----
W,H,G=400,600,60  # face width, height, gusset
x0=40
import json
BITS=json.load(open(S+'/17-codes/ean13.json'))['bits']
BAR=''.join(f'<rect x="{i*2.1:.1f}" y="0" width="2.1" height="90" fill="#000"/>' for i,b in enumerate(BITS) if b=='1')
faces=[('גב',x0,W),('קפל',x0+W,G),('חזית',x0+W+G,W),('קפל',x0+2*W+G,G)]
parts=''
for nm,x,wd in faces:
    fill='#fff' if nm!='חזית' else '#FFF6EE'
    parts+=f'<rect x="{x}" y="80" width="{wd}" height="{H}" fill="{fill}"/>'
front_x=x0+W+G
parts+=f'''<g transform="translate({front_x} 80)"><rect width="{W}" height="170" fill="{OR}"/><g transform="translate(24 24) scale(.12)"><rect width="1024" height="1024" rx="228" fill="{ORD}"/>{HAT}</g>
<text x="{W-24}" y="70" text-anchor="start" font-size="40" font-weight="900" fill="#fff" direction="rtl">מלט פורטלנד</text><text x="{W-24}" y="120" text-anchor="end" font-size="26" fill="#fff">CEM II/A-LL 42.5 N</text>
<text x="{W/2}" y="330" text-anchor="middle" font-size="120" font-weight="900" fill="{INK}">25</text><text x="{W/2}" y="380" text-anchor="middle" font-size="36" font-weight="700" fill="{INK}" direction="rtl">ק״ג נטו</text>
<rect x="24" y="470" width="{W-48}" height="100" rx="8" fill="#fff" stroke="{INK}"/><text x="{W-40}" y="510" text-anchor="start" font-size="18" direction="rtl">אזהרה: גורם לגירוי בעור ובעיניים.</text><text x="{W-40}" y="540" text-anchor="start" font-size="18" direction="rtl">יש להשתמש בכפפות ובמשקפי מגן.</text></g>
<g transform="translate({x0} 80)"><text x="{W-24}" y="60" text-anchor="start" font-size="28" font-weight="800" direction="rtl">הוראות ערבוב</text>
<text x="{W-24}" y="100" text-anchor="start" font-size="17" direction="rtl">בטון B30: 1 שק · 0.07 מ״ק חצץ · 0.05 מ״ק חול</text><text x="{W-24}" y="130" text-anchor="start" font-size="20" direction="rtl">מים: כ-14 ליטר לשק</text>
<g transform="translate({W-224} 440)">{BAR}<text x="100" y="110" text-anchor="middle" font-size="16" font-family="monospace">7290001234563</text></g></g>'''
total=2*W+2*G
dl=f'''<rect x="{x0-12}" y="68" width="{total+24}" height="{H+24}" fill="none" stroke="#00A3E0" stroke-width="2" stroke-dasharray="2 6"/>
<rect x="{x0}" y="80" width="{total}" height="{H}" fill="none" stroke="#E4007C" stroke-width="2.5"/>
{''.join(f'<line x1="{x}" y1="80" x2="{x}" y2="{80+H}" stroke="#00A651" stroke-width="2" stroke-dasharray="10 6"/>' for x in (x0+W,x0+W+G,x0+2*W+G))}
<rect x="{x0+total}" y="80" width="30" height="{H}" fill="#E9E2D9" stroke="#E4007C" stroke-width="2.5"/><text x="{x0+total+15}" y="{80+H/2}" font-size="14" text-anchor="middle" transform="rotate(90 {x0+total+15} {80+H/2})">GLUE</text>'''
leg='<g font-size="15" transform="translate(40 730)"><line x1="0" y1="0" x2="40" y2="0" stroke="#E4007C" stroke-width="2.5"/><text x="50" y="5">חיתוך (cut)</text><line x1="160" y1="0" x2="200" y2="0" stroke="#00A651" stroke-width="2" stroke-dasharray="10 6"/><text x="210" y="5">קיפול (fold)</text><line x1="330" y1="0" x2="370" y2="0" stroke="#00A3E0" stroke-width="2" stroke-dasharray="2 6"/><text x="380" y="5">bleed 3 מ״מ</text></g>'
w('28-packaging/cement-bag-dieline.svg', f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {total+120} 760" width="{total+120}" height="760" font-family="Heebo" role="img" aria-label="דייליין שק מלט"><rect width="100%" height="100%" fill="#F7F7F7"/>{parts}{dl}{leg}<text x="{(total+120)/2}" y="45" text-anchor="middle" font-size="22" font-weight="800" direction="rtl">דייליין שק מלט 25 ק״ג · פריסה שטוחה · סכמטי</text></svg>')
# ---- 29 information architecture: the app's real dial tree as Mermaid ----
mm='''flowchart RL
  APP((BuildSmart)) --> HOME[🏠 בית] & PROJ[🏗️ הפרויקטים] & BUY[🛒 רכש] & SET[⚙️ הגדרות]
  HOME --> H1[📐 מחשבונים] & H2[📦 קטלוג] & H3[🤖 עוזר AI] & H4[📋 רשימות]
  PROJ --> P1[פרויקט 1] & P2[פרויקט 2] & P3[פרויקט 3] & P4[📊 מרכז פיננסים · 10]
  BUY --> B1[🛒 הסל שלי] & B2[📦 הזמנות]
  B2 --> B3[6 שירותי שרשרת אספקה]
  SET --> S1[פרופיל · דרגות · 🎮 מועדון 7] & S2[הגדרות מתקדמות · 10 קטגוריות · ~70]'''
w('29-information-architecture/menu-ia.mmd', mm)
w('29-information-architecture/menu-ia.html', f'''<!doctype html><html lang="he"><head><meta charset="utf-8"><link rel="stylesheet" href="../_shared/bs.css"><style>body{{padding:20px;width:1200px;background:#fff}}h1{{font-size:24px;margin:0 0 10px}}</style>
<script src="https://cdn.jsdelivr.net/npm/mermaid@10.9.1/dist/mermaid.min.js"></script></head><body dir="rtl"><h1>ארכיטקטורת מידע · Menu FAB (מתוך CLAUDE.md)</h1>
<pre class="mermaid" dir="ltr">{mm}</pre><script>mermaid.initialize({{startOnLoad:false,theme:'base',themeVariables:{{primaryColor:'#FFF6EE',primaryBorderColor:'#F26B1D',lineColor:'#1A1A1A',fontFamily:'Heebo'}}}});mermaid.run().then(()=>window.done=1);</script></body></html>''')
# ---- 30 web/SEO: Open Graph share image 1200x630 ----
w('30-web-seo/og-image.html', '''<!doctype html><html lang="he" dir="rtl"><head><meta charset="utf-8"><link rel="stylesheet" href="../_shared/bs.css"><style>body{width:1200px;height:630px;background:#141009;color:#F4EEE4;display:grid;grid-template-columns:1fr 520px;align-items:center;padding:0 70px;overflow:hidden}</style></head><body>
<div><div style="font-size:30px;color:#F26B1D;font-weight:700">BuildSmart</div><div style="font-size:76px;font-weight:900;line-height:1.02;margin-top:10px">מלט פורטלנד<br>25 ק״ג</div><div style="font-size:54px;font-weight:900;color:#F26B1D;margin-top:18px">₪32.90</div><div style="font-size:24px;color:#A89E90;margin-top:8px">אספקה לאתר מחר · 07:00–10:00</div></div>
<img src="../01-vector/iso-site.svg" style="width:560px;border-radius:28px"></body></html>''')
w('30-web-seo/meta-tags.head.txt', '''<!-- Open Graph / Twitter / PWA meta for a product page (sample) -->
<meta property="og:type" content="product">
<meta property="og:title" content="מלט פורטלנד 25 ק״ג · ₪32.90 | BuildSmart">
<meta property="og:description" content="אספקה לאתר מחר בין 07:00 ל-10:00. הזמנה בשתי לחיצות.">
<meta property="og:image" content="https://buildsmart.example/og/cement-25.png">
<meta property="og:image:width" content="1200"><meta property="og:image:height" content="630">
<meta property="og:locale" content="he_IL">
<meta name="twitter:card" content="summary_large_image">
<meta name="theme-color" content="#F26B1D" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#141009" media="(prefers-color-scheme: dark)">
<link rel="icon" href="/icons/icon-48.png" sizes="48x48"><link rel="apple-touch-icon" href="/icons/icon-180.png">
''')
