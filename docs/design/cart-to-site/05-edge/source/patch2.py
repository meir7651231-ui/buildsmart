# Round 2 of the edge pass: restraint (one material), one legible stamp + text history, honest ETA clock,
# receiver sees no money, legible map, short skippable stamp, sound off by default, a11y live region.
import sys,re,urllib.parse
p=sys.argv[1];s=open(p).read()
def R(a,b):
    global s
    assert a in s,'MISSING: '+a[:90];s=s.replace(a,b,1)
def RX(pat,b):
    global s
    n=len(re.findall(pat,s,flags=re.S));assert n==1,f'RX {n}: {pat[:60]}';s=re.sub(pat,lambda m:b,s,flags=re.S)

# --- 1 · one material: paper on a quiet warm-dark surface; no wood, no clip; subtler fibre; perforated top
s=re.sub(r"#phone\{width:390px;height:844px;position:relative;overflow:hidden;border-radius:46px;background:url\(\"data:image/svg\+xml,[^\"]+\"\),radial-gradient\([^;]+;",
 "#phone{width:390px;height:844px;position:relative;overflow:hidden;border-radius:46px;background:radial-gradient(120% 70% at 50% 18%,#2b2520,#1e1a16 62%,#171310);",s,count=1)
s=s.replace("0 0 0 .085 0'","0 0 0 .045 0'").replace("0 0 0 .07 -.012'","0 0 0 .04 -.008'")
R("#stack{position:absolute;top:58px;","#stack{position:absolute;top:56px;")
PERF="-webkit-mask:radial-gradient(circle at 7px 0,transparent 3.2px,#000 3.7px) 0 0/14px 100% repeat-x;mask:radial-gradient(circle at 7px 0,transparent 3.2px,#000 3.7px) 0 0/14px 100% repeat-x;"
R("#sheet{position:absolute;inset:0;","#sheet{position:absolute;inset:0;"+PERF)
R(".copy{position:absolute;inset:0;",".copy{position:absolute;inset:0;"+PERF)
RX(r'<svg id="clip".*?</svg>','')
R(".recvMode #clip{display:none}.recvMode .hd{padding-top:16px;min-height:84px}","")
R(".cta{margin-top:12px;",".cta{isolation:isolate;margin-top:12px;")

# --- 2 · header: number line on the right column, ONE current stamp (68px) on the left, history in text
R(".hd{position:relative;padding:34px 20px 11px;min-height:100px;",".hd{position:relative;padding:18px 20px 10px;min-height:96px;")
R(".marks{position:absolute;left:12px;bottom:4px;height:48px;width:160px;pointer-events:none}",
  ".marks{position:absolute;left:10px;top:12px;width:74px;height:74px;pointer-events:none}\n.nol{font-family:Mono;font-size:13px;color:var(--muted);margin-bottom:6px}\n.hist{font-size:13px;font-weight:700;color:var(--muted);margin-top:4px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:250px}\n.sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)}")
R(".mk{position:absolute;bottom:0;width:52px;height:52px;mix-blend-mode:multiply;opacity:.9}",".mk{position:absolute;inset:0;mix-blend-mode:multiply;opacity:.92}")
RX(r"function hd\(state,color\)\{return .*?`\}\n",
 "function hist(){return S.marks.map(m=>m.t+' '+m.w).join(' · ')}\n"
 "function hd(state,color){const m=S.marks[S.marks.length-1];return `<div class=\"hd\"><div><div class=\"nol\">№ <span id=\"noT\">${S.no||'—'}</span> · 08.12.26</div><h1>תעודת משלוח</h1><div class=\"state\" style=\"color:${color||'var(--muted)'}\"><span class=\"dot\"></span><span id=\"stateT\">${state}</span></div><div class=\"hist\" id=\"histT\">${hist()}</div></div><div class=\"marks\" id=\"marks\" ${m?`role=\"img\" aria-label=\"חותמת: ${m.w}\"`:'aria-hidden=\"true\"'}>${m?`<div class=\"mk\" style=\"transform:rotate(${m.r}deg)\">${m.html}</div>`:''}</div></div>`}\n")
R("$('#noT').textContent=S.no;","")

