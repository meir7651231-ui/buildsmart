# Material + craft upgrade of the live prototype ("edge" pass). Every replacement is asserted.
import sys,urllib.parse
p=sys.argv[1];s=open(p).read()
def R(a,b,cnt=1):
    global s
    assert s.count(a)>=1, 'MISSING: '+a[:80]
    s=s.replace(a,b) if cnt==0 else s.replace(a,b,cnt)

def uri(svg): return "url(\"data:image/svg+xml,"+urllib.parse.quote(svg)+"\")"
PAPER=uri("<svg xmlns='http://www.w3.org/2000/svg' width='260' height='260'><filter id='a'><feTurbulence type='fractalNoise' baseFrequency='.78' numOctaves='3' seed='2' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 .36  0 0 0 0 .29  0 0 0 0 .19  0 0 0 .085 0'/></filter><filter id='b'><feTurbulence type='fractalNoise' baseFrequency='.012 .42' numOctaves='2' seed='5' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 .4  0 0 0 0 .33  0 0 0 0 .22  0 0 0 .07 -.012'/></filter><rect width='100%' height='100%' filter='url(#a)'/><rect width='100%' height='100%' filter='url(#b)'/></svg>")
BOARD=uri("<svg xmlns='http://www.w3.org/2000/svg' width='200' height='200'><filter id='a'><feTurbulence type='fractalNoise' baseFrequency='1.15' numOctaves='2' seed='8' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 .12  0 0 0 0 .08  0 0 0 0 .04  0 0 0 .55 -.1'/></filter><filter id='b'><feTurbulence type='fractalNoise' baseFrequency='.008 .09' numOctaves='3' seed='3' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 .5  0 0 0 0 .38  0 0 0 0 .25  0 0 0 .22 0'/></filter><rect width='100%' height='100%' filter='url(#b)'/><rect width='100%' height='100%' filter='url(#a)'/></svg>")

# ---------- CSS ----------
R("#phone{width:390px;height:844px;position:relative;overflow:hidden;border-radius:46px;background:var(--desk);",
  "#phone{width:390px;height:844px;position:relative;overflow:hidden;border-radius:46px;background:"+BOARD+",radial-gradient(120% 80% at 50% 0%,#7a5c40,#4a3524 70%,#3a2a1c);")
R("#sheet{position:absolute;top:54px;left:12px;right:12px;bottom:0;background:var(--paper);border-radius:10px 10px 0 0;display:flex;flex-direction:column;overflow:hidden}",
  "#stack{position:absolute;top:58px;left:14px;right:14px;bottom:-6px;transform-origin:50% 34%}\n"
  "#sheet{position:absolute;inset:0;background:"+PAPER+",linear-gradient(180deg,#faf6ec,#f5efe2 60%,#f1e9da);background-color:var(--paper);border-radius:4px 4px 0 0;display:flex;flex-direction:column;overflow:hidden;box-shadow:0 1px 0 rgba(255,255,255,.6) inset,0 2px 3px rgba(40,25,10,.25),0 18px 30px -12px rgba(30,18,6,.55)}\n"
  ".copy{position:absolute;inset:0;border-radius:4px 4px 0 0;overflow:hidden;box-shadow:0 2px 4px rgba(40,25,10,.3)}\n"
  "#copyY{background:"+PAPER+",#f1e4a0;transform:translate(-4px,4px) rotate(-.45deg)}\n"
  "#copyP{background:"+PAPER+",#eccdcf;transform:translate(-8px,8px) rotate(-.9deg)}\n"
  ".copy .cl{position:absolute;inset:0;display:flex;flex-direction:column;filter:grayscale(1) sepia(1) hue-rotate(185deg) saturate(2.2) brightness(.95) opacity(.62);pointer-events:none}\n"
  ".copy .tag{position:absolute;top:170px;background:rgba(255,255,255,.55);border:3px solid #1c1813;border-radius:10px;padding:8px 12px;font-size:32px;font-weight:900;white-space:nowrap;text-align:center;line-height:1.05}\n"
  ".copy .tag small{display:block;font-size:20px;font-weight:800}\n"
  "#clip{position:absolute;top:-24px;left:50%;width:176px;height:54px;margin-left:-88px;z-index:6;pointer-events:none;filter:drop-shadow(0 4px 3px rgba(0,0,0,.45))}\n"
  ".recvMode #clip{display:none}.recvMode .hd{padding-top:16px;min-height:84px}\n"
  ".marks{position:absolute;left:12px;bottom:4px;height:48px;width:160px;pointer-events:none}\n"
  ".mk{position:absolute;bottom:0;width:52px;height:52px;mix-blend-mode:multiply;opacity:.9}\n"
  ".syncrow{display:flex;justify-content:flex-start;margin-top:10px}\n"
  ".sgv{display:block;width:100%;height:38px;margin-top:2px}\n"
  ".copies{display:flex;gap:6px;margin-top:8px}.copies span{flex:1;min-height:36px;border-radius:6px;display:flex;align-items:center;justify-content:center;font-size:13px;font-weight:900;box-shadow:0 1px 2px rgba(40,25,10,.3);transform:rotate(-1deg)}\n"
  ".cp.w{background:#fbf8f0}.cp.y{background:#f1e4a0}.cp.p{background:#eccdcf}\n"
  ".carbon{filter:url(#carbon)}")
