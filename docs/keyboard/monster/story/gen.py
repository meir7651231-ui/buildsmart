# "המטר המתקפל" — story-led keyboard. Every row is a leaf of a carpenter's folding rule.
D='/tmp/claude-0/s/552415230352/scratchpad/rule'
FONT='@font-face{font-family:Heebo;src:url(/home/user/buildsmart/app_flutter/assets/fonts/Heebo.ttf);font-weight:100 900}'
HE=[['׳','ק','ר','א','ט','ו','ן','ם','פ'],['ש','ד','ג','כ','ע','י','ח','ל','ך','ף'],['ז','ס','ב','ה','נ','מ','צ','ת','ץ']]
ALT={'כ':'ך','מ':'ם','נ':'ן','פ':'ף','צ':'ץ','׳':'״'}
ic=lambda p,s=24,w=2.4:f'<svg viewBox="0 0 24 24" width="{s}" height="{s}" fill="none" stroke="currentColor" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round">{p}</svg>'
BK=ic('<g transform="matrix(-1 0 0 1 24 0)"><path d="M8.5 5.5h10a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-10L3 12z"/><path d="M14.5 10l-4 4M10.5 10l4 4"/></g>')
SEND=ic('<path d="M19 12H6M11 6.5L5.5 12 11 17.5"/>',28,3)
GLOBE=ic('<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17M12 3.5c2.6 2.4 2.6 14.6 0 17M12 3.5c-2.6 2.4-2.6 14.6 0 17"/>',22,2)
MIC=ic('<rect x="9" y="3.5" width="6" height="10.5" rx="3"/><path d="M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5v3"/>',22,2)
SWAP=ic('<path d="M7 7h11l-3-3M17 17H6l3 3"/>',22,2.2)
GLOVE=ic('<path d="M8 11V5.8a1.3 1.3 0 0 1 2.6 0V10M10.6 10V4.8a1.3 1.3 0 0 1 2.6 0V10M13.2 10.3V5.8a1.3 1.3 0 0 1 2.6 0v5.4M15.8 11.2V8.6a1.3 1.3 0 0 1 2.6 0v5.6a6.8 6.8 0 0 1-6.8 6.8h-.6a5.6 5.6 0 0 1-4.8-2.7l-2.6-4.4a1.4 1.4 0 0 1 2.3-1.6L8 13.8"/>',19,1.8)
SUN=ic('<circle cx="12" cy="12" r="3.6"/><path d="M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6L7 7M17 17l1.4 1.4M5.6 18.4L7 17M17 7l1.4-1.4"/>',19,1.8)
HAND=ic('<rect x="8.5" y="3.5" width="11" height="17" rx="2.2"/><path d="M3.5 12h3M5 10.5L3.5 12 5 13.5"/>',19,1.8)

