# "Instrument" — the pinnacle direction. Static hi-fi mockups (HTML) of four states.
import os, math
D='/tmp/claude-0/s/552415230352/scratchpad/pin'
FONT='@font-face{font-family:Heebo;src:url(/home/user/buildsmart/app_flutter/assets/fonts/Heebo.ttf);font-weight:100 900}'
HE=[['׳','ק','ר','א','ט','ו','ן','ם','פ'],['ש','ד','ג','כ','ע','י','ח','ל','ך','ף'],['ז','ס','ב','ה','נ','מ','צ','ת','ץ']]
ALT={'כ':'ך','מ':'ם','נ':'ן','פ':'ף','צ':'ץ','׳':'״'}
ic=lambda p,s=22,w=1.9:f'<svg viewBox="0 0 24 24" width="{s}" height="{s}" fill="none" stroke="currentColor" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round">{p}</svg>'
BK=ic('<g transform="matrix(-1 0 0 1 24 0)"><path d="M8.5 5.5h10a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-10L3 12z"/><path d="M14.5 10l-4 4M10.5 10l4 4"/></g>')
SEND=ic('<path d="M19 12H6M11 6.5L5.5 12 11 17.5"/>',26,2.4)
GLOBE=ic('<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17M12 3.5c2.6 2.4 2.6 14.6 0 17M12 3.5c-2.6 2.4-2.6 14.6 0 17"/>')
MIC=ic('<rect x="9" y="3.5" width="6" height="10.5" rx="3"/><path d="M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5v3"/>')
SCAN=ic('<path d="M4 8V5.5A1.5 1.5 0 0 1 5.5 4H8M16 4h2.5A1.5 1.5 0 0 1 20 5.5V8M20 16v2.5a1.5 1.5 0 0 1-1.5 1.5H16M8 20H5.5A1.5 1.5 0 0 1 4 18.5V16M7 12h10"/>')
GLOVE=ic('<path d="M8 11V5.8a1.3 1.3 0 0 1 2.6 0V10M10.6 10V4.8a1.3 1.3 0 0 1 2.6 0V10M13.2 10.3V5.8a1.3 1.3 0 0 1 2.6 0v5.4M15.8 11.2V8.6a1.3 1.3 0 0 1 2.6 0v5.6a6.8 6.8 0 0 1-6.8 6.8h-.6a5.6 5.6 0 0 1-4.8-2.7l-2.6-4.4a1.4 1.4 0 0 1 2.3-1.6L8 13.8"/>',19,1.7)
SUN=ic('<circle cx="12" cy="12" r="3.6"/><path d="M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6L7 7M17 17l1.4 1.4M5.6 18.4L7 17M17 7l1.4-1.4"/>',19,1.7)
HAND=ic('<rect x="8.5" y="3.5" width="11" height="17" rx="2.2"/><path d="M3.5 12h3M5 10.5L3.5 12 5 13.5"/>',19,1.7)