R(".hd{padding:16px 20px 11px;display:flex;justify-content:space-between;align-items:flex-start;border-bottom:2.5px solid var(--ink);flex:none}",
  ".hd{position:relative;padding:34px 20px 11px;min-height:100px;display:flex;justify-content:space-between;align-items:flex-start;border-bottom:2.5px solid var(--ink);flex:none}")
R(".hd h1{font-size:27px;font-weight:900;letter-spacing:-.4px;",".hd h1{font-size:28px;font-weight:900;letter-spacing:-.7px;")
R("#stamp{position:absolute;left:50%;top:44%;width:190px;height:190px;margin:-95px 0 0 -95px;border-radius:50%;border:7px solid var(--brandInk);color:var(--brandInk);display:none;flex-direction:column;align-items:center;justify-content:center;font-weight:900;z-index:20;box-shadow:inset 0 0 0 4px var(--paper),inset 0 0 0 8px var(--brandInk);background:rgba(247,242,231,.0);pointer-events:none}",
  "#stamp{position:absolute;left:50%;top:44%;width:200px;height:200px;margin:-100px 0 0 -100px;display:none;z-index:20;pointer-events:none;mix-blend-mode:multiply}\n#stamp .shadow{position:absolute;inset:8%;border-radius:50%;box-shadow:0 24px 40px rgba(0,0,0,.35);opacity:0}")
R(".pad svg{position:absolute;inset:0;width:100%;height:100%}",".pad svg{position:absolute;inset:0;width:100%;height:100%}\n.pad{background:"+PAPER+",#fffaf0}")
R(".dock{padding:12px 20px 28px;border-top:2.5px solid var(--ink);background:var(--paper);flex:none}",
  ".dock{padding:12px 20px 34px;border-top:2.5px solid var(--ink);background:"+PAPER+",#f3ecdf;flex:none}")

