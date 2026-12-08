const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch();const ctx=await b.newContext({viewport:{width:390,height:844}});await ctx.addInitScript(()=>{try{localStorage.setItem('kbIntro','1')}catch(e){}});
const errs=[];const fresh=async()=>{const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PE '+e.message));await p.goto('file://'+__dirname+'/app.html');await p.waitForTimeout(400);return p};
const T=p=>async(sel,i=0,hold=0)=>{const els=await p.$$(sel);const el=els[i];if(!el){console.log('MISSING',sel);return}const bb=await el.boundingBox();await p.mouse.move(bb.x+bb.width/2,bb.y+bb.height/2);await p.mouse.down();if(hold)await p.waitForTimeout(hold);await p.mouse.up();await p.waitForTimeout(350)};
const S=p=>p.evaluate(()=>({qty:S.qty,len:S.len,screen:S.screen,cur:S.cur&&S.cur.n,lines:S.lines.map(l=>l.p.n+'|'+l.qty),sel:S.sel}));
let p,t;
// 1 voice chips
p=await fresh();t=T(p);await t('[data-act="voice"]');await p.waitForTimeout(2400);await t('[data-v="16"]');let s=await S(p);console.log('1a 16 ->',s.qty,s.cur);
p=await fresh();t=T(p);await t('[data-act="voice"]');await p.waitForTimeout(2400);await t('[data-v="mp"]');s=await S(p);console.log('1b mp ->',s.cur,s.qty);
// 2 unit switch
p=await fresh();t=T(p);for(const c of['ק','ו'])await t(`[data-ch="${c}"]`);await t('[data-act="enter"]');await p.waitForTimeout(800);await t('[data-act="uB"]');for(const n of[2,5,0])await t(`[data-num="${n}"]`);await t('[data-act="uA"]');await t('[data-act="nbksp"]');for(const n of[4,'.',5])await t(`[data-num="${n}"]`);console.log('2 len ->',(await S(p)).len);
// 3 mortar
p=await fresh();t=T(p);for(const c of['ב','ל'])await t(`[data-ch="${c}"]`);await t('[data-act="enter"]');await p.waitForTimeout(800);for(const n of[9,0])await t(`[data-num="${n}"]`);console.log('3 label',await p.$eval('#mortarN',e=>e.textContent));await t('[data-act="mortar"]');console.log('3 lines',(await S(p)).lines);
// 4 over-stock round option
for(const n of[4,0,0])await t(`[data-num="${n}"]`);await t('[data-act="add"]');console.log('4 opts',await p.$$eval('[data-opt]',e=>e.map(x=>x.dataset.opt+':'+x.textContent.replace(/\s+/g,' ').slice(0,70))));await p.screenshot({path:'q2_over.png'});await t('[data-opt="round"]');await p.waitForTimeout(800);console.log('4 lines',(await S(p)).lines);
// 5 glove cycle
await t('[data-act="menu"]');await t('[data-mode="glove"]');for(const c of['ב','ל'])await t(`[data-ch="${c}"]`);const seen=new Set();for(let i=0;i<6;i++){seen.add(await p.$eval('.res.sel .nm',e=>e.textContent));await t('[data-act="gmore"]')}console.log('5 seen',[...seen]);await t('[data-act="menu"]');await t('[data-mode="glove"]');
// 8 free
for(let i=0;i<3;i++)await t('[data-act="bksp"]');for(const c of['ג','ר','ב'])await t(`[data-ch="${c}"]`);await t('[data-act="enter"]');await p.waitForTimeout(500);s=await S(p);console.log('8 free screen',s.screen,s.cur);await t('[data-num="3"]');await t('[data-act="add"]');await p.waitForTimeout(900);console.log('8 lines',(await S(p)).lines);
// 11 edit delete
await t('#sofar');await p.waitForTimeout(300);await t('[data-edit]',1);console.log('11 btns',await p.$$eval('[data-act="delline"],[data-act="add"]',e=>e.map(x=>x.textContent.trim())));await t('[data-act="delline"]');console.log('11 after del',(await S(p)).lines);await p.screenshot({path:'q2_rev.png'});
// 6/7 send + cancel
await t('#hold',0,800);await p.waitForTimeout(600);console.log('6 cancel present early',!!(await p.$('[data-act="cancelsend"]')));await t('[data-act="cancelsend"]');await p.waitForTimeout(2500);console.log('6 after cancel',(await S(p)).screen);
await t('#hold',0,800);await p.waitForTimeout(4500);console.log('7 done',(await S(p)).screen);await p.screenshot({path:'q2_done.png'});await t('[data-act="restart"]');console.log('7 header',await p.$eval('.hd small',e=>e.textContent));
// 9 len snap
p=await fresh();t=T(p);for(const c of['ק','ו'])await t(`[data-ch="${c}"]`);await t('[data-act="enter"]');await p.waitForTimeout(800);await t('[data-len="3"]');await p.waitForTimeout(400);const tb=await (await p.$('#tape')).boundingBox();await p.mouse.move(tb.x+150,tb.y+60);await p.mouse.down();for(let i=1;i<=6;i++){await p.mouse.move(tb.x+150-i*5,tb.y+60);await p.waitForTimeout(30)}await p.waitForTimeout(120);await p.mouse.up();await p.waitForTimeout(900);console.log('9 len',(await S(p)).len);
console.log(errs.join('\n')||'no errors');await b.close()})();