# --- 3 · stamp moment ≤ 0.8s, lands in the header zone, tap skips the hold; two inks only
RX(r"async function stampMoment\(.*?(?=// ---------- hold to send)",
"""let STAMPING=null;
function announce(t){const l=$('#live');if(l)l.textContent=t}
async function stampMoment(word,sub,color,ringKey,time){const st=$('#stamp'),art=$('#stampArt'),sh=st.querySelector('.shadow');const seed=S.marks.length,rot=[-9,7,-5,8][seed%4];
 const html=stampSVG(word,sub,color,RINGS[ringKey]||'',seed);
 const done=()=>{S.marks.push({w:word,t:time||sub,html,r:rot});const m=$('#marks');if(m){m.innerHTML=`<div class="mk" style="transform:rotate(${rot}deg)">${html}</div>`;m.setAttribute('aria-label','חותמת: '+word)}const h=$('#histT');if(h)h.textContent=hist();announce('חותמת: '+word);st.style.display='none';st.style.transform='';STAMPING=null};
 if(RM){done();return}
 art.innerHTML=html;st.style.top='128px';st.style.display='block';STAMPING={skip:false};
 await tween(220,e=>{const s=1.25-.55*e;st.style.transform=`scale(${s}) rotate(${rot-10*(1-e)}deg)`;st.style.opacity=Math.min(1,e*2);sh.style.opacity=.9*(1-e)},'io');
 snd('stamp');await tween(90,e=>{st.style.transform=`scale(${.7-.04*Math.sin(e*Math.PI)},${.7-.025*Math.sin(e*Math.PI)}) rotate(${rot}deg)`},'l');
 if(!STAMPING.skip)await W(260);
 const mk=$('#marks');const ph=$('#phone').getBoundingClientRect(),k=ph.width/390;const mr=mk.getBoundingClientRect(),sr=st.getBoundingClientRect();
 const dx=((mr.left+mr.width/2)-(sr.left+sr.width/2))/k,dy=((mr.top+mr.height/2)-(sr.top+sr.height/2))/k;
 await tween(240,e=>{st.style.transform=`translate(${dx*e}px,${dy*e}px) scale(${.7-(.7-74/200)*e}) rotate(${rot}deg)`},'io');
 done()}
""")
R("#stamp{position:absolute;left:50%;top:44%;","#stamp{position:absolute;left:50%;top:128px;")
R("snd('paper');await stampMoment('נשלחה','06:43','#b8480b','sent');","snd('paper');await stampMoment('נשלחה','06:43','#b23a12','sent','06:43');")
R("await stampMoment('הצעה','07:22','#1d4aa0','quote');","await stampMoment('הצעה','07:22','#1d4aa0','quote','07:22');")
R("await stampMoment('אושרה','₪1,690','#0f6b3a','ok');","await stampMoment('אושרה','07:25','#b23a12','ok','07:25');")
# skip: any tap during a stamp shortens it
R("phone.addEventListener('pointerdown',e=>{ac();","phone.addEventListener('pointerdown',e=>{ac();if(STAMPING){STAMPING.skip=true}")

# --- 4 · honest ETA: minutes = arrival − clock, and the clock moves with the truck
R("const m=Math.round(22-e*8);$('#etaM').textContent=m}","const mm=18+Math.round(e*8);setClock('09:'+String(mm).padStart(2,'0'));$('#etaM').textContent=40-mm}")

# --- 5 · map: 14px labels with opaque halo, ≥4.5:1, nothing covers a street name, cleaner truck + building
s=s.replace('font-size="13" font-weight="800" fill="#7a6d5c"','font-size="14" font-weight="800" fill="#4a4136"')
R('<text x="282" y="114" font-family="Heebo" font-size="14" font-weight="800" fill="#4a4136" text-anchor="middle" stroke="#efe6d3" stroke-width="4" paint-order="stroke">רח׳ המדע</text>',
  '<text x="268" y="84" font-family="Heebo" font-size="14" font-weight="800" fill="#4a4136" text-anchor="middle" stroke="#efe6d3" stroke-width="5" paint-order="stroke">רח׳ המדע</text>')