# ---------- markup ----------
DEFS='''<svg width="0" height="0" style="position:absolute" aria-hidden="true"><defs>
<filter id="rub0" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".85" numOctaves="2" seed="3" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -3.2 2.25" result="m"/><feComposite in="SourceGraphic" in2="m" operator="in" result="c"/><feTurbulence type="fractalNoise" baseFrequency=".04" numOctaves="2" seed="9" result="w"/><feDisplacementMap in="c" in2="w" scale="3"/></filter>
<filter id="rub1" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".9" numOctaves="2" seed="11" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -3.4 2.3" result="m"/><feComposite in="SourceGraphic" in2="m" operator="in" result="c"/><feTurbulence type="fractalNoise" baseFrequency=".05" numOctaves="2" seed="4" result="w"/><feDisplacementMap in="c" in2="w" scale="2.6"/></filter>
<filter id="rub2" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".8" numOctaves="2" seed="21" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -3 2.2" result="m"/><feComposite in="SourceGraphic" in2="m" operator="in" result="c"/><feTurbulence type="fractalNoise" baseFrequency=".045" numOctaves="2" seed="17" result="w"/><feDisplacementMap in="c" in2="w" scale="3.2"/></filter>
<filter id="carbon" x="-2%" y="-10%" width="104%" height="120%"><feTurbulence type="fractalNoise" baseFrequency="1.3" numOctaves="1" seed="6" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale=".9" result="d"/><feGaussianBlur in="d" stdDeviation=".22"/></filter>
<filter id="pencil" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".035" numOctaves="2" seed="4" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="2.6"/></filter>
<pattern id="hatch" width="5" height="5" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><line x1="0" y1="0" x2="0" y2="5" stroke="#cdbfa6" stroke-width="1.6"/></pattern>
<linearGradient id="steel" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f2f2ef"/><stop offset=".35" stop-color="#b9bcbf"/><stop offset=".55" stop-color="#8d9194"/><stop offset=".8" stop-color="#c9cccd"/><stop offset="1" stop-color="#6f7376"/></linearGradient>
<linearGradient id="steel2" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#7d8184"/><stop offset=".5" stop-color="#e6e7e5"/><stop offset="1" stop-color="#7d8184"/></linearGradient>
</defs></svg>'''
CLIP='''<svg id="clip" viewBox="0 0 176 54" aria-hidden="true"><path d="M8 20 Q8 12 16 12 H160 Q168 12 168 20 V38 Q168 46 160 46 H16 Q8 46 8 38Z" fill="url(#steel)" stroke="#55595c" stroke-width="1"/><path d="M14 40 H162" stroke="rgba(255,255,255,.55)" stroke-width="1"/><circle cx="26" cy="29" r="4.2" fill="url(#steel2)" stroke="#55595c"/><circle cx="150" cy="29" r="4.2" fill="url(#steel2)" stroke="#55595c"/><path d="M58 12 Q58 2 70 2 H106 Q118 2 118 12" fill="none" stroke="url(#steel2)" stroke-width="6" stroke-linecap="round"/><path d="M58 12 Q58 2 70 2 H106 Q118 2 118 12" fill="none" stroke="#55595c" stroke-width="1" opacity=".6"/><rect x="62" y="20" width="52" height="16" rx="3" fill="#3a3d40" opacity=".18"/></svg>'''
R('<div id="sheet"></div>','<div id="stack"><div class="copy" id="copyP"></div><div class="copy" id="copyY"></div><div id="sheet"></div>'+CLIP+'</div>')
R('<div id="stamp"><b id="stampT">נשלחה</b><i id="stampS" class="num">06:43</i></div>','<div id="stamp"><div class="shadow"></div><div id="stampArt" style="position:absolute;inset:0"></div></div>')
R('<body><button id="restart"','<body>'+DEFS+'<button id="restart"')

