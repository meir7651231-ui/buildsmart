# Group 3: motion, 3D, shader, print, app-store, marketing (HTML sources; rendered by render.js)
import os, json
S='/home/user/buildsmart/docs/design/samples'
def w(rel, txt):
    p=os.path.join(S,rel); os.makedirs(os.path.dirname(p),exist_ok=True); open(p,'w',encoding='utf-8').write(txt); print('wrote',rel)
HEAD=lambda t,x='':f'<!doctype html><html lang="he" dir="rtl"><head><meta charset="utf-8"><title>{t}</title><link rel="stylesheet" href="../_shared/bs.css"><style>{x}</style></head>'

# ---- motion: FAB speed-dial opening (the app's real pattern) ----
items=[('📦','הזמנות'),('🛒','הסל'),('📷','ברקוד'),('🎤','קולי')]
icons=['<path d="M3 7l9-4 9 4v10l-9 4-9-4z"/>','<path d="M3 4h2l2 11h11l2-8H6"/>','<path d="M4 7V4h3M17 4h3v3M20 17v3h-3M7 20H4v-3M7 12h10"/>','<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0 0 14 0"/>']
bub=''.join(f'<div class="it" style="--i:{i}"><span class="lb">{l}</span><span class="bb"><svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="#1A1A1A" stroke-width="1.8" stroke-linecap="round">{icons[i]}</svg></span></div>' for i,(_,l) in enumerate(items))
w('07-motion/fab-dial.html', HEAD('FAB dial','''body{width:390px;height:560px;position:relative;background:#FAFAFA;overflow:hidden}
.scrim{position:absolute;inset:0;background:#141009;opacity:0;animation:sc .5s ease-out .05s forwards}
.fab{position:absolute;left:24px;bottom:24px;width:64px;height:64px;border-radius:50%;background:#F26B1D;display:grid;place-items:center;box-shadow:0 8px 20px rgba(242,107,29,.4);animation:rot .45s cubic-bezier(.2,.8,.2,1) forwards}
.it{position:absolute;left:28px;bottom:calc(104px + var(--i)*68px);display:flex;align-items:center;gap:12px;flex-direction:row-reverse;opacity:0;transform:translateY(24px) scale(.6);animation:pop .42s cubic-bezier(.2,1.4,.4,1) forwards;animation-delay:calc(.08s + var(--i)*.07s)}
.bb{width:56px;height:56px;border-radius:50%;background:#fff;display:grid;place-items:center;box-shadow:0 4px 12px rgba(0,0,0,.18)}
.lb{background:#fff;padding:6px 12px;border-radius:10px;font-weight:700;font-size:15px}
@keyframes pop{to{opacity:1;transform:none}}@keyframes sc{to{opacity:.45}}@keyframes rot{to{transform:rotate(135deg)}}
@media (prefers-reduced-motion:reduce){*{animation-duration:1ms!important;animation-delay:0s!important}}''')+f'''<body><div class="scrim"></div>{bub}<div class="fab" aria-label="פתח תפריט"><svg width="28" height="28" viewBox="0 0 24 24" stroke="#fff" stroke-width="2.4" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg></div></body></html>''')

w('07-motion/add-to-cart.html', HEAD('micro','''body{width:360px;height:200px;display:grid;place-items:center;background:#FAFAFA}
.b{width:260px;height:56px;border-radius:14px;background:#F26B1D;color:#fff;font:800 18px Heebo;display:grid;place-items:center;position:relative;overflow:hidden;animation:bg 1.4s forwards}
.t1{animation:out .3s .3s forwards}.ck{position:absolute;inset:0;display:grid;place-items:center;opacity:0;animation:in .3s .6s forwards}
.ck path{stroke-dasharray:30;stroke-dashoffset:30;animation:dr .4s .7s forwards}
@keyframes bg{40%{background:#F26B1D}60%,100%{background:#1F9D57}}@keyframes out{to{opacity:0;transform:translateY(-20px)}}@keyframes in{to{opacity:1}}@keyframes dr{to{stroke-dashoffset:0}}''')+'''<body><div class="b" role="status"><span class="t1">הוסף לסל · ₪394.80</span><span class="ck"><svg width="34" height="34" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round"><path d="M5 12l5 5 9-10"/></svg></span></div></body></html>''')

