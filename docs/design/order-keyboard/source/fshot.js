const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:390,height:844},deviceScaleFactor:+(process.env.DSF||1)});
const errs=[];p.on('pageerror',e=>errs.push(e.message));
await p.goto('file://'+__dirname+'/film.html');await p.waitForFunction('window.ready===true');await p.evaluate(()=>document.fonts.ready);
for(const t of process.argv.slice(2).map(Number)){await p.evaluate(t=>render(t),t);await p.screenshot({path:`f_${t}.png`})}
console.log(errs.join('\n'));await b.close()})();
