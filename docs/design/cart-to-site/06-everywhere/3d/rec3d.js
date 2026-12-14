const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
 const p=await b.newPage({viewport:{width:1920,height:1080},deviceScaleFactor:1});const errs=[];p.on('pageerror',e=>errs.push(e.message));p.on('console',m=>{if(m.type()==='error')errs.push(m.text())});
 await p.goto('http://127.0.0.1:8855/scene.html');await p.waitForFunction('window.ready3d===true',null,{timeout:60000});await p.waitForTimeout(1500);
 const only=process.env.ONLY?process.env.ONLY.split(',').map(Number):null;const out=__dirname+'/f3d';fs.rmSync(out,{recursive:true,force:true});fs.mkdirSync(out);
 const N=Math.round(16*30);for(let i=0;i<=N;i++){if(only&&!only.includes(i))continue;await p.evaluate(t=>renderAt(t),i/30);await p.screenshot({path:out+'/f'+String(i).padStart(4,'0')+'.jpg',type:'jpeg',quality:93})}
 fs.writeFileSync(out+'/snd.json',JSON.stringify(await p.evaluate('SND')));console.log('3d frames',errs.join('|')||'ok');await b.close()})();