s=s.replace('font-size="13" font-weight="900" fill="#b8480b" stroke="#efe6d3" stroke-width="4" paint-order="stroke">שער צפוני','font-size="14" font-weight="900" fill="#8f3a0a" stroke="#efe6d3" stroke-width="5" paint-order="stroke">שער צפוני')
s=s.replace('stroke="#efe6d3" stroke-width="4" paint-order="stroke">רח׳ הנדיב','stroke="#efe6d3" stroke-width="5" paint-order="stroke">רח׳ הנדיב')
RX(r'<g filter="url\(#pencil\)"><rect x="26" y="4".*?</g>',
 '<g><rect x="28" y="6" width="30" height="58" rx="2" fill="#fffaf0" stroke="#1c1813" stroke-width="2"/><path d="M28,18 H58 M28,30 H58 M28,42 H58 M28,54 H58" stroke="#1c1813" stroke-width="1"/><rect x="29" y="19" width="28" height="10" fill="#e2621a"/><text x="43" y="27.5" font-family="Heebo" font-size="9" font-weight="900" fill="#fff" text-anchor="middle">4</text></g>')
RX(r'<g id="truck">.*?</g></g>',
 '<g id="truck"><g transform="translate(-14,-12)" fill="none" stroke="#1c1813" stroke-width="2" stroke-linejoin="round"><rect x="9" y="3" width="19" height="11" fill="#fffaf0"/><path d="M1,14 V8 H9 V14 Z" fill="#fffaf0"/><circle cx="6" cy="16" r="2.6" fill="#1c1813"/><circle cx="23" cy="16" r="2.6" fill="#1c1813"/><path d="M13,3 L24,-4" stroke="#e2621a" stroke-width="2.6" stroke-linecap="round"/></g></g>')

# --- 6 · receiver sees quantities + signatures only; money decision returns to Avi
R("const S={marks:[],","const S={side:'contractor',marks:[],")
R("else{S.sig.drv=S.sig.drv||true;await closeModal();setClock('09:54');await go('signed');await stampMoment('נחתמה','09:54',shortUnits()?'#8a5a00':'#0f6b3a','signed');\n  await W(500);await climax();await W(900);await reconnect()}}",
  "else{S.sig.drv=S.sig.drv||true;await closeModal();setClock('09:54');await go('rsigned');await stampMoment('נחתמה',shortUnits()?'חוסר '+shortUnits():'09:54',shortUnits()?'#b23a12':'#0f6b3a','signed','09:54');\n  await W(400);await climax();await W(700);await reconnect();await W(900);await toContractor()}}")
R("async function reconnect(){","""async function toContractor(){S.side='contractor';$('#net').textContent='5G';setClock('09:56');document.body.classList.remove('recvMode');
 if(!RM)await tween(300,e=>{$('#chrome').style.transform=`translateY(${-60*e}px)`;$('#stack').style.top=(92-36*e)+'px'});$('#chrome').style.display='none';$('#stack').style.top='56px';await go('signed')}
async function reconnect(){""")
R("async function toReceiver(){","async function toReceiver(){S.side='receiver';")
# receiver's signed view (no money)
R("signed(){const c=S.resolve==='complete'","""rsigned(){const su=shortUnits();const r=(em,n,ord,v)=>`<div class="ln" style="min-height:48px"><span class="em" aria-hidden="true">${em}</span><div class="nm">${n}</div><span class="num" style="font-size:16px;${v!==ord?'color:var(--bad)':''}">${v===ord?'✓ '+v:v+' / '+ord}</span></div>`;
 return hd(su?'נחתמה · חוסר '+su+' נרשם':'נחתמה · הכל הגיע',su?'var(--warn)':'var(--ok)')+`<div class="body"><div class="syncrow"><span class="sync ${S.online?'ok':''}" id="rsync">${S.online?'✓ נשלח לאבי לוי':'⟳ '+S.pending+' ממתינות לקליטה'}</span></div>
 ${sigBoxes(su)}${S.copiesSent?copiesRow():''}
 ${r('🌀','סיפון לכיור רחצה',3,S.recv.sifon)}${r('🧱','בלוק 20 ס״מ',120,S.recv.block)}${r('🚰','ברז לכיור',1,S.recv.tap)}
 <div class="photo" style="margin-top:8px;height:58px"><div class="ov"><span>📍 מגדל הרצליה · 09:51 · 3 תמונות</span><span>הוכחת מסירה</span></div></div></div>
 <div class="dock"><div class="hint" style="margin:0 0 10px">המחיר וההחלטה על החוסר אצל אבי לוי. אין צורך בפעולה נוספת.</div><button class="cta" style="margin-top:0" data-act="done">סיום</button></div>`},
signed(){const c=S.resolve==='complete'""")
# contractor's signed view: received-from row instead of the receiver's sync chip
R("<div class=\"syncrow\"><span class=\"sync ${S.online?'ok':''}\" id=\"sync\">${S.online?'✓ סונכרן · נשמר בפרויקט':'⟳ '+S.pending+' ממתינות לקליטה'}</span></div>",
  "<div class=\"syncrow\"><span class=\"sync ok\" id=\"sync\">✓ סונכרן · התקבל מיוסי כהן 09:55</span></div>")