# ---------- JS: stamps ----------
R("let onTick=null;let PEN=0;","""let onTick=null;let PEN=0;let SID=0;
const RINGS={sent:'אבי לוי · קבלן · מגדל הרצליה · תעודה 24-0871 ·',quote:'ח.ש. חומרי בניין · הצעת מחיר · ח.פ. 51-4471239 ·',ok:'אבי לוי · אישור תשלום · שוטף +30 · 24-0871 ·',signed:'יוסי כהן · קבלה באתר · קומה 4 · 24-0871 ·'};
function stampSVG(word,sub,color,ring,seed){const id='rp'+(++SID);return `<svg viewBox="0 0 200 200" width="100%" height="100%"><defs><path id="${id}" d="M100,100 m0,-74 a74,74 0 1,1 -0.1,0"/></defs><g filter="url(#rub${seed%3})" style="color:${color}"><circle cx="100" cy="100" r="93" fill="none" stroke="currentColor" stroke-width="7"/><circle cx="100" cy="100" r="84" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="100" cy="100" r="60" fill="none" stroke="currentColor" stroke-width="3"/><text font-family="Heebo" font-weight="800" font-size="14.5" fill="currentColor" letter-spacing=".6"><textPath href="#${id}" startOffset="0">${ring}</textPath></text><text x="100" y="102" text-anchor="middle" font-family="Heebo" font-weight="900" font-size="${word.length>4?31:36}" fill="currentColor">${word}</text><text x="100" y="128" text-anchor="middle" font-family="Mono" font-size="15" fill="currentColor" style="direction:ltr;unicode-bidi:isolate">${sub}</text><path d="M58 112 H142" stroke="currentColor" stroke-width="2"/></g></svg>`}
const MROT=[-12,9,-5,12];""")
R("const S={screen:'draft',","const S={marks:[],sigs:{},copiesSent:false,screen:'draft',")
R("function hd(state,color,right=''){return `<div class=\"hd\"><div><h1>תעודת משלוח</h1><div class=\"state\" style=\"color:${color||'var(--muted)'}\"><span class=\"dot\"></span><span id=\"stateT\">${state}</span></div></div><div class=\"idb\"><span class=\"no\">№ <span id=\"noT\">${S.no||'—'}</span></span><span id=\"badge\">${right}</span></div></div>`}",
  "function hd(state,color){return `<div class=\"hd\"><div><h1>תעודת משלוח</h1><div class=\"state\" style=\"color:${color||'var(--muted)'}\"><span class=\"dot\"></span><span id=\"stateT\">${state}</span></div></div><div class=\"idb\"><span class=\"no\">№ <span id=\"noT\">${S.no||'—'}</span></span></div><div class=\"marks\" id=\"marks\" aria-label=\"חותמות: ${S.marks.map(m=>m.w).join(', ')}\">${S.marks.map((m,i)=>`<div class=\"mk\" style=\"left:${i*38}px;transform:rotate(${MROT[i%4]}deg)\">${m.html}</div>`).join('')}</div></div>`}")
R("hd(all?'הספק מילא · מחכה לאישור שלך':'הספק ממלא מחירים…','var(--brandInk)',`<span class=\"seal sup\">הצעה</span>`)","hd(all?'הספק מילא · מחכה לאישור שלך':'הספק ממלא מחירים…','var(--brandInk)')")
R("return hd('בדרך לאתר','var(--brandInk)',`<span class=\"seal\" style=\"color:var(--ok)\">אושרה ${money(1690)}</span>`)","return hd('בדרך לאתר','var(--brandInk)')")
R("return hd(gap?'נחתמה · חוסר בטיפול':'נחתמה · הכל הגיע',gap?'var(--warn)':'var(--ok)',`<span class=\"sync ${S.online?'ok':''}\" id=\"sync\">${S.online?'✓ סונכרן':'⟳ '+S.pending+' ממתינות לקליטה'}</span>`)+`<div class=\"body\">",
  "return hd(gap?'נחתמה · חוסר בטיפול':'נחתמה · הכל הגיע',gap?'var(--warn)':'var(--ok)')+`<div class=\"body\"><div class=\"syncrow\"><span class=\"sync ${S.online?'ok':''}\" id=\"sync\">${S.online?'✓ סונכרן · נשמר בפרויקט':'⟳ '+S.pending+' ממתינות לקליטה'}</span></div>")
# supplier values in carbon
R('<span class="sup ink" data-ink="${l.id}">','<span class="sup ink carbon" data-ink="${l.id}">')
R('<small class="sup num" style="text-align:right">','<small class="sup num carbon" style="text-align:right">')