CSS='''
*{box-sizing:border-box;margin:0}
body{width:390px;height:844px;overflow:hidden;font-family:Heebo;-webkit-font-smoothing:antialiased;display:flex;flex-direction:column;background:var(--app);color:var(--appInk)}
.day{--app:#F5F2EA;--appInk:#16130D;--appSub:#6B6355;--card:#FFFFFF;
 --lac:#F6C81E;--lac2:#E9B80C;--print:#121008;--red:#C8201A;--redInk:#FFFFFF;--seam:#3A2E10;--brass1:#F3DFA0;--brass2:#A9822E;--glass:#FFF7D6;--tick:#121008}
.night{--app:#0B0A08;--appInk:#F3EEDF;--appSub:#A59D8C;--card:#191713;
 --lac:#17150F;--lac2:#100E0A;--print:#F6D33C;--red:#FF4A3D;--redInk:#140303;--seam:#000;--brass1:#7C6A3B;--brass2:#3A2F14;--glass:#1E1B12;--tick:#F6D33C}
.sun{--lac:#FFD400;--lac2:#FFD400;--print:#000;--seam:#000;--tick:#000}
.app{flex:1;padding:56px 22px 0;display:flex;flex-direction:column;gap:12px}
.crumb{font:500 12px Heebo;color:var(--appSub)}
.title{font:800 28px/1.08 Heebo;letter-spacing:-.6px}
.field{padding:13px 16px 11px;border-radius:14px;background:var(--card);box-shadow:0 0 0 1px rgba(0,0,0,.06),0 12px 28px -16px rgba(0,0,0,.35)}
.field .l{font:600 12px Heebo;color:var(--appSub)}
.field .v{font:700 30px/1.15 Heebo;letter-spacing:-.4px;margin-top:2px;display:flex;align-items:center;gap:2px}
.caret{width:3px;height:30px;background:var(--red);border-radius:2px}
/* the rule */
.rule{padding:8px 0 16px;background:linear-gradient(180deg,#2a2112,#1a140a);position:relative}
.night .rule{background:#050403}
.leaf{position:relative;margin:0 6px 5px;border-radius:5px;padding:7px 14px 6px;
 background:linear-gradient(180deg,rgba(255,255,255,.28),rgba(255,255,255,0) 18%,rgba(0,0,0,0) 82%,rgba(0,0,0,.16)),linear-gradient(90deg,var(--lac2),var(--lac) 12%,var(--lac) 88%,var(--lac2));
 box-shadow:0 1px 0 rgba(255,255,255,.35) inset,0 -1px 0 rgba(0,0,0,.25) inset,0 2px 0 var(--seam),0 3px 6px rgba(0,0,0,.45)}
.night .leaf{box-shadow:0 1px 0 rgba(255,255,255,.06) inset,0 2px 0 #000,0 3px 6px rgba(0,0,0,.6)}
.leaf::before,.leaf::after{content:"";position:absolute;top:50%;width:9px;height:9px;margin-top:-4.5px;border-radius:50%;
 background:radial-gradient(circle at 35% 30%,var(--brass1),var(--brass2) 70%);box-shadow:0 0 0 1px rgba(0,0,0,.45),0 1px 1px rgba(0,0,0,.5)}
.leaf::before{left:3px}.leaf::after{right:3px}
.sun .leaf::before,.sun .leaf::after{background:#000}
.ticks{position:absolute;left:14px;right:14px;top:0;height:7px;background:
 repeating-linear-gradient(90deg,var(--tick) 0 1px,transparent 1px 3.6px);opacity:.55;-webkit-mask:linear-gradient(#000,#000)}
.ticks.cm{height:9px;background:repeating-linear-gradient(90deg,var(--tick) 0 1.4px,transparent 1.4px 36px),repeating-linear-gradient(90deg,var(--tick) 0 1px,transparent 1px 3.6px);opacity:.6}
.row{display:flex;direction:ltr;position:relative}
.k{flex:1 1 0;min-width:0;height:46px;display:grid;place-items:center;position:relative;color:var(--print);font:800 24px Heebo;letter-spacing:-.3px}
.k + .k::before{content:"";position:absolute;left:0;top:9px;bottom:9px;width:1.5px;background:var(--tick);opacity:.32}
.k .h{position:absolute;top:3px;left:5px;font:800 11px/1 Heebo;color:var(--red)}
.k.num{font:900 25px Heebo;font-variant-numeric:tabular-nums}
.k.dec{color:var(--red)}
.k.fn{font:800 15px Heebo}
.k.op{font:500 28px Heebo}
.k.act{color:var(--redInk);z-index:1}
.k.act > *{position:relative;z-index:1}
.k.act::after{content:"";position:absolute;inset:4px 3px;border-radius:9px;background:linear-gradient(180deg,var(--red),color-mix(in srgb,var(--red) 80%,#000));box-shadow:0 2px 0 rgba(0,0,0,.35),0 1px 0 rgba(255,255,255,.35) inset}
.k.pressed{color:var(--lac)}
.k.pressed::after{content:"";position:absolute;inset:5px 3px;border-radius:8px;background:var(--print)}
.k.pressed > span.c{position:relative;z-index:1}
.k.pressed .pop{position:absolute;bottom:46px;left:50%;transform:translateX(-50%);width:60px;height:72px;border-radius:10px 10px 6px 6px;z-index:5;
 background:linear-gradient(180deg,var(--lac),var(--lac2));color:var(--print);font:900 36px Heebo;display:grid;place-items:center;box-shadow:0 0 0 1.5px var(--seam),0 14px 26px -6px rgba(0,0,0,.6)}
.w15{flex-grow:1.45}.w2{flex-grow:2}.w4{flex-grow:4.2}
.sp{font:700 15px Heebo;letter-spacing:.5px}
/* reading window = the brass hinge plate */
.plate{margin:2px 6px 6px;height:60px;border-radius:8px;position:relative;overflow:hidden;
 background:linear-gradient(180deg,var(--brass1),var(--brass2));box-shadow:0 1px 0 rgba(255,255,255,.5) inset,0 2px 0 #000,0 4px 8px rgba(0,0,0,.5)}
.night .plate{background:linear-gradient(180deg,#2a2412,#15120a)}
.plate .glass{position:absolute;inset:6px 8px;border-radius:5px;background:var(--glass);box-shadow:inset 0 2px 5px rgba(0,0,0,.35)}
.plate .lab{position:absolute;right:16px;top:9px;font:800 10px Heebo;letter-spacing:1.5px;color:var(--appSub)}
.night .plate .lab{color:#8f8670}
.plate .val{position:absolute;right:16px;bottom:10px;font:800 24px/1 Heebo;color:#17130b;font-variant-numeric:tabular-nums}
.night .plate .val{color:#F6D33C}
.plate .val em{font-style:normal;color:var(--red)}
.plate .aux{position:absolute;left:16px;bottom:12px;font:700 13px Heebo;color:#6b5f3d}
.night .plate .aux{color:#8f8670}
.plate .needle{position:absolute;top:6px;bottom:6px;width:2px;background:var(--red);box-shadow:0 0 6px var(--red)}
.chips{display:flex;gap:6px;padding:0 8px 7px;direction:rtl;overflow:hidden}
.chip{flex:none;height:40px;padding:0 14px;border-radius:7px;display:flex;align-items:center;gap:7px;font:800 14.5px Heebo;color:var(--print);
 background:linear-gradient(180deg,var(--lac),var(--lac2));box-shadow:0 2px 0 var(--seam)}
.chip small{font:600 12px Heebo;opacity:.75}
.chip.top{color:var(--redInk);background:var(--red)}
.modes{display:flex;gap:3px;padding:0 8px 7px;direction:rtl;align-items:center}
.mode{flex:1 1 auto;padding:0 3px;height:40px;display:grid;place-items:center;font:800 13px Heebo;color:#d8c78f;border-radius:6px;white-space:nowrap}
.night .mode{color:#8f8670}
.mode.on{background:linear-gradient(180deg,var(--lac),var(--lac2));color:var(--print);box-shadow:0 2px 0 var(--seam)}
.tg{flex:none;width:36px;height:40px;display:grid;place-items:center;color:#d8c78f;border-radius:6px;box-shadow:0 0 0 1px rgba(216,199,143,.35) inset}
.tg.on{background:var(--red);color:#fff;box-shadow:none}
.home{height:5px;width:134px;border-radius:3px;background:#d8c78f;opacity:.7;margin:10px auto 0}
/* scale leaf for measure */
.scale{position:relative;height:58px;margin:0 6px 5px;border-radius:5px;background:linear-gradient(90deg,var(--lac2),var(--lac) 10%,var(--lac) 90%,var(--lac2));box-shadow:0 2px 0 var(--seam),0 3px 6px rgba(0,0,0,.45);overflow:hidden}
.glove .k{height:60px;font-size:28px}.glove .k.num{font-size:29px}.glove .leaf{padding:8px 12px 7px}
'''
def k(c,cls='',h=None,pressed=False):
    hh=f'<span class="h">{h}</span>' if h else ''
    pop=f'<span class="pop">{c}</span>' if pressed else ''
    return f'<div class="k {cls}{" pressed" if pressed else ""}">{hh}<span class="c">{c}</span>{pop}</div>'