BASE='''
*{box-sizing:border-box;margin:0}
body{width:390px;height:844px;overflow:hidden;font-family:Heebo;-webkit-font-smoothing:antialiased;display:flex;flex-direction:column;background:var(--app);color:var(--ink)}
.light{--app:#F6F4F0;--ink:#16140F;--sub:#5E574C;--body:#E9E5DD;--body2:#DCD6CB;--cap:#FBFAF7;--cap2:#F1EEE8;--capfn:#D9D3C8;--capfn2:#CCC5B8;--edge:rgba(255,255,255,.95);--shadow:rgba(60,45,25,.28);--hair:rgba(40,30,15,.10);--glass:#20211C;--glass2:#2B2C26;--lcd:#F2EFE6;--lcdsub:#A7A08F;--act:#E8590C;--actInk:#FFFFFF;--act2:#C94A06;--accent:#E8590C}
.dark{--app:#0E0E0C;--ink:#F3F0E9;--sub:#ABA597;--body:#1B1B18;--body2:#141412;--cap:#34332E;--cap2:#2A2925;--capfn:#24231F;--capfn2:#1D1C19;--edge:rgba(255,255,255,.10);--shadow:rgba(0,0,0,.7);--hair:rgba(255,255,255,.06);--glass:#0A0A09;--glass2:#11110F;--lcd:#F6F1E4;--lcdsub:#8E887A;--act:#FF6A1A;--actInk:#140C05;--act2:#D9530A;--accent:#FF8A3D}
.app{flex:1;padding:58px 22px 0;display:flex;flex-direction:column;gap:14px}
.crumb{font:500 12px Heebo;color:var(--sub);letter-spacing:.2px}
.title{font:800 27px/1.1 Heebo;letter-spacing:-.6px}
.field{margin-top:4px;padding:14px 16px 12px;border-radius:16px;background:var(--cap);box-shadow:0 0 0 1px var(--hair),0 10px 30px -14px var(--shadow)}
.field .l{font:600 12px Heebo;color:var(--sub)}
.field .v{font:700 30px/1.15 Heebo;letter-spacing:-.5px;margin-top:2px;display:flex;align-items:center;gap:2px;justify-content:flex-start}
.caret{width:2.5px;height:30px;background:var(--accent);border-radius:2px}
/* the instrument body */
.kb{position:relative;padding:12px 7px 18px;background:
  repeating-linear-gradient(90deg,rgba(255,255,255,.025) 0 1px,transparent 1px 3px),
  linear-gradient(180deg,var(--body),var(--body2));
  box-shadow:0 -1px 0 var(--hair),inset 0 1px 0 var(--edge);border-radius:26px 26px 0 0}
.kb .mark{position:absolute;left:18px;top:9px;font:700 8.5px Heebo;letter-spacing:2.4px;color:var(--sub);opacity:.55}
.win{height:64px;border-radius:14px;margin:12px 4px 10px;background:linear-gradient(180deg,var(--glass2),var(--glass));
  box-shadow:inset 0 2px 6px rgba(0,0,0,.55),inset 0 0 0 1px rgba(0,0,0,.5),0 1px 0 var(--edge);position:relative;overflow:hidden;color:var(--lcd)}
.win::after{content:"";position:absolute;inset:0;background:linear-gradient(115deg,rgba(255,255,255,.08) 0 30%,transparent 30.5%);pointer-events:none}
.win .lab{position:absolute;right:14px;top:8px;font:600 10.5px Heebo;letter-spacing:.6px;color:var(--lcdsub)}
.win .val{position:absolute;right:14px;bottom:9px;font:600 26px/1 Heebo;font-variant-numeric:tabular-nums;letter-spacing:-.3px}
.win .val em{font-style:normal;color:var(--accent)}
.win .aux{position:absolute;left:14px;bottom:11px;font:500 13px Heebo;color:var(--lcdsub);font-variant-numeric:tabular-nums}
.chips{display:flex;gap:6px;padding:0 4px 9px;direction:rtl;overflow:hidden}
.chip{flex:none;height:40px;padding:0 14px;border-radius:20px;display:flex;align-items:center;gap:6px;font:600 14.5px Heebo;color:var(--ink);background:var(--cap2);box-shadow:0 0 0 1px var(--hair),0 1px 0 var(--edge) inset}
.chip.top{background:var(--cap);box-shadow:0 0 0 1.5px var(--accent),0 6px 14px -8px var(--shadow)}
.chip small{font:500 12px Heebo;color:var(--sub)}
.tools{display:flex;gap:5px;direction:rtl;padding:0 4px 10px;align-items:center}
.seg{flex:1;display:flex;background:var(--capfn2);border-radius:13px;padding:3px;box-shadow:inset 0 1px 3px rgba(0,0,0,.18)}
.seg span{flex:1 1 auto;padding:0 2px;height:36px;display:grid;place-items:center;font:600 13px Heebo;white-space:nowrap;color:var(--sub);border-radius:10px}
.seg span.on{background:var(--cap);color:var(--ink);box-shadow:0 1px 0 var(--edge) inset,0 3px 8px -3px var(--shadow)}
.tg{width:38px;height:42px;flex:none;border-radius:13px;display:grid;place-items:center;color:var(--sub);background:var(--capfn2);box-shadow:inset 0 1px 3px rgba(0,0,0,.18)}
.tg.on{color:var(--act);background:var(--cap)}
.keys{display:grid;gap:9px;padding:0 1px}
.row{display:flex;gap:6px;direction:ltr}
.k{flex:1 1 0;min-width:0;height:46px;border-radius:11px;position:relative;display:grid;place-items:center;color:var(--ink);font:500 23px Heebo;
  background:linear-gradient(180deg,var(--cap),var(--cap2));
  box-shadow:0 1px 0 var(--edge) inset,0 -1px 0 rgba(0,0,0,.06) inset,0 1.5px 0 rgba(0,0,0,.18),0 4px 8px -3px var(--shadow)}
.k.fn{background:linear-gradient(180deg,var(--capfn),var(--capfn2));font:600 15px Heebo;color:var(--ink)}
.k.op{font:400 27px Heebo;color:var(--ink)}
.k.num{font:400 24px Heebo;font-variant-numeric:tabular-nums}
.k .h{position:absolute;top:4px;left:6px;font:700 11px/1 Heebo;color:var(--sub)}
.k.act{background:linear-gradient(180deg,var(--act),var(--act2));color:var(--actInk);box-shadow:0 1px 0 rgba(255,255,255,.35) inset,0 1.5px 0 rgba(0,0,0,.25),0 8px 18px -6px var(--act)}
.k.sp{font:500 15px Heebo;color:var(--sub);letter-spacing:.3px}
.k.pressed{transform:translateY(1px) scale(.97);background:linear-gradient(180deg,var(--cap2),var(--capfn));box-shadow:0 1px 2px rgba(0,0,0,.2) inset}
.k.pressed::before{content:attr(data-c);position:absolute;bottom:40px;left:50%;transform:translateX(-50%);width:58px;height:70px;border-radius:16px 16px 12px 12px;padding-bottom:12px;z-index:3;display:grid;place-items:center;font:600 34px Heebo;color:var(--ink);background:var(--cap);box-shadow:0 0 0 1px var(--hair),0 14px 30px -8px var(--shadow)}
.w15{flex-grow:1.45}.w2{flex-grow:2}.w4{flex-grow:4.2}
.home{height:5px;width:134px;border-radius:3px;background:var(--ink);opacity:.85;margin:12px auto 0}
'''
def k(c,cls='',h=None,pressed=False):
    hh=f'<span class="h">{h}</span>' if h else ''
    dc=f' data-c="{c}"' if '<' not in c else ''
    return f'<div class="k {cls}{" pressed" if pressed else ""}"{dc}>{hh}{c}</div>'
