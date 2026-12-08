const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:390,height:844},deviceScaleFactor:+(process.env.DSF||1)});
for(const q of process.argv.slice(2)){await p.goto('file://'+__dirname+'/'+(process.env.F||'kb.html')+'?'+q);await p.evaluate(()=>document.fonts.ready);await p.waitForTimeout(150);await p.screenshot({path:'o_'+q.replace(/[^a-z0-9]/gi,'_')+'.png'})}
await b.close()})();
