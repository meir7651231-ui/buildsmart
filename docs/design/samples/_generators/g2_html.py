# Group 2: HTML-rendered samples (UI/UX, design system, type, color, grid, dataviz, brand, UX writing, research, infographic, diagrams)
import os, json, math
S = '/home/user/buildsmart/docs/design/samples'
def w(rel, txt):
    p = os.path.join(S, rel); os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'w', encoding='utf-8').write(txt); print('wrote', rel)

w('_shared/bs.css', '''@font-face{font-family:Heebo;src:url(../../../../app_flutter/assets/fonts/Heebo.ttf) format("truetype");font-weight:100 900}
:root{--brand:#F26B1D;--brand-dk:#D65A0E;--bg:#FAFAFA;--card:#FFFFFF;--ink:#1A1A1A;--muted:#6E655B;--div:#E9E2D9;--ok:#1F9D57;--err:#CE3A32;--warn:#B45309;
--r-sm:8px;--r-md:12px;--r-lg:20px;--s1:4px;--s2:8px;--s3:12px;--s4:16px;--s5:24px;--s6:32px}
.dark{--bg:#141009;--card:#1F1A13;--ink:#F4EEE4;--muted:#A89E90;--div:#2E271D}
*{box-sizing:border-box}body{margin:0;font-family:Heebo,system-ui,sans-serif;background:var(--bg);color:var(--ink)}
.phone{width:390px;height:844px;overflow:hidden;position:relative;background:var(--bg);display:flex;flex-direction:column}
.status{height:44px;display:flex;justify-content:space-between;align-items:center;padding:0 22px;font-size:14px;font-weight:600}
.btn{font:inherit;font-weight:700;border:0;border-radius:var(--r-md);padding:12px 18px;min-height:44px;cursor:pointer}
.btn-p{background:var(--brand);color:#fff}.btn-s{background:transparent;color:var(--ink);border:1.5px solid var(--div)}
.chip{display:inline-flex;align-items:center;gap:6px;padding:6px 12px;border-radius:99px;background:var(--card);border:1px solid var(--div);font-size:14px;white-space:nowrap}
.chip.on{background:var(--brand);color:#fff;border-color:var(--brand)}
.card{background:var(--card);border:1px solid var(--div);border-radius:var(--r-lg)}
.price{font-weight:800;font-variant-numeric:tabular-nums}
.muted{color:var(--muted)}''')

HEAD = lambda title, extra='': f'<!doctype html><html lang="he" dir="rtl"><head><meta charset="utf-8"><title>{title}</title><link rel="stylesheet" href="../_shared/bs.css"><style>{extra}</style></head>'

products = [('מלט פורטלנד 25 ק״ג','נשר','32.90','במלאי · 340 יח׳','#C9C2B6'),
            ('בלוק בטון 20 ס״מ','אקרשטיין','4.20','במלאי · 2,100 יח׳','#9E9A92'),
            ('צינור PEX 16 מ״מ · 100 מ׳','פולירול','289.00','נשארו 6','#FB923C'),
            ('דבק קרמיקה C2TE 25 ק״ג','טמבור','54.90','במלאי','#E9E2D9'),
            ('ברז פרח למטבח','חמת','189.00','אזל · חוזר ב-12.12','#B8B8B8')]
ICON = {
 'cart':'<path d="M3 4h2l2 11h11l2-8H6"/><circle cx="9" cy="20" r="1.5"/><circle cx="17" cy="20" r="1.5"/>',
 'search':'<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>',
 'mic':'<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0 0 14 0M12 18v3"/>',
 'scan':'<path d="M4 7V4h3M17 4h3v3M20 17v3h-3M7 20H4v-3M7 12h10"/>',
 'home':'<path d="M3 11l9-7 9 7v9H3z"/>','box':'<path d="M3 7l9-4 9 4v10l-9 4-9-4z"/><path d="M3 7l9 4 9-4M12 11v10"/>',
 'gear':'<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M5 19l2-2M17 7l2-2"/>',
 'plus':'<path d="M12 5v14M5 12h14"/>','alert':'<path d="M12 3l10 18H2z"/><path d="M12 10v4M12 17v.5"/>','wifi':'<path d="M2 9a15 15 0 0 1 20 0M5 13a10 10 0 0 1 14 0M8.5 16.5a5 5 0 0 1 7 0M12 20v.5"/><path d="M3 3l18 18"/>'}
def ic(n, s=22, c='currentColor'): return f'<svg width="{s}" height="{s}" viewBox="0 0 24 24" fill="none" stroke="{c}" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">{ICON[n]}</svg>'

