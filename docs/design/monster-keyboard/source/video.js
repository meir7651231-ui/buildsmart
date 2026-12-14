const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const p=await b.newPage({viewport:{width:390,height:844},deviceScaleFactor:1080/390});
await p.goto('http://localhost:8799/index.html');await p.waitForFunction('window.ready===true',null,{timeout:60000});
fs.mkdirSync('frames',{recursive:true});const FPS=30,T=28.5;
for(let i=0;i<Math.round(T*FPS);i++){await p.evaluate(t=>render(t),i/FPS);await p.screenshot({path:`frames/f${String(i).padStart(4,'0')}.jpg`,type:'jpeg',quality:92});if(i%60===0)console.log(i)}
await b.close()})();