# stampMoment rewrite
a=s.index("async function stampMoment(");b=s.index("// ---------- hold to send ----------")
s=s[:a]+"""async function stampMoment(word,sub,color,ringKey){const st=$('#stamp'),art=$('#stampArt'),sh=st.querySelector('.shadow');const seed=S.marks.length;
 const html=stampSVG(word,sub,color,RINGS[ringKey]||'',seed);art.innerHTML=html;st.style.display='block';
 const rot=MROT[seed%4];
 if(RM){S.marks.push({w:word,html:stampSVG(word,sub,color,RINGS[ringKey]||'',seed)});render();st.style.display='none';return}
 // lift: big, soft, shadow far → press: squash, ink lands → hold → fly to its slot in the header
 await tween(300,e=>{const s=2.1-1.1*e;st.style.transform=`scale(${s}) rotate(${rot-8*(1-e)}deg)`;st.style.opacity=Math.min(1,e*1.8);sh.style.opacity=.9*(1-e);art.style.opacity=.55+.45*e},'io');
 snd('stamp');await tween(110,e=>{st.style.transform=`scale(${1-.06*Math.sin(e*Math.PI)},${1-.035*Math.sin(e*Math.PI)}) rotate(${rot}deg)`},'l');
 await W(620);
 const mk=$('#marks');const ph=$('#phone').getBoundingClientRect(),k=ph.width/390;const mr=mk.getBoundingClientRect(),sr=st.getBoundingClientRect();
 const tx=(mr.left+seed*38*k+26*k),ty=(mr.bottom-26*k);
 const dx=(tx-(sr.left+sr.width/2))/k,dy=(ty-(sr.top+sr.height/2))/k,fs=52/200;
 await tween(460,e=>{st.style.transform=`translate(${dx*e}px,${dy*e}px) scale(${1-(1-fs)*e}) rotate(${rot}deg)`},'io');
 S.marks.push({w:word,html:stampSVG(word,sub,color,RINGS[ringKey]||'',seed)});
 const hdr=$('#marks');if(hdr)hdr.insertAdjacentHTML('beforeend',`<div class="mk" style="left:${seed*38}px;transform:rotate(${rot}deg)">${S.marks[seed].html}</div>`);
 st.style.display='none';st.style.transform=''}
"""+s[b:]
R("await stampMoment('נשלחה','06:43','var(--brandInk)');","snd('paper');await stampMoment('נשלחה','06:43','#b8480b','sent');")
R("S.filling=false;setClock('07:22');render();const d=$('#diff');d.style.opacity=0;await tween(300,e=>d.style.opacity=e);snd('ok')}",
  "S.filling=false;setClock('07:22');render();await stampMoment('הצעה','07:22','#1d4aa0','quote');const d=$('#diff');d.style.opacity=0;await tween(300,e=>d.style.opacity=e);snd('ok')}")
R("await stampMoment('אושרה','₪1,690','var(--ok)');","await stampMoment('אושרה','₪1,690','#0f6b3a','ok');")