def catalog(dark=False):
    rows=''.join(f'''<article class="card" style="display:grid;grid-template-columns:72px 1fr auto;gap:12px;padding:12px;align-items:center">
<div style="width:72px;height:72px;border-radius:12px;background:{c}" aria-hidden="true"></div>
<div style="min-width:0"><div style="font-weight:700;font-size:16px;line-height:1.3">{n}</div><div class="muted" style="font-size:13px">{b} · <span style="color:{'var(--err)' if 'אזל' in st else 'var(--warn)' if 'נשארו' in st else 'var(--ok)'}">{st}</span></div>
<div class="price" style="font-size:18px;margin-top:4px">₪{p}</div></div>
<button class="btn btn-p" aria-label="הוסף לסל" style="padding:0;width:44px" {'disabled style="opacity:.4;padding:0;width:44px"' if 'אזל' in st else ''}>{ic('plus',20,'#fff')}</button></article>''' for n,b,p,st,c in products)
    return HEAD('קטלוג', '') + f'''<body class="{'dark' if dark else ''}"><main class="phone">
<div class="status"><span>9:41</span><span>●●● 5G</span></div>
<header style="padding:4px 16px 12px"><h1 style="margin:0;font-size:28px;font-weight:800">קטלוג</h1>
<div style="margin-top:12px;display:flex;align-items:center;gap:8px;background:var(--card);border:1.5px solid var(--div);border-radius:14px;padding:0 12px;height:48px">
{ic('search')}<span class="muted" style="flex:1">חפש מוצר, מותג או מק״ט</span>{ic('mic')}{ic('scan')}</div>
<div style="display:flex;gap:8px;margin-top:12px;overflow:hidden"><span class="chip on">הכל</span><span class="chip">שלד ובנייה</span><span class="chip">אינסטלציה</span><span class="chip">חשמל</span></div></header>
<section style="padding:0 16px;display:grid;gap:10px;flex:1">{rows}</section>
<nav style="position:absolute;bottom:0;inset-inline:0;height:84px;background:var(--card);border-top:1px solid var(--div);display:flex;justify-content:space-around;padding-top:10px;font-size:12px">
<span style="display:grid;justify-items:center;color:var(--brand)">{ic('home')}בית</span><span style="display:grid;justify-items:center">{ic('box')}פרויקטים</span><span style="display:grid;justify-items:center">{ic('cart')}רכש</span><span style="display:grid;justify-items:center">{ic('gear')}הגדרות</span></nav>
<button class="btn btn-p" aria-label="סל · 3 פריטים" style="position:absolute;bottom:100px;left:16px;border-radius:99px;display:flex;gap:8px;align-items:center;box-shadow:0 6px 16px rgba(242,107,29,.35)">{ic('cart',20,'#fff')} 3 · ₪376.00</button>
</main></body></html>'''
w('02-ui/catalog-light.html', catalog(False))
w('02-ui/catalog-dark.html', catalog(True))

w('02-ui/product-detail.html', HEAD('מוצר') + f'''<body><main class="phone">
<div class="status"><span>9:41</span><span>●●● 5G</span></div>
<div style="height:300px;background:linear-gradient(160deg,#E9E2D9,#C9C2B6);display:grid;place-items:center">
<svg width="170" height="210" viewBox="0 0 170 210" aria-label="שק מלט"><path d="M20 10h130l12 40-12 150H20L8 50z" fill="#F4EEE4" stroke="#B8AE9F" stroke-width="3"/><rect x="35" y="70" width="100" height="44" rx="6" fill="#F26B1D"/><text x="85" y="100" text-anchor="middle" font-family="Heebo" font-weight="800" font-size="22" fill="#fff">25 ק״ג</text><text x="85" y="150" text-anchor="middle" font-family="Heebo" font-weight="700" font-size="18" fill="#1A1A1A">מלט פורטלנד</text></svg></div>
<section style="padding:20px 16px;display:grid;gap:14px">
<div class="muted" style="font-size:14px">נשר · מק״ט 7290001234567</div>
<h1 style="margin:0;font-size:26px;line-height:1.2">מלט פורטלנד CEM II 42.5 · שק 25 ק״ג</h1>
<div style="display:flex;align-items:baseline;gap:10px"><span class="price" style="font-size:30px">₪32.90</span><span class="muted" style="text-decoration:line-through">₪36.50</span><span class="chip" style="color:var(--ok);border-color:var(--ok)">−10% למשטח</span></div>
<div class="card" style="padding:12px 14px;display:grid;grid-template-columns:1fr 1fr;gap:8px;font-size:14px"><span class="muted">משקל</span><span>25 ק״ג</span><span class="muted">תקן</span><span>ת״י 1</span><span class="muted">כיסוי</span><span>≈ 0.1 מ״ק בטון</span><span class="muted">אספקה</span><span>מחר, 07:00–10:00</span></div>
<div style="display:flex;gap:10px;align-items:center"><div class="card" style="display:flex;align-items:center;gap:14px;padding:6px 10px"><button class="btn btn-s" style="width:44px;padding:0">−</button><b style="font-size:20px;min-width:2ch;text-align:center">12</b><button class="btn btn-s" style="width:44px;padding:0">+</button></div>
<button class="btn btn-p" style="flex:1;font-size:17px">הוסף לסל · ₪394.80</button></div></section></main></body></html>''')