def tools(active):
    segs=''.join(f'<span class="{"on" if n==active else ""}">{n}</span>' for n in ['אותיות','מידה','כמות','מחיר','טלפון'])
    return f'<div class="tools"><div class="seg">{segs}</div><div class="tg">{GLOVE}</div><div class="tg">{HAND}</div><div class="tg">{SUN}</div></div>'
def letters(pressed=None):
    r=['<div class="row">'+''.join(k(d,'num') for d in '1234567890')+'</div>']
    for i,row in enumerate(HE):
        cells=''.join(k(c,'',ALT.get(c),pressed==c) for c in row)
        if i==2: cells+=k(BK,'fn w15')
        r.append('<div class="row">'+cells+'</div>')
    r.append('<div class="row">'+k('?#+','fn w15')+k(GLOBE,'fn')+k(MIC,'fn')+k('עברית','sp w4')+k('.','')+k(SEND,'act w15')+'</div>')
    return '<div class="keys">'+''.join(r)+'</div>'
def page(name, theme, app, win, chips, active, keys):
    open(f'{D}/{name}.html','w').write(f'''<!doctype html><html lang="he" dir="rtl"><head><meta charset="utf-8"><style>{FONT}{BASE}</style></head>
<body class="{theme}"><div class="app">{app}</div><div class="kb"><div class="mark">BUILDSMART · FIELD INSTRUMENT</div>{win}<div class="chips">{chips}</div>{tools(active)}{keys}<div class="home"></div></div></body></html>''')

app=lambda crumb,title,lab,val: f'<div class="crumb">{crumb}</div><div class="title">{title}</div><div class="field"><div class="l">{lab}</div><div class="v">{val}<span class="caret"></span></div></div>'

# 1 · text, light — catalog completion
page('1-text-light','light',app('הזמנה לאתר · רמת גן 12','מה צריך לאתר?','חיפוש מוצר','מלט פו'),
 '<div class="win"><div class="lab">קטלוג · 3 התאמות</div><div class="aux">מלאי · 340 שקים</div><div class="val">מלט פורטלנד <em>25 ק״ג</em></div></div>',
 '<div class="chip top">מלט פורטלנד 25 ק״ג <small>₪32.90</small></div><div class="chip">מלט לבן <small>₪44.90</small></div><div class="chip">מלט מהיר</div>',
 'אותיות', letters(pressed='ו'))

# 2 · measure, light — a real ruler inside the window
ticks=''
for i in range(0,81):
    x=8+i*4.55
    h=18 if i%16==0 else 11 if i%8==0 else 7 if i%4==0 else 4
    ticks+=f'<line x1="{x:.1f}" y1="0" x2="{x:.1f}" y2="{h}" stroke="currentColor" stroke-width="{1.4 if i%16==0 else 1}"/>'
    if i%16==0: ticks+=f'<text x="{x+3:.1f}" y="17" font-size="9" fill="currentColor" font-family="Heebo">{i//16}"</text>'