def leaf(cells,ticks='ticks'):
    return f'<div class="leaf"><div class="{ticks}"></div><div class="row">{cells}</div></div>'
def modes(active,glove=False,sun=False,hand=False):
    m=''.join(f'<div class="mode{" on" if n==active else ""}">{n}</div>' for n in ['אותיות','מידה','כמות','מחיר','טלפון'])
    return f'<div class="modes">{m}<div class="tg{" on" if glove else ""}">{GLOVE}</div><div class="tg{" on" if hand else ""}">{HAND}</div><div class="tg{" on" if sun else ""}">{SUN}</div></div>'
def letters(pressed=None):
    digits=''.join(k(d,'num'+(' dec' if d=='0' else '')) for d in '1234567890')
    out=leaf(digits,'ticks cm')
    for i,row in enumerate(HE):
        cells=''.join(k(c,'',ALT.get(c),pressed==c) for c in row)
        if i==2: cells+=k(BK,'fn w15')
        out+=leaf(cells)
    out+=leaf(k('?#+','fn w15')+k(GLOBE,'fn')+k(MIC,'fn')+k('עברית','sp w4')+k('.','num')+k(SEND,'act w15'))
    return out
def page(name, theme, app, plate, chips, mode_bar, body):
    open(f'{D}/{name}.html','w').write(f'''<!doctype html><html lang="he" dir="rtl"><head><meta charset="utf-8"><style>{FONT}{CSS}</style></head>
<body class="{theme}"><div class="app">{app}</div><div class="rule">{plate}<div class="chips">{chips}</div>{mode_bar}{body}<div class="home"></div></div></body></html>''')
app=lambda crumb,title,lab,val: f'<div class="crumb">{crumb}</div><div class="title">{title}</div><div class="field"><div class="l">{lab}</div><div class="v">{val}<span class="caret"></span></div></div>'
def plate(lab,val,aux='',needle=None):
    n=f'<div class="needle" style="left:{needle}px"></div>' if needle else ''
    return f'<div class="plate"><div class="glass"></div>{n}<div class="lab">{lab}</div><div class="aux">{aux}</div><div class="val">{val}</div></div>'