# states: empty / error / loading / offline
st_css = '.st{width:390px;height:520px;display:grid;place-content:center;justify-items:center;gap:12px;text-align:center;padding:24px}.sk{background:linear-gradient(90deg,#eee 0,#f7f7f7 50%,#eee 100%);border-radius:12px}'
w('02-ui/states.html', HEAD('מצבים', st_css + 'body{display:grid;grid-template-columns:repeat(4,390px);gap:16px;padding:16px;width:max-content}') + f'''<body>
<div class="card st"><svg width="96" height="96" viewBox="0 0 24 24" fill="none" stroke="#F26B1D" stroke-width="1.2">{ICON['cart']}</svg><h2 style="margin:0">הסל ריק</h2><p class="muted" style="margin:0;max-width:28ch">עוד לא הוספת מוצרים. אפשר להתחיל מהקטלוג או לסרוק ברקוד באתר.</p><button class="btn btn-p">לקטלוג</button></div>
<div class="card st"><svg width="96" height="96" viewBox="0 0 24 24" fill="none" stroke="#CE3A32" stroke-width="1.2">{ICON['alert']}</svg><h2 style="margin:0">ההזמנה לא נשלחה</h2><p class="muted" style="margin:0;max-width:30ch">הספק לא אישר את מועד האספקה. הסל נשמר — אפשר לבחור מועד אחר.</p><div style="display:flex;gap:8px"><button class="btn btn-p">בחר מועד</button><button class="btn btn-s">פרטים</button></div></div>
<div class="card" style="width:390px;height:520px;padding:24px;display:flex;flex-direction:column;gap:18px" aria-busy="true" aria-label="טוען מוצרים">{''.join('<div style="display:grid;grid-template-columns:72px 1fr;gap:12px"><div class="sk" style="height:72px"></div><div style="display:grid;gap:8px;align-content:center"><div class="sk" style="height:14px;width:80%"></div><div class="sk" style="height:12px;width:50%"></div><div class="sk" style="height:16px;width:30%"></div></div></div>' for _ in range(4))}</div>
<div class="card st"><svg width="96" height="96" viewBox="0 0 24 24" fill="none" stroke="#6E655B" stroke-width="1.2">{ICON['wifi']}</svg><h2 style="margin:0">אין קליטה באתר</h2><p class="muted" style="margin:0;max-width:30ch">ממשיכים לעבוד: הסל נשמר במכשיר ויישלח אוטומטית כשהחיבור יחזור.</p><span class="chip">3 פעולות ממתינות</span></div>
</body></html>''')

# low-fi wireframe
w('02-ui/wireframe-checkout.html', HEAD('wireframe', '.wf{width:360px;height:700px;border:2px solid #333;border-radius:24px;padding:20px;display:grid;gap:12px;align-content:start;font-family:Heebo;background:#fff}.bx{border:2px dashed #888;border-radius:8px;display:grid;place-items:center;color:#555;font-size:14px}body{display:flex;gap:24px;padding:20px;width:max-content;background:#f3f3f3}') + '''<body>
<div class="wf"><div class="bx" style="height:40px">← סיכום הזמנה</div><div class="bx" style="height:90px">כתובת אתר + מפת אתר</div><div class="bx" style="height:60px">חלון אספקה (בחירה)</div><div class="bx" style="height:200px">רשימת פריטים · כמות · מחיר</div><div class="bx" style="height:70px">אמצעי תשלום / תנאי שוטף+30</div><div class="bx" style="height:56px;background:#ddd">כפתור ראשי: אשר הזמנה</div></div>
<div class="wf"><div class="bx" style="height:40px">← אישור</div><div class="bx" style="height:160px">✓ איור הצלחה</div><div class="bx" style="height:40px">מספר הזמנה + ETA</div><div class="bx" style="height:120px">ציר זמן: אושר ← הועמס ← בדרך ← נמסר</div><div class="bx" style="height:56px;background:#ddd">עקוב אחר המשלוח</div><div class="bx" style="height:44px">שתף עם מנהל העבודה</div></div>
</body></html>''')

# user-flow diagram (SVG in HTML)
nodes=[('חיפוש / סריקה',40),('כרטיס מוצר',220),('סל',400),('חלון אספקה',580),('אישור ספק',760),('מעקב משלוח',940)]
svg=''.join(f'<g><rect x="{x}" y="60" width="150" height="56" rx="12" fill="{"#F26B1D" if i in (0,5) else "#fff"}" stroke="#1A1A1A" stroke-width="1.5"/><text x="{x+75}" y="94" text-anchor="middle" font-size="16" font-weight="700" fill="{"#fff" if i in (0,5) else "#1A1A1A"}">{t}</text></g>' for i,(t,x) in enumerate(nodes))
arr=''.join(f'<line x1="{x+150}" y1="88" x2="{x+180}" y2="88" stroke="#1A1A1A" stroke-width="1.5" marker-end="url(#a)"/>' for _,x in nodes[:-1])
w('02-ui/user-flow.html', HEAD('flow','body{direction:ltr;padding:10px;width:max-content}') + f'''<body><svg width="1110" height="220" viewBox="0 0 1110 220" font-family="Heebo" role="img" aria-label="זרימת הזמנה מקצה לקצה">
<defs><marker id="a" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0 0L10 5L0 10z"/></marker></defs>
<text x="1090" y="30" text-anchor="end" font-size="20" font-weight="800" direction="rtl">זרימת הזמנה · 6 צעדים, 2 נקודות כשל</text>{svg}{arr}
<path d="M835 116 C835 180 475 180 475 120" fill="none" stroke="#CE3A32" stroke-width="1.5" stroke-dasharray="6 4" marker-end="url(#a)"/><text x="655" y="190" text-anchor="middle" font-size="14" fill="#CE3A32" direction="rtl">ספק דחה → חזרה לסל, הסל נשמר</text></svg></body></html>''')

# ---------- design system ----------
tokens = {"color":{"brand":{"light":"#F26B1D","dark":"#F26B1D"},"brand-strong":{"light":"#D65A0E","dark":"#F7843D"},"bg":{"light":"#FAFAFA","dark":"#141009"},"card":{"light":"#FFFFFF","dark":"#1F1A13"},
 "ink":{"light":"#1A1A1A","dark":"#F4EEE4"},"muted":{"light":"#6E655B","dark":"#A89E90"},"divider":{"light":"#E9E2D9","dark":"#2E271D"},"success":{"light":"#1F9D57","dark":"#34C779"},"danger":{"light":"#CE3A32","dark":"#F06A62"},"warning-text":{"light":"#B45309","dark":"#F2A516"}},
 "space":{"1":4,"2":8,"3":12,"4":16,"5":24,"6":32},"radius":{"sm":8,"md":12,"lg":20,"pill":999},
 "type":{"family":"Heebo","scale":{"display":[32,800,1.15],"title":[26,800,1.2],"headline":[20,700,1.3],"body":[16,400,1.5],"label":[14,600,1.4],"caption":[13,400,1.4]}}}
