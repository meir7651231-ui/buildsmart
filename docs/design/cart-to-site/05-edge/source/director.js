// Injected in ?rec mode: scripted walk-through with a visible finger. Uses only the app's own tween clock.
window.director=async function(){
 const A=APP,ph=document.getElementById('phone'),F=document.getElementById('finger');
 let fx=200,fy=900;F.style.display='block';F.style.left=fx+'px';F.style.top=fy+'px';F.style.opacity=0;
 const W=ms=>new Promise(r=>__tw(ms,()=>{},r,'l'));
 const k=()=>ph.getBoundingClientRect().width/390||1;
 const RB=el=>{const p=ph.getBoundingClientRect(),r=el.getBoundingClientRect(),s=k();return {x:(r.left-p.left+r.width/2)/s,y:(r.top-p.top+r.height/2)/s}};
 const move=(x,y,ms=320)=>new Promise(res=>{const x0=fx,y0=fy;__tw(ms,e=>{fx=x0+(x-x0)*e;fy=y0+(y-y0)*e;F.style.left=fx+'px';F.style.top=fy+'px';F.style.opacity=1},res,'io')});
 const pev=(el,type,x,y)=>{const p=ph.getBoundingClientRect(),s=k();el.dispatchEvent(new PointerEvent(type,{bubbles:true,clientX:p.left+x*s,clientY:p.top+y*s,pointerId:1,isPrimary:true}))};
 const press=on=>F.style.transform=on?'translate(-50%,-50%) scale(.84)':'translate(-50%,-50%)';
 const el=s=>typeof s==='string'?document.querySelector(s):s;
 async function tap(sel){const e=el(sel);if(!e)return console.log('missing',sel);const {x,y}=RB(e);await move(x,y+4);press(1);pev(e,'pointerdown',x,y);await W(90);window.dispatchEvent(new PointerEvent('pointerup',{bubbles:true}));e.click();press(0);await W(140)}
 async function hold(sel,ms){const e=el(sel);const {x,y}=RB(e);await move(x,y+4);press(1);pev(e,'pointerdown',x,y);await W(ms);window.dispatchEvent(new PointerEvent('pointerup',{bubbles:true}));press(0)}
 async function sign(path){const pad=document.getElementById('pad');const p=RB(pad),r=pad.getBoundingClientRect(),s=k();const x0=p.x-(r.width/s)/2,y0=p.y-(r.height/s)/2;
  const pts=path.map(([a,b])=>[x0+a,y0+b]);await move(pts[0][0],pts[0][1],260);press(1);pev(pad,'pointerdown',pts[0][0],pts[0][1]);
  for(let i=1;i<pts.length;i++){const [ax,ay]=pts[i-1],[bx,by]=pts[i];await new Promise(res=>__tw(32,e=>{const x=ax+(bx-ax)*e,y=ay+(by-ay)*e;fx=x;fy=y;F.style.left=x+'px';F.style.top=y+'px';pev(pad,'pointermove',x,y)},res,'l'))}
  window.dispatchEvent(new PointerEvent('pointerup',{bubbles:true}));press(0)}
 const hide=()=>__tw(250,e=>F.style.opacity=1-e,null);
 const curs=(n,x0,x1,yc,amp,f,seed)=>Array.from({length:n},(_,i)=>{const t=i/(n-1);const x=x0+(x1-x0)*t+Math.sin(t*f*6.283)*14;const y=yc-amp*Math.sin(t*f*6.283+seed)*(0.55+0.45*Math.sin(t*3.1+seed))-8*t;return [x,y]});
 const sig1=curs(46,34,300,96,34,4.2,.4);
 const sig2=curs(34,60,250,96,26,3.1,1.3);
 // 1 · the draft: honest total, crane line "the supplier will fill"
 await W(1500);
 // 2 · destination is fields, not a popup: choose crane + day-two
 await tap('[data-act="dest"]');await W(900);
 await tap('[data-set="unload:forklift"]');await W(350);await tap('[data-set="unload:crane"]');await W(700);
 await tap('[data-act="back"]');await W(1000);
 // 3 · hold to send → stamp → supplier writes in blue
 await hold('#hold',900);hide();
 await new Promise(r=>{const t=()=>A.S.screen==='quote'&&!A.S.filling?r():__tw(100,()=>{},t,'l');t()});await W(1500);
 // 4 · approve → stamp → truck on the road
 await tap('[data-act="approve"]');hide();
 await new Promise(r=>{const t=()=>A.S.screen==='route'?r():__tw(100,()=>{},t,'l');t()});await W(3400);
 // 5 · Yossi opens the link offline: count 108 blocks, reason "missing"
 await tap('[data-act="recv"]');await W(1300);
 const dec=document.querySelector('[data-dec="block"]');const d=RB(dec);await move(d.x,d.y+4);press(1);pev(dec,'pointerdown',d.x,d.y);
 await new Promise(r=>{const t=()=>A.S.recv.block<=111?r():__tw(16,()=>{},t,'l');t()});window.dispatchEvent(new PointerEvent('pointerup',{bubbles:true}));press(0);await W(400);
 while(A.S.recv.block<108){await tap('[data-inc="block"]');await W(120)}
 while(A.S.recv.block>108){await tap('[data-dec="block"]');await W(120)}
 await W(1000);
 // 6 · two signatures
 await tap('[data-act="sign"]');await W(700);await sign(sig1);await W(300);await tap('#modal [data-act="sigOk"]');await W(700);
 await sign(sig2);await W(300);await tap('#modal [data-act="sigOk"]');hide();
 await new Promise(r=>{const t=()=>(A.S.screen==='signed')?r():__tw(100,()=>{},t,'l');t()});await W(900);
 // 7 · completion vs credit changes the money live
 await tap('[data-res="credit"]');await W(1500);await tap('[data-res="complete"]');await W(1300);hide();await W(1600);
 window.DONE=true};