# ---------- route: hand-drawn site map ----------
a=s.index('<svg viewBox="0 0 346 62"');b=s.index('</svg>',a)+6
ROUTE="M316,112 L316,104 Q316,96 308,96 L234,96 Q226,96 226,88 L226,50 Q226,41 217,41 L70,40"
s=s[:a]+f'''<svg id="map" viewBox="0 0 346 134" width="346" height="134" style="margin-top:6px" aria-label="מפה: המשאית בדרך מהספק לשער הצפוני">
 <rect x="1" y="1" width="344" height="132" rx="12" fill="#efe6d3" stroke="#cfc2ab"/>
 <g fill="url(#hatch)" filter="url(#pencil)"><rect x="132" y="54" width="84" height="32" rx="3"/><rect x="240" y="8" width="96" height="80" rx="3"/><rect x="132" y="6" width="84" height="26" rx="3"/><rect x="18" y="56" width="96" height="30" rx="3"/><rect x="18" y="108" width="190" height="20" rx="3"/></g>
 <g filter="url(#pencil)" fill="none" stroke-linecap="round"><g stroke="#d9ccb4"><path d="M-10,96 C100,98 240,94 360,96" stroke-width="13"/><path d="M226,-10 C228,40 224,90 226,140" stroke-width="11"/><path d="M-10,40 C90,43 200,38 360,44" stroke-width="10"/><path d="M122,-10 C125,40 119,90 123,140" stroke-width="8"/></g>
 <g stroke="#fffaf0" stroke-width="1.4" stroke-dasharray="5 6"><path d="M-10,96 C100,98 240,94 360,96"/><path d="M-10,40 C90,43 200,38 360,44"/></g></g>
 <text x="282" y="114" font-family="Heebo" font-size="13" font-weight="800" fill="#7a6d5c" text-anchor="middle" stroke="#efe6d3" stroke-width="4" paint-order="stroke">רח׳ המדע</text>
 <text x="170" y="26" font-family="Heebo" font-size="13" font-weight="800" fill="#7a6d5c" text-anchor="middle" stroke="#efe6d3" stroke-width="4" paint-order="stroke">רח׳ הנדיב</text>
 <g filter="url(#pencil)"><rect x="294" y="104" width="44" height="24" rx="3" fill="#e9dcc4" stroke="#5c5246" stroke-width="1.6"/></g><text x="316" y="121" font-family="Heebo" font-size="13" font-weight="900" fill="#1c1813" text-anchor="middle">ח.ש.</text>
 <g filter="url(#pencil)"><rect x="26" y="4" width="34" height="62" fill="#fffaf0" stroke="#1c1813" stroke-width="1.8"/><path d="M26,16 H60 M26,28 H60 M26,40 H60 M26,52 H60" stroke="#1c1813" stroke-width="1"/><rect x="27" y="17" width="32" height="10" fill="#e2621a" opacity=".85"/><ellipse cx="43" cy="35" rx="30" ry="36" fill="none" stroke="#e2621a" stroke-width="2" opacity=".75"/></g>
 <text x="80" y="66" text-anchor="end" font-family="Heebo" font-size="13" font-weight="900" fill="#b8480b" stroke="#efe6d3" stroke-width="4" paint-order="stroke">שער צפוני</text>
 <path id="rbase" d="{ROUTE}" fill="none" stroke="#8c7d68" stroke-width="2" stroke-dasharray="2 5" stroke-linecap="round"/>
 <path id="rdone" d="{ROUTE}" fill="none" stroke="#e2621a" stroke-width="7" stroke-linecap="round" stroke-linejoin="round" opacity=".88" style="mix-blend-mode:multiply" filter="url(#pencil)"/>
 <g id="truck"><g transform="translate(-15,-12)"><rect x="9" y="4" width="21" height="11" rx="2" fill="#1c1813"/><path d="M0,8 H8 V15 H0 Z" fill="#1c1813"/><rect x="1.5" y="9" width="4" height="3" fill="#9fc1dd"/><path d="M12,4 L22,-3" stroke="#e2621a" stroke-width="2.4" stroke-linecap="round"/><circle cx="5" cy="16.5" r="2.6" fill="#1c1813" stroke="#fffaf0" stroke-width="1"/><circle cx="24" cy="16.5" r="2.6" fill="#1c1813" stroke="#fffaf0" stroke-width="1"/></g></g>
</svg>'''+s[b:]
R("function placeTruck(e){const x=300-(300-60)*e;const g=$('#truck');if(g){g.setAttribute('transform',`translate(${x} 0)`);$('#rDone').setAttribute('x2',x)}}",
  "function placeTruck(e){const p=$('#rdone'),g=$('#truck');if(!p||!g)return;const L=p.getTotalLength();p.style.strokeDasharray=L;p.style.strokeDashoffset=L*(1-e);const pt=p.getPointAtLength(L*e);g.setAttribute('transform',`translate(${pt.x} ${pt.y})`)}")
R("await tween(2600,e=>{S.truckE=e*.55;","snd('rumble');await tween(2600,e=>{S.truckE=e*.62;")

# ---------- receiver mode ----------
R("if(!RM)await tween(320,e=>{$('#chrome').style.transform=`translateY(${-60*(1-e)}px)`;sheet.style.top=(54+38*e)+'px'});else{$('#chrome').style.transform='none';sheet.style.top='92px'}}",
  "document.body.classList.add('recvMode');if(!RM)await tween(320,e=>{$('#chrome').style.transform=`translateY(${-60*(1-e)}px)`;$('#stack').style.top=(58+36*e)+'px'});else{$('#chrome').style.transform='none';$('#stack').style.top='94px'}}")

# ---------- signature: pressure-like variable width ----------
R('<svg><path id="ink" fill="none" stroke="#1c1813" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" d=""/></svg>',
  '<svg viewBox="0 0 326 170" preserveAspectRatio="none"><g id="inkG" stroke="#1b2340" stroke-linecap="round" fill="none"></g></svg>')