w('03-design-system/tokens.json', json.dumps(tokens, ensure_ascii=False, indent=2))
css=':root{\n'+''.join(f'  --c-{k}:{v["light"]};\n' for k,v in tokens['color'].items())+''.join(f'  --space-{k}:{v}px;\n' for k,v in tokens['space'].items())+''.join(f'  --radius-{k}:{v}px;\n' for k,v in tokens['radius'].items())+'}\n[data-theme=dark]{\n'+''.join(f'  --c-{k}:{v["dark"]};\n' for k,v in tokens['color'].items())+'}\n'
w('03-design-system/tokens.css', css)
def camel(k): a=k.split('-'); return a[0]+''.join(x.title() for x in a[1:])
dart='// GENERATED from tokens.json — sample of token → Flutter code generation\nimport \'package:flutter/material.dart\';\n\nclass BsTokens {\n'+''.join(f'  static const {camel(k)}Light = Color(0xFF{v["light"][1:]});\n  static const {camel(k)}Dark = Color(0xFF{v["dark"][1:]});\n' for k,v in tokens['color'].items())+''.join(f'  static const double space{k} = {v};\n' for k,v in tokens['space'].items())+''.join(f'  static const double radius{k.title()} = {v};\n' for k,v in tokens['radius'].items())+'}\n'
w('03-design-system/bs_tokens.g.dart', dart)
sw=''.join(f'<div style="display:grid;gap:4px"><div style="display:flex;border-radius:10px;overflow:hidden;border:1px solid #ddd"><div style="flex:1;height:54px;background:{v["light"]}"></div><div style="flex:1;height:54px;background:{v["dark"]}"></div></div><b style="font-size:13px">{k}</b><code style="font-size:11px;direction:ltr">{v["light"]} / {v["dark"]}</code></div>' for k,v in tokens['color'].items())
btns=lambda dark: f'''<div class="{'dark' if dark else ''}" style="background:var(--bg);color:var(--ink);padding:16px;border-radius:16px;display:grid;gap:12px">
<div style="display:flex;gap:8px;flex-wrap:wrap"><button class="btn btn-p">ראשי</button><button class="btn btn-p" style="filter:brightness(.9)">לחוץ</button><button class="btn btn-p" style="outline:3px solid #1A73E8;outline-offset:2px">פוקוס</button><button class="btn btn-p" disabled style="opacity:.4">מושבת</button><button class="btn btn-s">משני</button></div>
<div style="display:flex;gap:8px;flex-wrap:wrap"><span class="chip on">נבחר</span><span class="chip">רגיל</span><span class="chip" style="color:var(--ok);border-color:var(--ok)">✓ במלאי</span><span class="chip" style="color:var(--err);border-color:var(--err)">אזל</span></div>
<label style="display:grid;gap:6px;font-size:14px;font-weight:600">כמות (שקים)<input value="12" style="font:inherit;font-size:16px;padding:10px 12px;border-radius:12px;border:1.5px solid var(--div);background:var(--card);color:var(--ink)"></label>
<label style="display:grid;gap:6px;font-size:14px;font-weight:600;color:var(--err)">כתובת אתר<input value="" placeholder="רחוב, עיר" style="font:inherit;font-size:16px;padding:10px 12px;border-radius:12px;border:1.5px solid var(--err);background:var(--card)"><span style="font-weight:400;font-size:13px">חסרה כתובת — הספק לא יוכל לתאם אספקה</span></label></div>'''
w('03-design-system/components.html', HEAD('רכיבים','body{padding:20px;width:880px}h2{margin:18px 0 10px}') + f'''<body><h1 style="margin:0">BuildSmart · מערכת עיצוב (דגימה)</h1><p class="muted">טוקנים → CSS + Dart נוצרים מאותו קובץ tokens.json. שמאל = בהיר, ימין = כהה.</p>
<h2>צבעים (בהיר | כהה)</h2><div style="display:grid;grid-template-columns:repeat(5,1fr);gap:12px">{sw}</div>
<h2>רכיבים ומצבים</h2><div style="display:grid;grid-template-columns:1fr 1fr;gap:16px">{btns(False)}{btns(True)}</div></body></html>''')