# shared helpers for signature boxes + copies row
m=re.search(r'<div class="sigs">.*?</div></div>\$\{S\.copiesSent\?`<div class="copies".*?`:\'\'\}',s,flags=re.S);assert m,'sigs block'
s=s.replace(m.group(0),'${sigBoxes(su)}${S.copiesSent?copiesRow():\'\'}',1)
R("function render(){","""function sigBoxes(su){const box=(svg,name,meta)=>`<div><svg class="sgv" viewBox="0 0 326 170" preserveAspectRatio="xMidYMid meet" aria-hidden="true"><g stroke="#1b2340" stroke-linecap="round" fill="none">${svg}</g></svg><b>${name}</b>${meta}</div>`;
 return `<div class="sigs">${box(S.sigs.recv||'','יוסי כהן','מקבל · <span class="num">09:53</span>')}${box(S.sig.drv==='refused'?'':(S.sigs.drv||''),S.sig.drv==='refused'?'הנהג סירב לחתום':'מוחמד',S.sig.drv==='refused'?'נרשם · 09:54':'נהג · אישר חוסר '+su)}</div>`}
function copiesRow(){return `<div class="copies" role="list" aria-label="שלושה העתקים"><span class="cp w" role="listitem">המקור · אבי</span><span class="cp y" role="listitem">העתק ספק ✓</span><span class="cp p" role="listitem">העתק נהג ✓</span></div>`}
function render(){""")
R("'.copies span{flex:1;min-height:36px;","'.copies span{flex:1;min-height:36px;") if "'.copies span{flex:1;min-height:36px;" in s else None
# receiver reconnect updates its own chip
R("S.online=true;const s=$('#sync');if(s){s.className='sync ok';s.textContent='✓ סונכרן'}snd('ok')}",
  "S.online=true;const s=$('#rsync');if(s){s.className='sync ok';s.textContent='✓ נשלח לאבי לוי'}announce('נשלח לאבי לוי');snd('ok')}")
R("const s=$('#sync');if(s)s.textContent='⟳ '+S.pending+' ממתינות לקליטה'}","const s=$('#rsync');if(s)s.textContent='⟳ '+S.pending+' ממתינות לקליטה'}")

# --- 7 · item names wrap instead of truncating on the count screen; smaller photo
R('<div class="nm" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${name}','<div class="nm" style="font-size:15px">${name}')
R('<div class="photo" style="margin-top:8px"><div class="ov"><span>📍 מגדל הרצליה · 09:51</span><span>ליד המעלית</span></div></div></div>',
  '<div class="photo" style="margin-top:8px;height:64px"><div class="ov"><span>📍 מגדל הרצליה · 09:51</span><span>ליד המעלית</span></div></div></div>')