R("function padPt(e,start){const r=$('#pad').getBoundingClientRect(),k=$('#phone').getBoundingClientRect().width/390;const x=(e.clientX-r.left)/k,y=(e.clientY-r.top)/k;pts.push((start?'M':'L')+x.toFixed(1)+' '+y.toFixed(1));$('#ink').setAttribute('d',pts.join(' '));",
  "let lastP=null,lw=3;function padPt(e,start){const r=$('#pad').getBoundingClientRect(),k=$('#phone').getBoundingClientRect().width/390;const x=(e.clientX-r.left)/k*(326/(r.width/k)),y=(e.clientY-r.top)/k*(170/(r.height/k));pts.push(1);if(start||!lastP){lastP={x,y};lw=3.2;}else{const d=Math.hypot(x-lastP.x,y-lastP.y);const t=Math.max(1.3,Math.min(4.8,5.2-d*.3));lw=lw*.62+t*.38;$('#inkG').insertAdjacentHTML('beforeend',`<line x1=\"${lastP.x.toFixed(1)}\" y1=\"${lastP.y.toFixed(1)}\" x2=\"${x.toFixed(1)}\" y2=\"${y.toFixed(1)}\" stroke-width=\"${lw.toFixed(2)}\"/>`);lastP={x,y}}")
R("window.addEventListener('pointerup',e=>{drawing=false;","window.addEventListener('pointerup',e=>{drawing=false;lastP=null;")
R("case'sigClear':pts=[];$('#ink').setAttribute('d','');","case'sigClear':pts=[];$('#inkG').innerHTML='';")
R("async function sigOk(){if(S.sigStage==='recv'){S.sig.recv=true;","async function sigOk(){const g=$('#inkG');if(g)S.sigs[S.sigStage]=g.innerHTML;if(S.sigStage==='recv'){S.sig.recv=true;")
R("else{S.sig.drv=S.sig.drv||true;await closeModal();snd('stamp');setClock('09:54');await go('signed');await stampMoment('נחתמה','09:54',shortUnits()?'var(--warn)':'var(--ok)');\n  await W(1800);await reconnect()}}",
  "else{S.sig.drv=S.sig.drv||true;await closeModal();setClock('09:54');await go('signed');await stampMoment('נחתמה','09:54',shortUnits()?'#8a5a00':'#0f6b3a','signed');\n  await W(500);await climax();await W(900);await reconnect()}}")
# signature thumbnails + copies row in the signed view
R('<div class="sigs"><div><b>✍ יוסי כהן</b>מקבל · <span class="num">09:53</span></div><div><b>✍ ${S.sig.drv===\'refused\'?\'הנהג סירב לחתום\':\'מוחמד\'}</b>${S.sig.drv===\'refused\'?\'נרשם · 09:54\':\'נהג · אישר חוסר \'+su}</div></div>',
  '<div class="sigs"><div><svg class="sgv" viewBox="0 0 326 170" preserveAspectRatio="xMidYMid meet" aria-hidden="true"><g stroke="#1b2340" stroke-linecap="round" fill="none">${S.sigs.recv||\'\'}</g></svg><b>יוסי כהן</b>מקבל · <span class="num">09:53</span></div><div><svg class="sgv" viewBox="0 0 326 170" preserveAspectRatio="xMidYMid meet" aria-hidden="true"><g stroke="#1b2340" stroke-linecap="round" fill="none">${S.sig.drv===\'refused\'?\'\':(S.sigs.drv||\'\')}</g></svg><b>${S.sig.drv===\'refused\'?\'הנהג סירב לחתום\':\'מוחמד\'}</b>${S.sig.drv===\'refused\'?\'נרשם · 09:54\':\'נהג · אישר חוסר \'+su}</div></div>${S.copiesSent?`<div class="copies" aria-label="שלושה העתקים"><span class="cp w">המקור · אצלך</span><span class="cp y">העתק ספק ✓</span><span class="cp p">העתק נהג ✓</span></div>`:\'\'}')
R('<div class="photo" style="margin-top:10px;height:72px">','<div class="photo" style="margin-top:10px;height:58px">')