# ---------- typography ----------
scale=tokens['type']['scale']
rows=''.join(f'<div style="display:grid;grid-template-columns:120px 1fr;align-items:baseline;gap:16px;border-bottom:1px solid #eee;padding:10px 0"><code style="direction:ltr;font-size:12px">{k} {v[0]}/{v[1]}/{v[2]}</code><div style="font-size:{v[0]}px;font-weight:{v[1]};line-height:{v[2]}">מלט פורטלנד 25 ק״ג — ₪32.90</div></div>' for k,v in scale.items())
weights=''.join(f'<span style="font-weight:{x};font-size:28px">בנה {x}</span>' for x in (300,400,500,600,700,800,900))
w('04-typography/type-scale.html', HEAD('טיפוגרפיה','body{padding:24px;width:820px}') + f'''<body><h1 style="margin:0 0 4px;font-size:32px;font-weight:800">Heebo · סולם טיפוגרפי</h1><p class="muted" style="margin:0 0 16px">6 רמות, יחס ≈1.2. מספרים tabular לעמודות מחיר. פונט משתנה (wght 100–900).</p>{rows}
<h2 style="margin-top:24px">משקלים</h2><div style="display:flex;gap:18px;flex-wrap:wrap">{weights}</div>
<h2>עברית + לטינית + מספרים במשפט אחד (BiDi)</h2><p style="font-size:20px">הזמנה #4512 · 12 × בלוק 20 ס״מ (BLK-20) = ₪50.40 · אספקה 07:00–10:00</p>
<p style="font-size:20px;font-variant-numeric:tabular-nums;direction:ltr;text-align:right">₪1,234.50<br>₪   89.90<br>₪   32.90</p></body></html>''')

# ---------- color: palette + contrast matrix (computed) ----------
def lum(h):
    r,g,b=[int(h[i:i+2],16)/255 for i in (1,3,5)]
    f=lambda c: c/12.92 if c<=0.03928 else ((c+0.055)/1.055)**2.4
    return 0.2126*f(r)+0.7152*f(g)+0.0722*f(b)
def cr(a,b):
    la,lb=lum(a),lum(b); return (max(la,lb)+0.05)/(min(la,lb)+0.05)
fgs=[('ink','#1A1A1A'),('muted','#6E655B'),('brand','#F26B1D'),('brand-strong','#D65A0E'),('success','#1F9D57'),('danger','#CE3A32'),('warning-text','#B45309'),('chain-cyan','#22D3EE'),('chain-brass','#EAB308'),('white','#FFFFFF')]
bgs=[('bg','#FAFAFA'),('card','#FFFFFF'),('bg-dark','#141009'),('brand','#F26B1D'),('brand-strong','#D65A0E')]
res={}; tr=''
for fn,fc in fgs:
    cells=''
    for bn,bc in bgs:
        c=cr(fc,bc); res[f'{fn}/{bn}']=round(c,2)
        tag='AAA' if c>=7 else 'AA' if c>=4.5 else 'AA-large' if c>=3 else 'FAIL'
        col={'AAA':'#1F9D57','AA':'#1F9D57','AA-large':'#B45309','FAIL':'#CE3A32'}[tag]
        cells+=f'<td style="background:{bc};color:{fc};font-weight:700;text-align:center;padding:8px">Aa {c:.2f}<br><span style="font-size:11px;background:#fff;color:{col};padding:0 4px;border-radius:4px">{tag}</span></td>'
    tr+=f'<tr><th style="text-align:right;padding:6px">{fn}<br><code style="font-size:11px">{fc}</code></th>{cells}</tr>'
json.dump(res,open(os.path.join(S,'05-color/contrast-matrix.json'),'w'),indent=1)
w('05-color/contrast-matrix.html', HEAD('ניגודיות','body{padding:20px;width:900px}table{border-collapse:collapse;width:100%}td,th{border:1px solid #ddd}') + f'''<body><h1 style="margin:0 0 6px;font-size:26px">ניגודיות WCAG 2.x — חושב בקוד, לא בעין</h1>
<p class="muted" style="margin:0 0 12px">מסקנה: brand כטקסט על לבן = AA-large בלבד (3.0) → לטקסט קטן להשתמש ב-brand-strong או בלבן על brand-strong. chain-cyan/brass לא לטקסט על בהיר.</p>
<table><tr><th></th>{''.join(f'<th>{b}<br><code style="font-size:11px">{c}</code></th>' for b,c in bgs)}</tr>{tr}</table></body></html>''')

# OKLCH-ish ramp generation of brand (via simple HSL tint/shade in linear space)
def mix(h1,h2,t):
    a=[int(h1[i:i+2],16) for i in (1,3,5)]; b=[int(h2[i:i+2],16) for i in (1,3,5)]
    return '#'+''.join(f'{round(a[i]+(b[i]-a[i])*t):02X}' for i in range(3))
ramp=[mix('#FFFFFF','#F26B1D',t) for t in (0.08,0.2,0.4,0.65,0.85)]+['#F26B1D']+[mix('#F26B1D','#2A0F00',t) for t in (0.15,0.3,0.48,0.66)]
names=[50,100,200,300,400,500,600,700,800,900]
w('05-color/brand-ramp.html', HEAD('ramp','body{padding:20px;width:900px}') + '<body><h1 style="margin:0 0 10px;font-size:24px">סולם brand 50–900 (נגזר מ-#F26B1D)</h1><div style="display:grid;grid-template-columns:repeat(10,1fr);gap:6px">'+''.join(f'<div><div style="height:90px;border-radius:10px;background:{c}"></div><b>{n}</b><br><code style="font-size:11px">{c}</code><br><span style="font-size:11px">{cr(c,"#FFFFFF"):.1f}:1 על לבן</span></div>' for n,c in zip(names,ramp))+'</div></body></html>')

# ---------- layout & grid ----------
w('06-layout/grid-overlay.html', HEAD('grid','.ov{position:absolute;inset:0;pointer-events:none;background-image:repeating-linear-gradient(0deg,rgba(242,107,29,.18) 0 1px,transparent 1px 8px),repeating-linear-gradient(90deg,rgba(242,107,29,.18) 0 1px,transparent 1px 8px)}.cols{position:absolute;inset:0 16px;display:grid;grid-template-columns:repeat(4,1fr);gap:16px;pointer-events:none}.cols div{background:rgba(31,157,87,.12)}') +
  catalog(False).split('<body class="">')[1].replace('</main>','<div class="ov"></div><div class="cols"><div></div><div></div><div></div><div></div></div></main>'))

