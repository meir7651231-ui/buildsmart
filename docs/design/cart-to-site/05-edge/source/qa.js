// Walks the whole flow in LIVE mode with real pointer input; asserts state + money at each step.
const {chromium}=require('playwright');
(async()=>{
 const b=await chromium.launch();const p=await b.newPage({viewport:{width:430,height:900},deviceScaleFactor:1});
 const errs=[];p.on('pageerror',e=>errs.push('PE '+e.message));p.on('console',m=>{if(m.type()==='error')errs.push('CE '+m.text());else if(/SF|SEND/.test(m.text()))console.log(m.text())});
 await p.goto('file://'+__dirname+'/app.html');await p.waitForFunction('window.ready===true');
 const fails=[];const ok=(c,m)=>{if(!c)fails.push(m);console.log((c?'PASS ':'FAIL ')+m)};
 const txt=async s=>(await p.locator(s).first().innerText()).trim();
 const shot=async n=>p.screenshot({path:__dirname+'/qa_'+n+'.png'});
 const S=()=>p.evaluate('APP.S');
 // 1 draft
 ok((await txt('#totV'))==='₪334','draft known total ₪334');
 ok((await p.locator('.tbd').count())===3,'3 lines "הספק ימלא" (incl. crane)');
 ok(!(await p.locator('#sheet').innerText()).includes('₪0'),'no ₪0 anywhere');
 await shot('1_draft');
 // 2 destination: switch to forklift -> crane line disappears; back to crane
 await p.locator('[data-act="dest"]').first().click();await p.waitForTimeout(600);
 ok((await S()).screen==='dest','opened destination');
 await p.locator('[data-set="unload:forklift"]').click();await p.waitForTimeout(100);
 await p.locator('[data-set="unload:crane"]').click();await p.waitForTimeout(100);
 await p.locator('[data-set="mode:pickup"]').click();await p.waitForTimeout(100);
 ok((await p.locator('.field').count())===0,'pickup hides all destination fields');
 await p.locator('[data-set="mode:deliver"]').click();await p.waitForTimeout(100);
 await shot('2_dest');
 await p.locator('[data-act="back"]').click();await p.waitForTimeout(600);
 // hold: short tap must open confirm, not send
 const hb=await p.locator('#hold').boundingBox();
 await p.mouse.move(hb.x+hb.width/2,hb.y+hb.height/2);await p.mouse.down();await p.waitForTimeout(60);await p.mouse.up();await p.waitForTimeout(400);
 ok((await S()).no===null,'short tap does not send');
 ok(await p.locator('#modal [data-act="sendNow"]').isVisible(),'short tap opens confirm sheet (a11y alternative)');
 await p.locator('#modal [data-act="closeModal"]').click();await p.waitForTimeout(400);
 // real hold 900ms sends
 await p.mouse.move(hb.x+hb.width/2,hb.y+hb.height/2);await p.mouse.down();await p.waitForTimeout(950);await p.mouse.up();
 await p.waitForTimeout(500);await shot('3_stamp');
 await p.waitForFunction("APP.S.screen==='quote' && APP.S.filling===true",null,{timeout:8000});
 ok(await p.locator('[data-act="approve"]').isDisabled(),'approve disabled while supplier is still writing');
 await p.waitForFunction("APP.S.screen==='quote' && !APP.S.filling && document.querySelector('#diff') && getComputedStyle(document.querySelector('#diff')).opacity==='1'",null,{timeout:15000});
 await p.waitForTimeout(300);
 ok((await txt('#totV'))==='₪1,690','quote total ₪1,690');
 ok((await p.locator('.sup.ink').count())===3,'supplier wrote 3 values in blue');
 ok((await txt('#diff')).includes('+₪1,356'),'diff +₪1,356');
 await p.locator('.ln').nth(3).screenshot({path:__dirname+'/z4.png'});console.log(await p.evaluate(()=>{const i=document.querySelector('[data-ink=crane]');return i.outerHTML+' '+JSON.stringify(i.getBoundingClientRect())}));console.log('before',await txt('#totV'));await shot('4_quote');console.log('after',await txt('#totV'));
 await p.locator('[data-act="approve"]').click();
 await p.waitForFunction("APP.S.screen==='route'",null,{timeout:8000});await p.waitForTimeout(2900);
 ok(+(await txt('#etaM'))<22,'ETA counts down');
 ok(+(await txt('#etaM'))===40-+(await txt('#clock')).split(':')[1],'ETA minutes = 09:40 − clock (honest)');
 ok(await p.evaluate(()=>{const a=document.querySelector('.nol').getBoundingClientRect(),b=document.querySelector('#marks').getBoundingClientRect();return a.right<=b.left||a.left>=b.right||a.bottom<=b.top||a.top>=b.bottom}),'stamp never covers the document number');
 await shot('5_route');
 await p.locator('[data-act="recv"]').click();await p.waitForFunction("APP.S.screen==='recv'");await p.waitForTimeout(500);
 ok(await p.locator('[data-act="allok"]').isVisible(),'"all arrived" offered when no gap');
 // press-and-hold minus on blocks: 120 -> 108
 const m=await p.locator('[data-dec="block"]').boundingBox();
 await p.mouse.move(m.x+m.width/2,m.y+m.height/2);await p.mouse.down();
 for(let i=0;i<60;i++){await p.waitForTimeout(40);if((await S()).recv.block<=108)break}
 await p.mouse.up();let v=(await S()).recv.block;
 while(v<108){await p.locator('[data-inc="block"]').click();v=(await S()).recv.block}
 while(v>108){await p.locator('[data-dec="block"]').click();v=(await S()).recv.block}
 ok(v===108,'counted 108 blocks');
 ok(await p.locator('[data-act="reset"]').isVisible(),'gap replaces "all arrived" with "reset count"');
 ok((await txt('[data-act="sign"]')).includes('12'),'CTA says 12 missing');
 await shot('6_recv');
 await p.locator('[data-act="sign"]').click();await p.waitForTimeout(500);
 const draw=async()=>{const pb=await p.locator('#pad').boundingBox();await p.mouse.move(pb.x+40,pb.y+100);await p.mouse.down();
  for(let i=0;i<30;i++){await p.mouse.move(pb.x+40+i*9,pb.y+100-Math.sin(i/3)*30)}await p.mouse.up()};
 await draw();await shot('7_sign');await p.locator('#modal [data-act="sigOk"]').click();await p.waitForTimeout(300);
 await draw();await p.locator('#modal [data-act="sigOk"]').click();
 await p.waitForFunction("APP.S.screen==='rsigned'",null,{timeout:8000});await p.waitForTimeout(600);
 ok(!(await p.locator('#sheet').innerText()).includes('₪'),'receiver side shows no money');await shot('7b_rsigned');
 await p.waitForFunction("APP.S.screen==='signed'",null,{timeout:25000});await p.waitForTimeout(800);
 ok((await p.locator('.dock .v').innerText()).trim()==='₪1,576','charged ₪1,576 after shortage');
 ok((await p.locator('#sheet').innerText()).includes('24-0871/1'),'supplement 24-0871/1 opened');
 await shot('8_signed');
 await p.locator('[data-res="credit"]').click();await p.waitForTimeout(200);
 ok(!(await p.locator('#sheet').innerText()).includes('24-0871/1'),'credit removes supplement');
 ok((await p.locator('#sheet').innerText()).includes('−₪114'),'credit shows −₪114');
 await p.waitForFunction("APP.S.online===true",null,{timeout:8000});
 ok((await txt('#sync')).includes('סונכרן'),'sync chip turns to synced');
 await shot('9_credit_synced');
 ok(errs.length===0,'no console/page errors '+errs.join(' | '));
 console.log(fails.length?`\n${fails.length} FAILED`:'\nALL PASS');await b.close();process.exit(fails.length?1:0)})();
