// Render every sample: HTML/SVG → PNG; print → PDF; motion → frames; 3D → PNG + GLB
const {chromium}=require('playwright');const fs=require('fs');const path=require('path');const {execSync}=require('child_process');
const S='/home/user/buildsmart/docs/design/samples';const F='/tmp/claude-0/s/552415230352/scratchpad/frames';
const walk=d=>fs.readdirSync(d,{withFileTypes:true}).flatMap(e=>e.isDirectory()?(e.name.startsWith('_')||e.name==='icons'?[]:walk(path.join(d,e.name))):[path.join(d,e.name)]);
const PRINT=/15-print\/.*\.html$/, SPECIAL=/(fab-dial|add-to-cart|lottie-preview|pallet-scene|concrete-shader)\.html$/;
(async()=>{const b=await chromium.launch({args:['--allow-file-access-from-files','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const log=[];const only=process.argv[2];
for(const f of walk(S)){ if(only&&!f.includes(only))continue;
 const out=f.replace(/\.(html|svg)$/,'.png');
 try{
 if(f.endsWith('.svg')){const t=fs.readFileSync(f,'utf8');const m=t.match(/viewBox="0 0 ([\d.]+) ([\d.]+)"/)||t.match(/width="(\d+)" height="(\d+)"/);let W=m?+m[1]:400,H=m?+m[2]:400;const sc=Math.max(1,Math.min(4,800/Math.max(W,H)));
   const p=await b.newPage({viewport:{width:Math.round(W*sc),height:Math.round(H*sc)}});
   const tmp=path.join(F,'svgwrap.html');fs.mkdirSync(F,{recursive:true});fs.writeFileSync(tmp,`<html><head><link rel="stylesheet" href="file://${S}/_shared/bs.css"></head><body style="margin:0;background:#fff"><img src="file://${f}" style="width:${Math.round(W*sc)}px;height:${Math.round(H*sc)}px;display:block"></body></html>`);await p.goto('file://'+tmp);await p.waitForTimeout(300);await p.screenshot({path:out});await p.close();log.push(['svg',f]);continue;}
 if(!f.endsWith('.html'))continue;
 if(PRINT.test(f)){const p=await b.newPage();await p.goto('file://'+f);await p.waitForTimeout(400);const pdf=f.replace('.html','.pdf');await p.pdf({path:pdf,preferCSSPageSize:true,printBackground:true});await p.close();
   execSync(`pdftoppm -png -r 110 -singlefile "${pdf}" "${pdf.replace('.pdf','')}"`);log.push(['pdf',pdf]);continue;}
 if(SPECIAL.test(f)){
   const name=path.basename(f,'.html');const dir=path.join(F,name);fs.mkdirSync(dir,{recursive:true});
   if(/fab-dial|add-to-cart/.test(f)){const vp=name==='fab-dial'?{width:390,height:560}:{width:360,height:200};const p=await b.newPage({viewport:vp,deviceScaleFactor:1});await p.goto('file://'+f);await p.waitForTimeout(200);
     const N=name==='fab-dial'?36:42,dur=name==='fab-dial'?0.9:1.4;
     for(let i=0;i<N;i++){const t=i/(N-1)*dur*1000;await p.evaluate(t=>document.getAnimations().forEach(a=>{a.pause();a.currentTime=t}),t);await p.screenshot({path:`${dir}/f${String(i).padStart(3,'0')}.png`});}
     await p.screenshot({path:out});await p.close();
     execSync(`ffmpeg -y -loglevel error -framerate 30 -i ${dir}/f%03d.png -pix_fmt yuv420p -vf "pad=ceil(iw/2)*2:ceil(ih/2)*2" ${f.replace('.html','.mp4')}`);
     execSync(`ffmpeg -y -loglevel error -framerate 30 -i ${dir}/f%03d.png -vf "split[a][b];[a]palettegen[p];[b][p]paletteuse" ${f.replace('.html','.gif')}`);
     execSync(`ffmpeg -y -loglevel error -i ${dir}/f%03d.png -vf "select='not(mod(n\\,6))',scale=iw/2:-1,tile=6x1" -frames:v 1 ${f.replace('.html','-strip.png')}`);log.push(['motion',f]);continue;}
   if(/lottie/.test(f)){const p=await b.newPage({viewport:{width:200,height:200}});await p.goto('file://'+f);await p.waitForFunction('window.ready',{timeout:20000});
     for(let i=0;i<60;i+=6){await p.evaluate(i=>anim.goToAndStop(i,true),i);await p.screenshot({path:`${dir}/l${String(i).padStart(3,'0')}.png`});}
     await p.evaluate(()=>anim.goToAndStop(20,true));await p.screenshot({path:out});await p.close();
     execSync(`ffmpeg -y -loglevel error -pattern_type glob -i '${dir}/l*.png' -vf tile=10x1 -frames:v 1 ${f.replace('.html','-strip.png')}`);log.push(['lottie',f]);continue;}
   if(/pallet-scene/.test(f)){const p=await b.newPage({viewport:{width:900,height:600}});const errs=[];p.on('pageerror',e=>errs.push(String(e)));await p.goto('file://'+f);
     await p.waitForFunction('window.done',{timeout:30000});await p.waitForFunction('window.glb||window.glbErr',{timeout:30000});
     const glb=await p.evaluate('window.glb');if(glb)fs.writeFileSync(f.replace('-scene.html','.glb'),Buffer.from(glb,'base64'));
     await p.screenshot({path:out});await p.close();log.push(['3d',f,errs.join(';')]);continue;}
   if(/shader/.test(f)){const p=await b.newPage({viewport:{width:900,height:500}});const errs=[];p.on('pageerror',e=>errs.push(String(e)));await p.goto('file://'+f);await p.waitForFunction('window.done',{timeout:20000});await p.screenshot({path:out});await p.close();log.push(['shader',f,errs.join(';')]);continue;}
 }
 const p=await b.newPage({viewport:{width:1200,height:800}});await p.goto('file://'+f);if(/menu-ia/.test(f))await p.waitForFunction('window.done',{timeout:20000});await p.waitForTimeout(400);
 const r=await p.evaluate(()=>{const b=document.body,cs=getComputedStyle(b);let L=1e9,T=1e9,R=-1e9,B=-1e9;for(const c of b.children){if(c.tagName==='SCRIPT'||c.tagName==='STYLE')continue;const q=c.getBoundingClientRect();if(!q.width)continue;L=Math.min(L,q.left);T=Math.min(T,q.top);R=Math.max(R,q.right);B=Math.max(B,q.bottom);}
  const pl=parseFloat(cs.paddingLeft),pr=parseFloat(cs.paddingRight),pt=parseFloat(cs.paddingTop),pb=parseFloat(cs.paddingBottom);return {x:Math.max(0,L-pl),y:Math.max(0,T-pt),w:R-L+pl+pr,h:B-T+pt+pb}});
 await p.setViewportSize({width:Math.max(1200,Math.ceil(r.x+r.w)),height:Math.min(4000,Math.ceil(r.y+r.h)+10)});await p.waitForTimeout(150);
 await p.screenshot({path:out,clip:{x:r.x,y:r.y,width:Math.min(r.w,2400),height:Math.min(r.h,3990)}});await p.close();log.push(['html',f]);
 }catch(e){log.push(['ERR',f,String(e).slice(0,300)]);}
}
await b.close();for(const l of log)console.log(l.join(' | ').replace(S+'/',''));})();
