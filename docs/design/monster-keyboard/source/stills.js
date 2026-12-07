const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const p=await b.newPage({viewport:{width:390,height:844},deviceScaleFactor:+(process.env.DSF||1)});
const errs=[];p.on('pageerror',e=>errs.push(e.message));p.on('console',m=>{if(m.type()==='error')errs.push(m.text())});
await p.goto('http://localhost:8799/index.html');await p.waitForFunction('window.ready===true',null,{timeout:60000});
const ts=process.argv.slice(2).map(Number);
for(const t of ts){const s=Date.now();await p.evaluate(t=>render(t),t);await p.screenshot({path:`s_${t}.png`});console.log(t,Date.now()-s,'ms')}
console.log(errs.join('\n'));await b.close()})();
