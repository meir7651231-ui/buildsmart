// Builds the 3D textures from the real design: the A5 original (minus the last stamp), the stamp decal, and the two NCR copies.
const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch();
 const p=await b.newPage({viewport:{width:2000,height:1400},deviceScaleFactor:2});
 await p.goto('http://127.0.0.1:8844/touch.html');await p.waitForFunction('window.done===true');await p.waitForTimeout(500);
 const info=await p.evaluate(()=>{const pdf=document.getElementById('pdf');pdf.style.boxShadow='none';pdf.style.borderRadius='0';
  const st=pdf.querySelectorAll('.stamp');const last=st[st.length-1];const R=pdf.getBoundingClientRect(),r=last.getBoundingClientRect();last.style.visibility='hidden';
  return {u:(r.left+r.width/2-R.left)/R.width,v:(r.top+r.height/2-R.top)/R.height,s:r.width/R.width}});
 fs.writeFileSync(__dirname+'/decal.json',JSON.stringify(info));
 await (await p.$('#pdf')).screenshot({path:__dirname+'/sheet.png'});
 // decal: the "signed" stamp alone, transparent
 await p.evaluate(()=>{const svg=stampSVG('נחתמה','חוסר 12','#b23a12',RINGS.signed,99);const defs=document.querySelector('body>svg').outerHTML;document.body.innerHTML=defs+'<div id="dc" style="position:fixed;left:0;top:0;width:256px;height:256px;background:transparent">'+svg+'</div>';document.body.style.background='transparent';document.documentElement.style.background='transparent'});
 await p.waitForTimeout(300);await (await p.$('#dc')).screenshot({path:__dirname+'/decal.png',omitBackground:true});
 // NCR copies
 for(const [id,bg,t1,t2] of [['copyY','#f1e4a0','העתק ספק','מחירים וחוסר'],['copyP','#eccdcf','העתק נהג','כמויות']]){
  await p.setContent(`<!doctype html><html dir="rtl"><head><style>@font-face{font-family:Heebo;src:url(http://127.0.0.1:8844/Heebo.ttf);font-weight:100 900}@font-face{font-family:Mono;src:url(http://127.0.0.1:8844/Mono.ttf)}body{margin:0}</style></head><body>
  <div id="c" style="width:560px;height:794px;background:linear-gradient(rgba(0,0,0,0),rgba(0,0,0,0)),${bg};position:relative;font-family:Heebo;color:#2a3a6a;padding:34px 36px;box-sizing:border-box">
   <div style="position:absolute;inset:0;background:url(http://127.0.0.1:8844/grain.png);opacity:.08;mix-blend-mode:multiply"></div>
   <div style="font-family:Mono;font-size:13px;opacity:.7">№ 24-0871 · 08.12.26</div>
   <div style="font-size:38px;font-weight:900;opacity:.85;border-bottom:3px solid #2a3a6a;padding-bottom:10px">${t1} <span style="font-size:22px;font-weight:700">· ${t2}</span></div>
   ${Array.from({length:18},(_,i)=>`<div style="height:10px;border-radius:5px;background:#2a3a6a;opacity:.16;margin:22px 0 0 auto;width:${50+((i*37)%45)}%"></div>`).join('')}
   <div style="position:absolute;bottom:26px;left:36px;right:36px;display:flex;justify-content:space-between;font-size:12px;font-weight:700;opacity:.6"><span>${t1}</span><span>BuildSmart</span></div>
  </div></body></html>`);await p.waitForTimeout(400);
  await (await p.$('#c')).screenshot({path:__dirname+'/'+id+'.png'})}
 console.log('textures',JSON.stringify(info));await b.close()})();
