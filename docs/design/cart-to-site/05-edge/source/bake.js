const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:2200,height:1360},deviceScaleFactor:1});
await p.goto('http://127.0.0.1:8833/film_live.html');await p.waitForTimeout(1500);
await p.addStyleTag({content:'html,body{width:2200px!important;height:1360px!important;background:transparent!important}#world>*:not(.L){display:none!important}.L{inset:0!important}'});
for(const id of ['L0','L1','L2','L3','L4','L5']){await p.evaluate(id=>{document.querySelectorAll('.L').forEach(l=>l.style.display=l.id===id?'block':'none')},id);await p.waitForTimeout(300);await p.screenshot({path:__dirname+'/'+id+'.png',omitBackground:true})}
// grain tile
await p.setContent('<html><body style="margin:0;background:transparent"><svg width="1024" height="1024"><filter id="g"><feTurbulence type="fractalNoise" baseFrequency=".95" numOctaves="2" seed="3" stitchTiles="stitch"/><feColorMatrix type="saturate" values="0"/></filter><rect width="100%" height="100%" filter="url(#g)"/></svg></body></html>');
await p.setViewportSize({width:1024,height:1024});await p.screenshot({path:__dirname+'/grain.png'});await b.close();console.log('baked')})();