# ---------- climax: the triplicate separates ----------
R("async function reconnect(){","""async function climax(){const st=$('#stack'),Y=$('#copyY'),P=$('#copyP');if(RM){S.copiesSent=true;render();return}
 const clone=sheet.innerHTML.replace(/ id="[^"]*"/g,'').replace(/ data-[a-z]+="[^"]*"/g,'');
 Y.innerHTML=`<div class="cl">${clone}</div><div class="tag" style="left:10px;transform:rotate(-5deg)">העתק<br>ספק<small>אל ח.ש.</small></div>`;
 P.innerHTML=`<div class="cl">${clone}</div><div class="tag" style="right:10px;transform:rotate(5deg)">העתק<br>נהג<small>אל מוחמד</small></div>`;
 snd('paper');await tween(700,e=>st.style.transform=`scale(${1-.4*e}) translateY(${18*e}px)`,'io');await W(300);
 const mv=(el,ms,from,to,fade)=>tween(ms,e=>{const v=from.map((f,i)=>f+(to[i]-f)*e);el.style.transform=`translate(${v[0]}px,${v[1]}px) rotate(${v[2]}deg)`;if(fade)el.style.opacity=1-e},'io');
 const yA=[-4,4,-.45],yB=[-142,-130,-7],yC=[-520,-260,-20],pA=[-8,8,-.9],pB=[142,-20,6],pC=[520,-120,18];
 snd('whoosh');const m1=mv(Y,700,yA,yB);await W(200);snd('whoosh');await Promise.all([m1,mv(P,700,pA,pB)]);
 await W(1100);
 snd('whoosh');await Promise.all([mv(Y,650,yB,yC,true),W(120).then(()=>mv(P,650,pB,pC,true))]);
 S.copiesSent=true;render();await W(200);
 await tween(650,e=>st.style.transform=`scale(${.6+.4*e}) translateY(${18*(1-e)}px)`,'io');st.style.transform='';Y.innerHTML='';P.innerHTML='';Y.style.opacity=0;P.style.opacity=0}
async function reconnect(){""")
R("window.APP={S,render,go,send,approve,toReceiver,signFlow,sigOk,reconnect,holdStart,holdEnd}","window.APP={S,render,go,send,approve,toReceiver,signFlow,sigOk,reconnect,holdStart,holdEnd,climax}")

# ---------- sound: paper, whoosh, rumble (live) ----------
R("const SND={","""function noise(d,g,f,q=1){const a=ac();if(!a||REC)return;const n=a.createBuffer(1,a.sampleRate*d,a.sampleRate),c=n.getChannelData(0);for(let i=0;i<c.length;i++)c[i]=(Math.random()*2-1)*Math.pow(1-i/c.length,2);const s=a.createBufferSource(),b=a.createBiquadFilter(),v=a.createGain();s.buffer=n;b.type='bandpass';b.frequency.value=f;b.Q.value=q;v.gain.value=g;s.connect(b).connect(v).connect(a.destination);s.start()}
const SND={paper:()=>noise(.35,.25,2400,.7),whoosh:()=>noise(.6,.18,900,.5),rumble:()=>noise(1.6,.12,90,.8),""")
R("async function go(screen,dir=1){if(RM){S.screen=screen;render();return}\n await tween(180,e=>{sheet.style.opacity=1-e;sheet.style.transform=`translateX(${-dir*24*e}px)`},'io');\n S.screen=screen;render();sheet.style.transform=`translateX(${dir*24}px)`;\n await tween(240,e=>{sheet.style.opacity=e;sheet.style.transform=`translateX(${dir*24*(1-e)}px)`})}",
 "async function go(screen,dir=1){if(RM){S.screen=screen;render();return}const kids=()=>[...sheet.children];\n snd('paper');await tween(180,e=>kids().forEach(k=>{k.style.opacity=1-e;k.style.transform=`translateX(${-dir*18*e}px)`}),'io');\n S.screen=screen;render();kids().forEach(k=>{k.style.opacity=0});\n await tween(260,e=>kids().forEach(k=>{k.style.opacity=e;k.style.transform=`translateX(${dir*18*(1-e)}px)`}));kids().forEach(k=>{k.style.transform='';k.style.opacity=''})}")
open(p,'w').write(s);print('patched',len(s))
