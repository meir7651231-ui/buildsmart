const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1920,height:1080},deviceScaleFactor:2});
 const errs=[];p.on('pageerror',e=>errs.push('PE '+e.message));
 await p.goto('http://127.0.0.1:8833/film.html');await p.waitForFunction('window.filmReady===true');
 const fr=p.frames().find(f=>f.url().includes('app.html'));await fr.addScriptTag({path:__dirname+'/director.js'});
 await fr.addStyleTag({content:'#stage{transform:none!important}#restart,#sound{display:none}'});
 const out=__dirname+'/filmframes';fs.rmSync(out,{recursive:true,force:true});fs.mkdirSync(out);
 const only=process.env.ONLY?process.env.ONLY.split(',').map(Number):null;
 let i=0;while(i<3000){await p.evaluate(()=>filmAdvance(1000/30));if(!only||only.includes(i))await p.screenshot({path:`${out}/f${String(i).padStart(4,'0')}.jpg`,type:'jpeg',quality:92,scale:'css'});i++;if(await p.evaluate('window.FILM_DONE'))break}
 const slog=await fr.evaluate('SLOG');fs.writeFileSync(out+'/slog.json',JSON.stringify(slog));
 console.log('frames',i,(i/30).toFixed(1)+'s',errs.join('|')||'no errors');await b.close()})();