ruler=f'<svg width="380" height="26" style="position:absolute;left:0;top:0;color:#A7A08F">{ticks}<rect x="8" y="0" width="{2*16*4.55:.1f}" height="3" fill="#E8590C"/></svg>'
mkeys='<div class="keys">'+''.join([
 '<div class="row">'+''.join(k(x,'fn') for x in ['½','¼','¾','⅛·','/','±'])+k('×','fn op')+'</div>',
 '<div class="row">'+k('"','fn')+k('מ״מ','fn')+k('ס״מ','fn')+k('מ׳','fn')+k(ic('<path d="M7 7h11l-3-3M17 17H6l3 3"/>'),'fn')+'</div>',
 '<div class="row">'+k('7','num')+k('8','num')+k('9','num')+k(BK,'fn')+'</div>',
 '<div class="row">'+k('4','num')+k('5','num')+k('6','num')+k('.','fn')+'</div>',
 '<div class="row">'+k('1','num')+k('2','num')+k('3','num')+k('0','num')+k(SEND,'act')+'</div>'])+'</div>'
mkeys=mkeys.replace('⅛·','1/8')
page('2-measure-light','light',app('קורת עץ · אורך חיתוך','מידה','מידה','<bdi dir="ltr">2"×4"</bdi>'),
 f'<div class="win">{ruler}<div class="aux"><bdi dir="ltr">2" × 4"</bdi></div><div class="val"><em>50.8 × 101.6</em> מ״מ</div></div>',
 '<div class="chip top"><bdi dir="ltr">2"×4"</bdi></div><div class="chip"><bdi dir="ltr">½"</bdi></div><div class="chip"><bdi dir="ltr">¾"</bdi></div><div class="chip">16 מ״מ</div><div class="chip">20 מ״מ</div>',
 'מידה', mkeys)

# 3 · qty, dark — odometer drums
def drum(d):
    return f'''<span style="display:inline-grid;grid-template-rows:1fr 1fr 1fr;height:56px;width:26px;overflow:hidden;position:relative;margin:0 1px;border-radius:6px;background:linear-gradient(180deg,#000 0,#1b1b18 22%,#26251f 50%,#1b1b18 78%,#000 100%);box-shadow:inset 0 0 0 1px rgba(255,255,255,.05)">
<b style="font:500 16px/18px Heebo;color:#5d594f;text-align:center">{(d-1)%10}</b><b style="font:700 26px/20px Heebo;color:#F6F1E4;text-align:center">{d}</b><b style="font:500 16px/18px Heebo;color:#5d594f;text-align:center">{(d+1)%10}</b></span>'''
od='<span style="position:absolute;left:14px;top:4px;direction:ltr">'+drum(6)+drum(0)+'</span>'
qkeys='<div class="keys">'+''.join([
 '<div class="row">'+k('<bdi dir="ltr">−10</bdi>','fn')+k('<bdi dir="ltr">−1</bdi>','fn')+k('<span style="font:700 28px Heebo;font-variant-numeric:tabular-nums">60</span>','w2')+k('<bdi dir="ltr">+1</bdi>','act')+k('<bdi dir="ltr">+10</bdi>','fn')+'</div>',
 '<div class="row">'+k('7','num')+k('8','num')+k('9','num')+k('×','fn op')+k(BK,'fn')+'</div>',
 '<div class="row">'+k('4','num')+k('5','num')+k('6','num')+k('+','fn op')+k('C','fn')+'</div>',
 '<div class="row">'+k('1','num')+k('2','num')+k('3','num')+k('0','num')+k(SEND,'act')+'</div>',
 '<div class="row">'+k('−','fn op')+k('÷','fn op')+k('.','fn')+k('=','fn op')+'</div>'])+'</div>'
page('3-qty-dark','dark',app('בלוק בטון 20 ס״מ · משטח = 60','כמה?','כמות','<bdi dir="ltr">12×5</bdi>'),
 f'<div class="win">{od}<div class="lab">כמות · יחידות</div><div class="val"><em>= 60</em> · משטח אחד</div></div>',
 '<div class="chip top"><bdi dir="ltr">+60</bdi> משטח</div><div class="chip"><bdi dir="ltr">+12</bdi></div><div class="chip"><bdi dir="ltr">+25</bdi></div><div class="chip"><bdi dir="ltr">×2</bdi></div>',
 'כמות', qkeys)

# 4 · text, dark — the same letters at night
page('4-text-dark','dark',app('הערה לספק','מה להגיד לנהג?','הערה','לפרוק בשער המזרחי'),
 '<div class="win"><div class="lab">הודעה · 18 תווים</div><div class="val">לפרוק בשער <em>המזרחי</em></div></div>',
 '<div class="chip top">המזרחי</div><div class="chip">לפני 07:00</div><div class="chip">להתקשר כשמגיעים</div>',
 'אותיות', letters(pressed='מ'))
print('ok')