# ---------- dataviz: validated palette bar + line in pure SVG via JS ----------
w('10-dataviz/spend-by-category.html', HEAD('dataviz','body{padding:20px;width:760px}') + '''<body>
<h1 style="margin:0;font-size:24px">חומרי שלד = 46% מההוצאה ברבעון</h1><p class="muted" style="margin:4px 0 14px">הוצאה לפי קטגוריה, פרויקט "רמת גן 12", ₪ אלפים · Q4</p>
<div id="bars" style="display:grid;gap:10px"></div>
<h2 style="font-size:18px;margin:22px 0 6px">הזמנות בשבוע · מגמה עולה</h2><svg id="ln" width="720" height="220" style="direction:ltr" role="img" aria-label="הזמנות לשבוע, 12 שבועות"></svg>
<script>{const d=[["שלד ובנייה",184],["אינסטלציה",92],["חשמל",61],["גמר וריצוף",48],["כלים וציוד",15]];const M=184;
document.getElementById('bars').innerHTML=d.map(([n,v],i)=>`<div style="display:grid;grid-template-columns:110px 1fr 60px;gap:10px;align-items:center"><span>${n}</span><div style="height:26px;border-radius:0 4px 4px 0;background:${i?'#B8AE9F':'#D65A0E'};width:${v/M*100}%"></div><b style="font-variant-numeric:tabular-nums">₪${v}K</b></div>`).join('');
const y=[14,18,17,22,21,26,29,27,33,35,38,41],W=720,H=220,P=30,s=document.getElementById('ln');const X=i=>W-P-i*(W-2*P)/11,Y=v=>H-P-v/45*(H-2*P);
let g='';for(const t of [0,15,30,45])g+=`<line x1="${P}" x2="${W-P}" y1="${Y(t)}" y2="${Y(t)}" stroke="#E9E2D9"/><text x="${W-4}" y="${Y(t)+4}" font-size="12" text-anchor="end" fill="#6E655B">${t}</text>`;
g+=`<polyline fill="none" stroke="#D65A0E" stroke-width="2.5" points="${y.map((v,i)=>X(i)+','+Y(v)).join(' ')}"/>`;g+=y.map((v,i)=>`<circle cx="${X(i)}" cy="${Y(v)}" r="4" fill="#D65A0E" stroke="#fff" stroke-width="2"/>`).join('');
g+=`<text x="${X(11)+4}" y="${Y(41)-12}" font-size="14" font-weight="700" text-anchor="start">שבוע 12: 41 הזמנות</text>`;for(let i=0;i<12;i+=2)g+=`<text x="${X(i)}" y="${H-8}" font-size="12" text-anchor="middle" fill="#6E655B">ש${i+1}</text>`;s.innerHTML=g;}</script></body></html>''')

# ---------- infographic: tile quantity calculation ----------
w('11-infographic/tiles-calc.html', HEAD('אינפוגרפיקה','body{width:1080px;height:1350px;background:#141009;color:#F4EEE4;padding:64px;display:grid;gap:28px;align-content:start}') + '''<body>
<h1 style="margin:0;font-size:64px;line-height:1.05;font-weight:900">כמה אריחים<br><span style="color:#F26B1D">באמת</span> צריך?</h1>
<p style="margin:0;font-size:26px;color:#A89E90">חדר 4.2 × 3.5 מ׳ · אריח 60×60 · שלושה צעדים</p>
<div style="display:grid;grid-template-columns:repeat(3,1fr);gap:20px">
<div style="background:#1F1A13;border-radius:24px;padding:28px"><div style="font-size:90px;font-weight:900;color:#F26B1D">1</div><h3 style="font-size:30px;margin:0">שטח</h3><p style="font-size:24px">4.2 × 3.5 =<br><b style="font-size:44px">14.7 מ״ר</b></p></div>
<div style="background:#1F1A13;border-radius:24px;padding:28px"><div style="font-size:90px;font-weight:900;color:#F26B1D">2</div><h3 style="font-size:30px;margin:0">פחת</h3><p style="font-size:24px">חיתוכים ושבר: +10%<br><b style="font-size:44px">16.2 מ״ר</b></p></div>
<div style="background:#1F1A13;border-radius:24px;padding:28px"><div style="font-size:90px;font-weight:900;color:#F26B1D">3</div><h3 style="font-size:30px;margin:0">ארגזים</h3><p style="font-size:24px">ארגז = 1.44 מ״ר<br><b style="font-size:44px">12 ארגזים</b></p></div></div>
<svg viewBox="0 0 950 420" width="950" height="420" role="img" aria-label="תוכנית ריצוף 7 על 6 אריחים"><rect x="0" y="0" width="950" height="420" fill="#1F1A13" rx="24"/>
<g transform="translate(250 30)"><rect width="420" height="350" fill="none" stroke="#F4EEE4" stroke-width="3"/>
''' + ''.join(f'<rect x="{c*60+1}" y="{r*60+1}" width="58" height="58" fill="{"#F26B1D" if (c==6 or r==5) else "#3A3127"}" opacity="{".55" if (c==6 or r==5) else "1"}"/>' for r in range(6) for c in range(7)) + '''</g>
<text x="230" y="210" text-anchor="end" font-size="24" fill="#F4EEE4" font-family="Heebo">3.5 מ׳</text><text x="460" y="410" text-anchor="middle" font-size="24" fill="#F4EEE4" font-family="Heebo">4.2 מ׳</text>
<text x="700" y="120" font-size="22" fill="#F26B1D" font-family="Heebo">■ אריחים חתוכים</text></svg>
<p style="margin:0;font-size:22px;color:#A89E90">BuildSmart מחשב את זה אוטומטית בכרטיס המוצר · מקור: חישוב גיאומטרי, פחת 10% מקובל לריצוף ישר</p></body></html>''')