# Lottie JSON written by hand: spinning gear-like loader (brand colour), 60 frames @30fps
def ring_layer(nm, ind, rot_from, rot_to, color, rad):
    return {"ddd":0,"ind":ind,"ty":4,"nm":nm,"sr":1,"ks":{"o":{"a":0,"k":100},"r":{"a":1,"k":[{"t":0,"s":[rot_from],"i":{"x":[0.4],"y":[1]},"o":{"x":[0.6],"y":[0]}},{"t":60,"s":[rot_to]}]},"p":{"a":0,"k":[100,100,0]},"a":{"a":0,"k":[0,0,0]},"s":{"a":0,"k":[100,100,100]}},
            "ao":0,"shapes":[{"ty":"gr","it":[{"ty":"el","p":{"a":0,"k":[0,0]},"s":{"a":0,"k":[rad,rad]}},
            {"ty":"st","c":{"a":0,"k":color},"o":{"a":0,"k":100},"w":{"a":0,"k":14},"lc":2,"lj":2,"d":[{"n":"d","nm":"dash","v":{"a":0,"k":rad*0.6}},{"n":"g","nm":"gap","v":{"a":0,"k":rad*0.9}}]},
            {"ty":"tr","p":{"a":0,"k":[0,0]},"a":{"a":0,"k":[0,0]},"s":{"a":0,"k":[100,100]},"r":{"a":0,"k":0},"o":{"a":0,"k":100}}]}],"ip":0,"op":60,"st":0,"bm":0}
lottie={"v":"5.7.4","fr":30,"ip":0,"op":60,"w":200,"h":200,"nm":"bs-loader","ddd":0,"assets":[],
 "layers":[ring_layer("outer",1,0,360,[0.949,0.42,0.114,1],140), ring_layer("inner",2,0,-360,[0.102,0.102,0.102,1],80)]}
w('07-motion/loader.lottie.json', json.dumps(lottie))
w('07-motion/lottie-preview.html', '<!doctype html><html><head><meta charset="utf-8"><script src="https://cdn.jsdelivr.net/npm/lottie-web@5.12.2/build/player/lottie.min.js"></script></head><body style="margin:0;width:200px;height:200px;background:#FAFAFA"><div id="a" style="width:200px;height:200px"></div><script>fetch("loader.lottie.json").then(r=>r.json()).catch(()=>window.__L).then(d=>{window.anim=lottie.loadAnimation({container:document.getElementById("a"),renderer:"svg",loop:true,autoplay:false,animationData:d});window.ready=1});</script></body></html>')

# ---- 3D: three.js procedural scene + GLB export ----
w('08-3d/pallet-scene.html', '''<!doctype html><html><head><meta charset="utf-8"><style>body{margin:0;background:#FFF6EE}</style>
<script type="importmap">{"imports":{"three":"https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.js","three/addons/":"https://cdn.jsdelivr.net/npm/three@0.160.0/examples/jsm/"}}</script></head><body>
<script type="module">
import * as THREE from 'three'; import {GLTFExporter} from 'three/addons/exporters/GLTFExporter.js';
const W=900,H=600,r=new THREE.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});r.setSize(W,H);r.shadowMap.enabled=true;document.body.appendChild(r.domElement);
const s=new THREE.Scene();s.background=new THREE.Color('#FFF6EE');const c=new THREE.PerspectiveCamera(35,W/H,.1,100);c.position.set(7,6,8);c.lookAt(0,1,0);
s.add(new THREE.HemisphereLight(0xffffff,0xd9c7b0,1.1));const d=new THREE.DirectionalLight(0xffffff,2.2);d.position.set(5,9,4);d.castShadow=true;d.shadow.mapSize.set(2048,2048);s.add(d);
const g=new THREE.Mesh(new THREE.PlaneGeometry(30,30),new THREE.MeshStandardMaterial({color:'#EDE3D6'}));g.rotation.x=-Math.PI/2;g.receiveShadow=true;s.add(g);
const root=new THREE.Group();root.name='buildsmart-pallet';s.add(root);
const pal=new THREE.Mesh(new THREE.BoxGeometry(3.2,.18,2.2),new THREE.MeshStandardMaterial({color:'#B98E62',roughness:.9}));pal.position.y=.09;pal.castShadow=true;root.add(pal);
const bm=new THREE.MeshStandardMaterial({color:'#F26B1D',roughness:.75}),bg=new THREE.BoxGeometry(.74,.38,1.02);
for(let l=0;l<4;l++)for(let i=0;i<4;i++)for(let j=0;j<2;j++){const b=new THREE.Mesh(bg,bm);b.position.set(-1.17+i*.78,.39+l*.4,-.53+j*1.06);b.castShadow=true;b.receiveShadow=true;root.add(b);}
const sm=new THREE.MeshStandardMaterial({color:'#F4EEE4',roughness:1});for(let k=0;k<5;k++){const sg=new THREE.Mesh(new THREE.CapsuleGeometry(.32,.7,6,12),sm);sg.rotation.z=Math.PI/2;sg.scale.set(1,1,.55);sg.position.set(2.6,.2+(k>2?.36:0),-.9+(k%3)*.62);sg.castShadow=true;root.add(sg);}
r.render(s,c);window.done=1;
new GLTFExporter().parse(root,b=>{const u=new Uint8Array(b);let t='';for(let i=0;i<u.length;i++)t+=String.fromCharCode(u[i]);window.glb=btoa(t);},e=>{window.glbErr=String(e)},{binary:true});
</script></body></html>''')
w('08-3d/blender_pallet.py', '''# Blender (bpy) script — builds the same pallet scene natively in Blender and renders it.
# Run:  blender -b -P blender_pallet.py   (Blender not installed in the session container → NOT executed here)
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new("brick"); mat.diffuse_color = (0.949, 0.42, 0.114, 1)
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.09)); p = bpy.context.object; p.scale = (3.2, 2.2, 0.18)
for l in range(4):
    for i in range(4):
        for j in range(2):
            bpy.ops.mesh.primitive_cube_add(size=1, location=(-1.17 + i*0.78, -0.53 + j*1.06, 0.39 + l*0.4))
            b = bpy.context.object; b.scale = (0.74, 1.02, 0.38); b.data.materials.append(mat)
bpy.ops.object.camera_add(location=(7, -8, 6), rotation=(1.1, 0, 0.72)); bpy.context.scene.camera = bpy.context.object
bpy.ops.object.light_add(type="SUN", location=(5, -4, 9))
bpy.context.scene.render.filepath = "//pallet_blender.png"; bpy.ops.render.render(write_still=True)
''')

