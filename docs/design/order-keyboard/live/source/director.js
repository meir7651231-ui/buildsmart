// injected in REC mode: scripted demo with a visible finger
window.director=async function(){
 const A=APP,ph=document.getElementById('phone'),F=document.getElementById('finger');let fx=300,fy=900;F.style.display='block';F.style.left=fx+'px';F.style.top=fy+'px';F.style.opacity=0;
 const wait=ms=>new Promise(r=>{const t0=clockT;(function w(){})();A._w=A._w||[];});
 const W=ms=>new Promise(res=>{tweenW(ms,res)});
 function tweenW(ms,res){window.__tw(ms,()=>{},res)}
 const center=el=>{const r=el.getBoundingClientRect(),p=ph.getBoundingClientRect();return [r.left-p.left+r.width/2,r.top-p.top+r.height/2]};
 const move=(x,y,ms=260)=>new Promise(res=>{const x0=fx,y0=fy;window.__tw(ms,e=>{fx=x0+(x-x0)*e;fy=y0+(y-y0)*e;F.style.left=fx+'px';F.style.top=fy+'px';F.style.opacity=1},res)});
 const ev=(el,type,x,y)=>{const p=ph.getBoundingClientRect();el.dispatchEvent(new PointerEvent(type,{bubbles:true,clientX:p.left+x,clientY:p.top+y,pointerId:1,isPrimary:true}))};
 async function tap(sel,hold=90,idx=0){const el=typeof sel==='string'?[...document.querySelectorAll(sel)][idx]:sel;if(!el)return console.log('missing',sel);const [x,y]=center(el);await move(x,y+6);F.style.transform='translate(-50%,-50%) scale(.86)';ev(el,'pointerdown',x,y);await W(hold);ev(ph,'pointerup',x,y);F.style.transform='translate(-50%,-50%)';await W(120)}
 async function drag(fromX,toX,ms){const t=document.getElementById('tape');const r=t.getBoundingClientRect(),p=ph.getBoundingClientRect();const y=r.top-p.top+58;const x0=r.left-p.left+fromX,x1=r.left-p.left+toX;await move(x0,y);F.style.transform='translate(-50%,-50%) scale(.86)';ev(t,'pointerdown',x0,y);
  await new Promise(res=>window.__tw(ms,e=>{const x=x0+(x1-x0)*e;fx=x;F.style.left=x+'px';ev(t,'pointermove',x,y)},res,'io'));ev(t,'pointerup',x1,y);F.style.transform='translate(-50%,-50%)'}
 const hideF=()=>{F.style.opacity=0};
 // ---- 1. intro ----
 await A.intro();await W(300);
 // ---- 2. type + pick ----
 await tap('[data-ch="ב"]');await W(200);await tap('[data-ch="ל"]');await W(700);await tap('[data-act="enter"]');await W(900);
 // ---- 3. drag the tape to a full pallet ----
 await drag(300,2,2000);await W(1300);
 await tap('[data-act="add"]');await W(1400);
 // ---- 4. a beam: type, pick, length ----
 await tap('[data-ch="ק"]');await W(150);await tap('[data-ch="ו"]');await W(600);await tap('[data-act="enter"]');await W(900);
 await tap('[data-num="4"]');await W(1400);await tap('[data-act="add"]');await W(700);await tap('[data-act="add"]');await W(1300);
 // ---- 5. modes: sun, night, gloves ----
 const mode=async m=>{await tap('[data-act="menu"]');await W(450);await tap(`[data-mode="${m}"]`)};
 await mode('sun');await W(1100);await mode('night');await W(1100);await mode('glove');await W(1300);await mode('glove');await W(700);await mode('night');await W(700);
 // ---- 6. review + hold to send ----
 await tap('[data-act="review"]');await W(1400);await tap('#hold',760);hideF();await W(5200);
 window.DONE=true};