# --- 8 · copies carry their own header + ruled lines (real NCR copies), not a blurred clone
R("const clone=sheet.innerHTML.replace(/ id=\"[^\"]*\"/g,'').replace(/ data-[a-z]+=\"[^\"]*\"/g,'');","const ruled=t=>`<div class=\"chd\">${t}</div>`+Array.from({length:16},(_,i)=>`<div class=\"rl\" style=\"width:${55+((i*37)%40)}%\"></div>`).join('');")
R("Y.innerHTML=`<div class=\"cl\">${clone}</div>","Y.innerHTML=`<div class=\"cl2\">${ruled('העתק ספק · מחירים וחוסר')}</div>")
R("P.innerHTML=`<div class=\"cl\">${clone}</div>","P.innerHTML=`<div class=\"cl2\">${ruled('העתק נהג · כמויות')}</div>")
R(".copy .tag small{",".copy .cl2{position:absolute;inset:0;padding:26px 22px}.copy .chd{font-size:22px;font-weight:900;color:#2a3a6a;border-bottom:2px solid #2a3a6a;padding-bottom:8px;margin-bottom:16px;opacity:.8}.copy .rl{height:9px;border-radius:5px;background:#2a3a6a;opacity:.18;margin:13px 0 0 auto}\n.copy .tag small{")

# --- 9 · sound off by default + toggle; live region
R('<button id="restart" aria-label="התחל מחדש">↺ מההתחלה</button>','<button id="restart" aria-label="התחל מחדש">↺</button><button id="sound" aria-pressed="false" aria-label="סאונד">🔇 סאונד</button><div id="live" class="sr" aria-live="polite"></div>')
R("#restart{position:fixed;top:14px;left:14px;","#sound{position:fixed;top:14px;left:64px;color:#cbbfae;font-weight:800;font-size:14px;border:1.5px solid #4a4136;border-radius:10px;padding:8px 12px}.rec #sound{display:none}\n#restart{position:fixed;top:14px;left:14px;")
R("function blip(f,d,g,type='sine'){const a=ac();if(!a||REC)return;","let SOUND=false;function blip(f,d,g,type='sine'){if(!SOUND)return;const a=ac();if(!a||REC)return;")
R("function noise(d,g,f,q=1){const a=ac();if(!a||REC)return;","function noise(d,g,f,q=1){if(!SOUND)return;const a=ac();if(!a||REC)return;")
R("$('#restart').onclick=()=>location.reload();","$('#restart').onclick=()=>location.reload();$('#sound').onclick=e=>{SOUND=!SOUND;e.currentTarget.textContent=SOUND?'🔊 סאונד':'🔇 סאונד';e.currentTarget.setAttribute('aria-pressed',SOUND)};")
R("const snd=k=>{lg(k);SND[k]&&SND[k]();if(navigator.vibrate&&!REC)","const snd=k=>{lg(k);SND[k]&&SND[k]();if(SOUND&&navigator.vibrate&&!REC)")
# announce screen changes
R("S.screen=screen;render();kids().forEach","S.screen=screen;render();announce($('#stateT')?$('#stateT').textContent:'');kids().forEach")
R("window.APP={S,render,go,send,approve,toReceiver,signFlow,sigOk,reconnect,holdStart,holdEnd,climax}","window.APP={S,render,go,send,approve,toReceiver,toContractor,signFlow,sigOk,reconnect,holdStart,holdEnd,climax}")
open(p,'w').write(s);print('patch2',len(s))
# --- 10 · space: history line already carries sent/priced, so the route timeline drops them; Avi's view links the photos
s=open(p).read()
a='<div class="st d"><span>נשלחה לספק</span><span class="num">06:43</span></div><div class="st d"><span>הספק תמחר</span><span class="num">07:22</span></div>'
assert a in s;s=s.replace(a,'',1)
a='<div class="photo" style="margin-top:10px;height:58px"><div class="ov"><span>📍 מגדל הרצליה · 09:51 · 3 תמונות</span><span>הוכחת מסירה</span></div></div>\n ${gap?'
assert a in s,'photo-signed';s=s.replace(a,'<button class="btn2" style="margin-top:8px;width:100%;border-color:var(--edge)" data-act="photos">📍 הוכחת מסירה · 3 תמונות · 09:51 ›</button>\n ${gap?',1)
a="case'done':"
assert a in s;s=s.replace(a,"case'photos':return toast('3 תמונות · מגדל הרצליה · 09:51');case'done':",1)
open(p,'w').write(s);print('patch2b ok')