# 1 · text day
page('1-text-day','day',app('הזמנה לאתר · רמת גן 12','מה צריך לאתר?','חיפוש מוצר','מלט פו'),
 plate('קטלוג · 3 התאמות','מלט פורטלנד <em>25 ק״ג</em>','במלאי · 340'),
 '<div class="chip top">מלט פורטלנד 25 ק״ג <small>₪32.90</small></div><div class="chip">מלט לבן <small>₪44.90</small></div><div class="chip">מלט מהיר</div>',
 modes('אותיות'), letters('ו'))

# 2 · measure day — the leaf IS the rule (double scale, red needle at the value)
def scale_svg():
    s='<svg width="378" height="58" style="position:absolute;inset:0" font-family="Heebo">'
    for i in range(0,361):  # mm along top, 1mm = 1px, 0..360mm
        x=9+i
        h=14 if i%10==0 else 9 if i%5==0 else 5
        col='#C8201A' if (i%100==0) else '#121008'
        if i%2==0 or i%5==0: s+=f'<line x1="{x}" y1="0" x2="{x}" y2="{h}" stroke="{col}" stroke-width="{1.3 if i%10==0 else .8}"/>'
        if i%20==0 and i>0: s+=f'<text x="{x}" y="25" font-size="9" font-weight="800" text-anchor="middle" fill="{col}">{i//10}</text>'
    for j in range(0,15):  # inches along bottom
        x=9+j*25.4
        s+=f'<line x1="{x:.1f}" y1="58" x2="{x:.1f}" y2="42" stroke="#121008" stroke-width="1.3"/>'
        for f,h in ((.5,9),(.25,6),(.75,6)):
            xx=x+f*25.4
            if xx<370: s+=f'<line x1="{xx:.1f}" y1="58" x2="{xx:.1f}" y2="{58-h}" stroke="#121008" stroke-width=".8"/>'
        if j>0: s+=f'<text x="{x:.1f}" y="39" font-size="9" font-weight="800" text-anchor="middle" fill="#121008">{j}"</text>'
    s+=f'<rect x="{9+101.6-1}" y="0" width="2.4" height="58" fill="#C8201A"/><rect x="{9+50.8-1}" y="0" width="1.6" height="58" fill="#C8201A" opacity=".55"/>'
    s+='</svg>'
    return s
