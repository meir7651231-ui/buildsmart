// Deterministic frame capture: advances the app clock 1/30s per frame (no wall-clock dependence).
const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch();const DSF=+(process.env.DSF||2);
 const p=await b.newPage({viewport:{width:390,height:844},deviceScaleFactor:DSF});
 const errs=[];p.on('pageerror',e=>errs.push('PE '+e.message));p.on('console',m=>{if(m.type()==='error'||/missing/.test(m.text()))errs.push(m.text())});
 await p.goto('file://'+__dirname+'/app.html?rec');await p.waitForFunction('window.ready===true');
 await p.addStyleTag({content:'body{background:#191510}#stage{transform:none!important}'});
 await p.addScriptTag({path:__dirname+'/director.js'});
 await p.evaluate(()=>{window.DONE=false;director()});
 const out=process.env.OUT||__dirname+'/frames';fs.rmSync(out,{recursive:true,force:true});fs.mkdirSync(out);
 let i=0;while(i<3600){await p.evaluate(()=>__advance(1000/30));if(i%1===0)await p.screenshot({path:`${out}/f${String(i).padStart(4,'0')}.jpg`,type:'jpeg',quality:90});i++;if(await p.evaluate('window.DONE===true'))break}
 fs.writeFileSync(out+'/slog.json',JSON.stringify(await p.evaluate('SLOG')));
 console.log('frames',i,'seconds',(i/30).toFixed(1),errs.length?'ERR '+errs.join(' | '):'no errors');await b.close()})();