# ---------- branding: brand book page ----------
w('12-branding/brand-book.html', HEAD('ספר מותג','body{padding:40px;width:1100px}section{display:grid;grid-template-columns:260px 1fr;gap:30px;border-top:2px solid #1A1A1A;padding:22px 0}h2{margin:0;font-size:26px}') + '''<body>
<h1 style="font-size:52px;margin:0 0 8px;font-weight:900">BuildSmart · ספר מותג</h1><p class="muted" style="font-size:20px;margin:0 0 20px">מהדורה 0.1 · דוגמה שנוצרה מתוך הקוד הקיים</p>
<section><h2>מהות</h2><div style="font-size:18px;line-height:1.6"><b>הבטחה:</b> כל חומר לאתר — בזמן, במחיר שקוף, בלי טלפונים.<br><b>קהל:</b> קבלנים, מנהלי עבודה, ספקי חומרי בניין, שליחים.<br><b>אישיות:</b> ישיר · מקצועי · חם · יעיל. לא "הייטקיסטי", לא חנפני.</div></section>
<section><h2>שם וסלוגן — חלופות</h2><ol style="font-size:20px;margin:0;line-height:1.8"><li><b>BuildSmart</b> — "הזמנת חומרים. בלי כאב ראש."</li><li><b>BuildSmart</b> — "מהקטלוג לאתר — בזמן."</li><li><b>BuildSmart</b> — "בונים חכם. מזמינים מהר."</li></ol></section>
<section><h2>לוגו</h2><div style="display:flex;gap:24px;align-items:center"><img src="../01-vector/logo-outlined.svg" alt="לוגו" style="height:110px;border:1px dashed #ccc;padding:12px"><div style="background:#F26B1D;border-radius:24px;padding:14px"><img src="../01-vector/app-icon.svg" alt="" style="height:90px"></div><p style="max-width:34ch">מרווח נקי = גובה הקסדה. אות-לוגו מומרת ל-paths (לא תלויה בפונט). אסור: מתיחה, צל, צבע לא ממותג.</p></div></section>
<section><h2>קול וטון</h2><table style="font-size:17px;border-collapse:collapse"><tr><th style="text-align:right;padding:6px 12px">✓ כן</th><th style="text-align:right;padding:6px 12px">✗ לא</th></tr><tr><td style="padding:6px 12px">"ההזמנה בדרך. ETA 08:40."</td><td style="padding:6px 12px">"יאללה! ההזמנה שלך עפה אליך 🚀"</td></tr><tr><td style="padding:6px 12px">"חסרה כתובת אתר."</td><td style="padding:6px 12px">"אופס! משהו השתבש :("</td></tr></table></section>
<section><h2>צבע</h2><div style="display:flex;gap:10px">''' + ''.join(f'<div style="width:120px"><div style="height:80px;border-radius:12px;background:{c};border:1px solid #ddd"></div><b>{n}</b><br><code>{c}</code></div>' for n,c in [('כתום אתר','#F26B1D'),('כתום עמוק','#D65A0E'),('דיו','#1A1A1A'),('לילה','#141009'),('אבק','#E9E2D9'),('ירוק אישור','#1F9D57')]) + '''</div></section></body></html>''')

# ---------- UX writing ----------
mc=[('ריק · סל','הסל ריק','עוד לא הוספת מוצרים. אפשר להתחיל מהקטלוג או לסרוק ברקוד.','לקטלוג'),
    ('שגיאה · תשלום','התשלום לא עבר','הכרטיס נדחה על ידי חברת האשראי. לא חויבת.','נסה כרטיס אחר'),
    ('אישור הרסני','למחוק את רשימת "קומה 3"?','14 פריטים יימחקו. אי אפשר לשחזר.','מחק רשימה'),
    ('אופליין','אין קליטה באתר','הסל נשמר במכשיר ויישלח כשהחיבור יחזור.','הבנתי'),
    ('מלאי נמוך','נשארו 6 גלילים','מומלץ להזמין עכשיו — אספקה הבאה ב-12.12.','הוסף לסל'),
    ('הצלחה','ההזמנה אושרה','הספק "חומרי בניין כהן" יספק מחר בין 07:00 ל-10:00.','עקוב'),
    ('הרשאה · מצלמה','צריך גישה למצלמה','כדי לסרוק ברקוד על המוצר. לא נשמרות תמונות.','אפשר גישה')]
