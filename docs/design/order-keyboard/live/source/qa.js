const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch();const ctx=await b.newContext({viewport:{width:390,height:844}});await ctx.addInitScript(()=>{try{localStorage.setItem('kbIntro','1')}catch(e){}});const p=await ctx.newPage();
const errs=[];p.on('pageerror',e=>errs.push('PE '+e.message));
await p.goto('file://'+__dirname+'/app.html');await p.waitForTimeout(500);
const tap=async(sel,i=0)=>{const els=await p.$$(sel);const el=els[i];if(!el){console.log('MISSING',sel);return}const bb=await el.boundingBox();await p.mouse.move(bb.x+bb.width/2,bb.y+bb.height/2);await p.mouse.down();await p.mouse.up();await p.waitForTimeout(380)};
const st=async()=>p.evaluate(()=>({q:S.q,qty:S.qty,len:S.len,screen:S.screen,lines:S.lines.map(l=>l.p.n+'|'+l.qty+'|'+(l.len||0)+'|'+(l.note||'')),total:total()}));
const shot=async n=>p.screenshot({path:'qa_'+n+'.png'});
// 1 replace prefill
await tap('[data-ch="ב"]');await tap('[data-ch="ל"]');await tap('[data-act="enter"]');await p.waitForTimeout(700);
console.log('open',JSON.stringify(await st()));await tap('[data-num="4"]');console.log('after 4 ->',(await st()).qty);await tap('[data-num="5"]');console.log('after 5 ->',(await st()).qty);
// unit pallets
await tap('[data-act="uB"]');await tap('[data-num="2"]');console.log('2 pallets ->',(await st()).qty);await shot('1qty');
// over stock confirm
await tap('[data-act="uA"]');await tap('[data-num="4"]');await tap('[data-num="0"]');await tap('[data-num="0"]');console.log('typed 400 ->',(await st()).qty);await tap('[data-act="add"]');await p.waitForTimeout(300);await shot('2confirm');await tap('[data-opt="split"]');await p.waitForTimeout(900);console.log('after split',JSON.stringify(await st()));await shot('3afteradd');
// free request
for(const c of ['ג','ר','ב','ל'])await tap(`[data-ch="${c}"]`);await shot('4free');await tap('[data-act="enter"]');await p.waitForTimeout(300);console.log('free',JSON.stringify((await st()).lines.slice(-1)));
// length chips
await tap('[data-ch="ק"]');await tap('[data-ch="ו"]');await tap('[data-act="enter"]');await p.waitForTimeout(800);await tap('[data-len="4.2"]');await p.waitForTimeout(500);console.log('len chip 4.2 ->',(await st()).len);
await tap('[data-act="uB"]');await tap('[data-num="3"]');await tap('[data-num="6"]');await tap('[data-num="0"]');console.log('360 cm ->',(await st()).len);await shot('5len');
await tap('[data-act="add"]');await p.waitForTimeout(400);await tap('[data-num="8"]');console.log('beams 8 ->',(await st()).qty);await tap('[data-act="add"]');await p.waitForTimeout(900);
// scan merge (cement already in order)
await tap('[data-act="scan"]');await p.waitForTimeout(1800);await tap('[data-act="add"]');await p.waitForTimeout(900);console.log('after scan add',JSON.stringify((await st()).lines));await shot('6merge');
// glove + more
await tap('[data-act="menu"]');await tap('[data-mode="glove"]');await tap('[data-ch="ב"]');await shot('7glove');await tap('[data-act="gmore"]');console.log('glove still?',await p.evaluate('S.glove'),'sel',await p.evaluate('S.sel'));await shot('8glovemore');
await tap('[data-act="menu"]');await tap('[data-mode="glove"]');
// review edit + slot
await tap('[data-act="bksp"]');await tap('[data-act="review"]');await shot('9review');await tap('[data-edit]',2);await p.waitForTimeout(300);console.log('edit screen',(await st()).screen);await tap('[data-num="7"]');await tap('[data-act="add"]');await p.waitForTimeout(500);console.log('after edit',JSON.stringify((await st()).lines));await tap('[data-act="slot"]');await shot('10review2');
// one hand
await tap('[data-act="newline"]');await tap('[data-act="menu"]');await tap('[data-mode="one"]');await shot('11one');
console.log(errs.join('\n')||'no errors');await b.close()})();