# ---- shader / GLSL ----
w('09-generative/concrete-shader.html', '''<!doctype html><html><head><meta charset="utf-8"><style>body{margin:0}</style></head><body><canvas id="c" width="900" height="500"></canvas>
<script id="fs" type="x-shader/x-fragment">precision highp float;uniform vec2 R;uniform float T;
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float v=0.,a=.5;for(int k=0;k<6;k++){v+=a*n(p);p*=2.03;a*=.5;}return v;}
void main(){vec2 uv=gl_FragCoord.xy/R;vec2 p=uv*vec2(R.x/R.y,1.)*6.;
float c=fbm(p)*.55+fbm(p*4.+3.)*.25;vec3 col=mix(vec3(.55,.53,.5),vec3(.82,.8,.76),c);
float pores=smoothstep(.72,.75,n(p*18.));col-=pores*.12;
float sweep=smoothstep(.0,.9,1.-abs(uv.y-.5-.25*sin(uv.x*3.+T))*3.);col=mix(col,vec3(.949,.42,.114),sweep*.55);
gl_FragColor=vec4(col,1.);}</script>
<script>const c=document.getElementById('c'),g=c.getContext('webgl',{preserveDrawingBuffer:true});
const sh=(t,s)=>{const x=g.createShader(t);g.shaderSource(x,s);g.compileShader(x);if(!g.getShaderParameter(x,g.COMPILE_STATUS))throw g.getShaderInfoLog(x);return x};
const pr=g.createProgram();g.attachShader(pr,sh(g.VERTEX_SHADER,'attribute vec2 a;void main(){gl_Position=vec4(a,0,1);}'));g.attachShader(pr,sh(g.FRAGMENT_SHADER,document.getElementById('fs').textContent));g.linkProgram(pr);g.useProgram(pr);
const b=g.createBuffer();g.bindBuffer(g.ARRAY_BUFFER,b);g.bufferData(g.ARRAY_BUFFER,new Float32Array([-1,-1,1,-1,-1,1,1,1]),g.STATIC_DRAW);const l=g.getAttribLocation(pr,'a');g.enableVertexAttribArray(l);g.vertexAttribPointer(l,2,g.FLOAT,false,0,0);
g.uniform2f(g.getUniformLocation(pr,'R'),900,500);g.uniform1f(g.getUniformLocation(pr,'T'),1.2);g.drawArrays(g.TRIANGLE_STRIP,0,4);window.done=1;</script></body></html>''')