w('13-ux-writing/microcopy.html', HEAD('מיקרו-קופי','body{padding:24px;width:1000px}table{border-collapse:collapse;width:100%;font-size:16px}td,th{border-bottom:1px solid #E9E2D9;padding:10px;text-align:right;vertical-align:top}') + '<body><h1 style="margin:0 0 6px">UX writing · מיקרו-קופי לבעלי מקצוע</h1><p class="muted">כללים: כותרת = מה קרה. גוף = מה זה אומר + מה הלאה. כפתור = פועל + מושא. בלי "אופס", בלי סימני קריאה, בלי אשמה.</p><table><tr><th>מצב</th><th>כותרת</th><th>גוף</th><th>כפתור</th></tr>'+''.join(f'<tr><td class="muted">{a}</td><td><b>{b}</b></td><td>{c}</td><td><span class="chip on">{d}</span></td></tr>' for a,b,c,d in mc)+'</table></body></html>')
open(os.path.join(S,'13-ux-writing/microcopy.json'),'w',encoding='utf-8').write(json.dumps([dict(state=a,title=b,body=c,cta=d) for a,b,c,d in mc],ensure_ascii=False,indent=1))

# ---------- research: personas + journey map ----------
w('14-research/personas.html', HEAD('פרסונות','body{padding:24px;width:1100px;display:grid;grid-template-columns:1fr 1fr;gap:20px}.p{padding:22px;display:grid;gap:10px}h3{margin:6px 0 0}') + '''<body>
<div class="card p"><div style="display:flex;gap:14px;align-items:center"><svg width="70" height="70" viewBox="0 0 70 70"><circle cx="35" cy="35" r="35" fill="#F26B1D"/><path d="M15 38a20 20 0 0 1 40 0z" fill="#fff"/><rect x="10" y="37" width="50" height="6" rx="3" fill="#fff"/></svg><div><h2 style="margin:0">יוסי, 47 · קבלן שלד</h2><span class="muted">3 אתרים במקביל · אנדרואיד · עובד בכפפות</span></div></div>
<h3>מטרות</h3><ul><li>חומר באתר לפני שהצוות מגיע (06:30)</li><li>לא לנהל 6 קבוצות וואטסאפ של ספקים</li></ul><h3>כאבים</h3><ul><li>טעויות כמות → משאית שנייה</li><li>אין קליטה בחניון תת-קרקעי</li></ul><h3>משמעות עיצובית</h3><ul><li>יעדי מגע ≥ 56px, קולי + ברקוד ראשיים</li><li>offline-first, אישור בלחיצה אחת</li></ul></div>
<div class="card p"><div style="display:flex;gap:14px;align-items:center"><svg width="70" height="70" viewBox="0 0 70 70"><circle cx="35" cy="35" r="35" fill="#1F9D57"/><rect x="18" y="20" width="34" height="30" rx="4" fill="#fff"/><path d="M18 30h34" stroke="#1F9D57" stroke-width="3"/></svg><div><h2 style="margin:0">רונית, 38 · מנהלת חנות ספק</h2><span class="muted">מחסן 2,000 מק״ט · דסקטופ + טאבלט</span></div></div>
<h3>מטרות</h3><ul><li>לאשר הזמנות מהר ולתזמן משלוחים</li><li>מלאי מדויק בלי ספירה ידנית</li></ul><h3>כאבים</h3><ul><li>הזמנות טלפוניות לא ברורות</li><li>החזרות בלי תיעוד</li></ul><h3>משמעות עיצובית</h3><ul><li>טבלאות צפופות, פעולות אצווה</li><li>מסך מלאי עם התראות סף</li></ul></div></body></html>''')
stages=['גילוי צורך','חיפוש מוצר','השוואה','הזמנה','אספקה','חשבונית']
emo=[2,1,0,1,-2,0]
w('14-research/journey-map.html', HEAD('journey','body{padding:24px;width:1200px}') + '<body><h1 style="margin:0 0 10px">מסע לקוח · יוסי מזמין חומרי שלד</h1><svg width="1150" height="420" viewBox="0 0 1150 420" font-family="Heebo" role="img" aria-label="מפת מסע 6 שלבים">' +
  ''.join(f'<rect x="{1150-(i+1)*190}" y="0" width="182" height="44" rx="10" fill="#1A1A1A"/><text x="{1150-(i+1)*190+91}" y="28" text-anchor="middle" fill="#fff" font-weight="700" font-size="17">{s}</text>' for i,s in enumerate(stages)) +
  '<line x1="0" x2="1150" y1="170" y2="170" stroke="#E9E2D9" stroke-width="2"/>' +
  '<polyline fill="none" stroke="#F26B1D" stroke-width="4" points="'+' '.join(f'{1150-(i+1)*190+91},{170-e*45}' for i,e in enumerate(emo))+'"/>' +
  ''.join(f'<circle cx="{1150-(i+1)*190+91}" cy="{170-e*45}" r="10" fill="{"#CE3A32" if e<0 else "#F26B1D"}"/>' for i,e in enumerate(emo)) +
  ''.join(f'<foreignObject x="{1150-(i+1)*190}" y="270" width="182" height="150"><div xmlns="http://www.w3.org/1999/xhtml" dir="rtl" style="font-size:14px;line-height:1.4;background:#FFF6EE;border-radius:10px;padding:8px;height:140px"><b>הזדמנות:</b> {t}</div></foreignObject>' for i,t in enumerate(['תזכורת לפי שלב בנייה','חיפוש קולי + ברקוד','השוואת מחיר למשטח','אישור בלחיצה, שוטף+30','ETA חי + צילום מסירה','חשבונית אוטומטית לפרויקט'])) +
  '<text x="1150" y="250" text-anchor="end" font-size="15" fill="#CE3A32" direction="rtl">שפל: אספקה מאחרת → צוות מחכה</text></svg></body></html>')
print('done g2')
