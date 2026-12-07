const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:390,height:844},deviceScaleFactor:1080/390});
await p.goto('file://'+__dirname+'/film.html');await p.waitForFunction('window.ready===true');await p.evaluate(()=>document.fonts.ready);
fs.rmSync('ff',{recursive:true,force:true});fs.mkdirSync('ff');
for(let i=0;i<Math.round(15.2*30);i++){await p.evaluate(t=>render(t),i/30);await p.screenshot({path:`ff/f${String(i).padStart(4,'0')}.jpg`,type:'jpeg',quality:93})}
await b.close();console.log('done')})();