mbody=(f'<div class="scale">{scale_svg()}</div>'+
 leaf(''.join(k(x,'fn') for x in ['½','¼','¾','1/8','3/8','5/8','/'])+k('±','fn op')+k('×','fn op'))+
 leaf(k('"','fn')+k('מ״מ','fn')+k('ס״מ','fn')+k('מ׳','fn')+k(SWAP,'fn'))+
 leaf(k('7','num')+k('8','num')+k('9','num')+k(BK,'fn'))+
 leaf(k('4','num')+k('5','num')+k('6','num')+k('.','num'))+
 leaf(k('1','num')+k('2','num')+k('3','num')+k('0','num dec')+k(SEND,'act')))
page('2-measure-day','day',app('קורת עץ · אורך חיתוך','מידה','מידה','<bdi dir="ltr">2"×4"</bdi>'),
 plate('מידה · מ״מ',f'<em><bdi dir="ltr">50.8 × 101.6</bdi></em> מ״מ','<bdi dir="ltr">2" × 4"</bdi>'),
 '<div class="chip top"><bdi dir="ltr">2"×4"</bdi></div><div class="chip"><bdi dir="ltr">½"</bdi></div><div class="chip"><bdi dir="ltr">¾"</bdi></div><div class="chip">16 מ״מ</div><div class="chip">20 מ״מ</div>',
 modes('מידה'), mbody)

# 3 · qty night — leaves as a counter
qbody=(leaf(k('<bdi dir="ltr">−10</bdi>','fn')+k('<bdi dir="ltr">−1</bdi>','fn')+k('<span style="font:900 30px Heebo">60</span>','w2')+k('<bdi dir="ltr">+1</bdi>','act')+k('<bdi dir="ltr">+10</bdi>','fn'),'ticks cm')+
 leaf(k('7','num')+k('8','num')+k('9','num')+k('×','fn op')+k(BK,'fn'))+
 leaf(k('4','num')+k('5','num')+k('6','num')+k('+','fn op')+k('C','fn'))+
 leaf(k('1','num')+k('2','num')+k('3','num')+k('0','num dec')+k(SEND,'act'))+
 leaf(k('−','fn op')+k('÷','fn op')+k('.','num')+k('=','fn op')))
page('3-qty-night','night',app('בלוק בטון 20 ס״מ · משטח = 60','כמה?','כמות','<bdi dir="ltr">12×5</bdi>'),
 plate('כמות · יחידות','<em>= 60</em> · משטח אחד','<bdi dir="ltr">12 × 5</bdi>'),
 '<div class="chip top"><bdi dir="ltr">+60</bdi> משטח</div><div class="chip"><bdi dir="ltr">+12</bdi></div><div class="chip"><bdi dir="ltr">+25</bdi></div><div class="chip"><bdi dir="ltr">×2</bdi></div>',
 modes('כמות'), qbody)

# 4 · text night
page('4-text-night','night',app('הערה לספק','מה להגיד לנהג?','הערה','לפרוק בשער המזרחי'),
 plate('הודעה · 18 תווים','לפרוק בשער <em>המזרחי</em>'),
 '<div class="chip top">המזרחי</div><div class="chip">לפני 07:00</div><div class="chip">להתקשר כשמגיעים</div>',
 modes('אותיות'), letters('מ'))

# 5 · glove + sun, day — the loudest legibility
page('5-glove-sun','day sun glove',app('הזמנה לאתר · רמת גן 12','מה צריך לאתר?','חיפוש מוצר','בלוק'),
 plate('קטלוג · 4 התאמות','בלוק בטון <em>20 ס״מ</em>','₪4.20'),
 '<div class="chip top">בלוק בטון 20 ס״מ</div><div class="chip">בלוק איטונג</div>',
 modes('אותיות',glove=True,sun=True), letters())
print('ok')
