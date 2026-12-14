const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch();const DSF=+(process.env.DSF||1);const p=await b.newPage({viewport:{width:390,height:844},deviceScaleFactor:DSF});
const errs=[];p.on('pageerror',e=>errs.push('PE '+e.message));p.on('console',m=>console.log('C',m.text()));
await p.goto('file://'+__dirname+'/app.html?rec');await p.waitForFunction('window.ready===true');
await p.addScriptTag({path:__dirname+'/director.js'});
await p.evaluate(()=>{window.clockT=0;director()});
const out=process.env.OUT||'rf';fs.rmSync(out,{recursive:true,force:true});fs.mkdirSync(out);
const every=+(process.env.EVERY||1);let i=0;
while(i<3000){await p.evaluate(()=>__advance(1000/30));const done=await p.evaluate('window.DONE===true');if(i%every===0)await p.screenshot({path:`${out}/f${String(i).padStart(4,'0')}.jpg`,type:'jpeg',quality:92});i++;if(done)break}
fs.writeFileSync(out+'/slog.json',JSON.stringify(await p.evaluate('SLOG')));
console.log('frames',i,errs.join('\n'));await b.close()})();