# ---- print (PDF via Chromium page.pdf; Hebrew shaping by the browser) ----
w('15-print/business-card.html', HEAD('כרטיס ביקור','''@page{size:96mm 56mm;margin:0}html,body{width:96mm;height:56mm}
body{background:#141009;color:#F4EEE4;position:relative;overflow:hidden}
.safe{position:absolute;inset:6mm;display:grid;grid-template-columns:1fr auto;gap:4mm;align-content:space-between}
.bleed{position:absolute;inset:3mm;outline:.2mm dashed rgba(255,255,255,.25)}''')+'''<body><div class="bleed"></div><div class="safe">
<div><div style="font-weight:900;font-size:16pt;line-height:1">יוסי לוי</div><div style="font-size:8.5pt;color:#F26B1D;font-weight:700;margin-top:1mm">מנהל תיק לקוחות · קבלנים</div></div>
<img src="../01-vector/app-icon.svg" style="width:13mm;height:13mm">
<div style="font-size:8pt;line-height:1.55;direction:rtl">050-555-0123<br>yossi@example.com<br>buildsmart.example · אזור התעשייה, לוד</div>
<img src="../17-codes/qr-product.svg" style="width:15mm;height:15mm;background:#fff;padding:1mm;border-radius:1mm"></div></body></html>''')
w('15-print/flyer-a4.html', HEAD('פלייר','''@page{size:A4;margin:0}html,body{width:210mm;height:297mm}body{display:grid;grid-template-rows:118mm 1fr 30mm}
.hero{background:#F26B1D;color:#fff;padding:16mm;display:grid;align-content:end;position:relative;overflow:hidden}''')+'''<body>
<div class="hero"><img src="../01-vector/iso-site.svg" style="position:absolute;left:-10mm;top:4mm;width:120mm;opacity:.95"><div style="font-size:12pt;font-weight:700">לקבלנים ומנהלי עבודה</div><div style="font-size:40pt;font-weight:900;line-height:1">חומר באתר<br>לפני 07:00</div></div>
<div style="padding:14mm 16mm;display:grid;grid-template-columns:repeat(3,1fr);gap:8mm;align-content:start">
<div><div style="font-size:28pt;font-weight:900;color:#F26B1D">2,000+</div><b>מק״טים</b><p style="font-size:10pt">שלד, אינסטלציה, חשמל וגמר מספקים מקומיים.</p></div>
<div><div style="font-size:28pt;font-weight:900;color:#F26B1D">1 קליק</div><b>הזמנה חוזרת</b><p style="font-size:10pt">רשימות לפי קומה ושלב — מזמינים שוב בלי להקליד.</p></div>
<div><div style="font-size:28pt;font-weight:900;color:#F26B1D">ETA חי</div><b>מעקב משלוח</b><p style="font-size:10pt">רואים איפה המשאית, ומקבלים צילום מסירה.</p></div>
<div style="grid-column:1/-1;border:.4mm solid #1A1A1A;border-radius:4mm;padding:6mm;display:flex;gap:6mm;align-items:center"><img src="../17-codes/qr-product.svg" style="width:30mm"><div><div style="font-size:18pt;font-weight:900">סרקו והתחילו</div><div style="font-size:11pt">הזמנה ראשונה — משלוח חינם לאתר (דוגמה)</div></div></div></div>
<div style="background:#141009;color:#F4EEE4;padding:0 16mm;display:flex;align-items:center;justify-content:space-between;font-size:10pt"><img src="../01-vector/logo-outlined.svg" style="height:16mm;background:#fff;border-radius:2mm;padding:1mm"><span>050-555-0123 · buildsmart.example</span></div></body></html>''')
w('15-print/site-sign-a3.html', HEAD('שלט אתר','''@page{size:A3 landscape;margin:0}html,body{width:420mm;height:297mm}body{background:#FFD400;display:grid;grid-template-columns:150mm 1fr;padding:18mm;gap:14mm;border:14mm solid #1A1A1A}''')+'''<body>
<svg viewBox="0 0 100 100" style="width:150mm"><path d="M50 6L96 90H4z" fill="#1A1A1A"/><path d="M50 22L83 82H17z" fill="#FFD400"/><path d="M28 74a22 22 0 0 1 44 0z" fill="#1A1A1A"/><rect x="24" y="72" width="52" height="6" rx="3" fill="#1A1A1A"/><rect x="46" y="44" width="8" height="12" rx="2" fill="#1A1A1A"/></svg>
<div style="display:grid;align-content:center;gap:8mm"><div style="font-size:88pt;font-weight:900;line-height:.95;color:#1A1A1A">חובה<br>קסדת מגן</div><div style="font-size:30pt;font-weight:700">באזור העבודה · לפי תקנות הבטיחות בעבודה</div><div style="font-size:18pt">אספקות BuildSmart: פריקה בשער מזרחי בלבד · 07:00–15:00</div></div></body></html>''')
w('15-print/shelf-label.html', HEAD('תווית מדף','''@page{size:70mm 40mm;margin:0}html,body{width:70mm;height:40mm}body{padding:3mm;display:grid;grid-template-columns:1fr 22mm;grid-template-rows:auto 1fr auto;gap:1mm 2mm;border:.3mm solid #1A1A1A}''')+'''<body>
<div style="font-weight:800;font-size:10pt;line-height:1.15">מלט פורטלנד CEM II<br>שק 25 ק״ג</div><img src="../17-codes/qr-product.svg" style="width:22mm;grid-row:1/3">
<div style="font-size:17pt;font-weight:900;line-height:1;align-self:end;white-space:nowrap;direction:ltr;text-align:right">₪32.90</div>
<img src="../17-codes/ean13-729000123456.svg" style="grid-column:1/-1;height:11mm;width:100%;object-fit:contain"></body></html>''')

# ---- app store ----
w('18-app-store/feature-graphic.html', HEAD('feature','body{width:1024px;height:500px;background:#141009;color:#F4EEE4;display:grid;grid-template-columns:1fr 430px;align-items:center;padding:0 56px;overflow:hidden}')+'''<body>
<div><div style="display:flex;gap:16px;align-items:center"><img src="../01-vector/app-icon.svg" style="width:84px;border-radius:20px"><span style="font-size:40px;font-weight:900">BuildSmart</span></div>
<div style="font-size:58px;font-weight:900;line-height:1.05;margin-top:20px">חומרי בניין<br><span style="color:#F26B1D">ישר לאתר</span></div></div>
<img src="../01-vector/iso-site.svg" style="width:470px;border-radius:24px"></body></html>''')

# ---- marketing ----
w('19-marketing/instagram-post.html', HEAD('ig','body{width:1080px;height:1080px;background:#F26B1D;color:#fff;padding:80px;display:grid;grid-template-rows:auto 1fr auto;overflow:hidden}')+'''<body>
<div style="font-size:34px;font-weight:700">טיפ לקבלנים #12</div>
<div style="align-self:center"><div style="font-size:120px;font-weight:900;line-height:.95">מזמינים<br>לפי קומה.</div><div style="font-size:40px;margin-top:30px;max-width:22ch;color:#FFE8D9">שומרים רשימת חומרים לכל קומה — ומזמינים שוב בלחיצה אחת.</div></div>
<div style="display:flex;justify-content:space-between;align-items:center"><img src="../01-vector/logo-outlined.svg" style="height:110px;background:#fff;border-radius:24px;padding:10px"><span style="font-size:30px">buildsmart.example</span></div></body></html>''')
w('19-marketing/email.html', HEAD('email','body{width:600px;background:#E9E2D9;padding:20px 0}')+'''<body><table role="presentation" width="600" cellpadding="0" cellspacing="0" style="background:#fff;border-radius:16px;overflow:hidden;font-family:Heebo,Arial,sans-serif">
<tr><td style="background:#141009;padding:20px 28px"><img src="../01-vector/logo-outlined.svg" width="200" style="background:#fff;border-radius:8px;padding:4px" alt="BuildSmart"></td></tr>
<tr><td style="padding:28px"><h1 style="margin:0 0 8px;font-size:28px">ההזמנה #4512 בדרך</h1><p style="margin:0 0 18px;color:#6E655B;font-size:16px">הספק "חומרי בניין כהן" יספק מחר בין 07:00 ל-10:00 לאתר: רמת גן 12.</p>
<table role="presentation" width="100%" style="font-size:15px;border-collapse:collapse"><tr><td style="padding:8px 0;border-bottom:1px solid #E9E2D9">מלט פורטלנד 25 ק״ג × 12</td><td style="text-align:left;border-bottom:1px solid #E9E2D9">₪394.80</td></tr><tr><td style="padding:8px 0;border-bottom:1px solid #E9E2D9">בלוק 20 ס״מ × 400</td><td style="text-align:left;border-bottom:1px solid #E9E2D9">₪1,680.00</td></tr><tr><td style="padding:10px 0;font-weight:800">סה״כ כולל מע״מ</td><td style="text-align:left;font-weight:800">₪2,074.80</td></tr></table>
<a href="#" style="display:inline-block;margin-top:22px;background:#F26B1D;color:#fff;text-decoration:none;font-weight:800;padding:14px 26px;border-radius:12px">עקוב אחר המשלוח</a></td></tr>
<tr><td style="padding:16px 28px;background:#FAFAFA;color:#6E655B;font-size:12px">קיבלת מייל זה כי ביצעת הזמנה ב-BuildSmart · דוגמת עיצוב בלבד</td></tr></table></body></html>''')
print('done g3')
