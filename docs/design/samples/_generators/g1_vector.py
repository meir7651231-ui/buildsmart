# Group 1: vector / icons / logo-as-paths / pattern / iso illustration / generative / codes
import os, random, math, json
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.boundsPen import BoundsPen

S = '/home/user/buildsmart/docs/design/samples'
def w(rel, txt):
    p = os.path.join(S, rel); os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'w', encoding='utf-8').write(txt); print('wrote', rel)

OR, ORD, INK, BG, DK, CR, OK = '#F26B1D', '#D65A0E', '#1A1A1A', '#FAFAFA', '#141009', '#F4EEE4', '#1F9D57'

# ---------- app icon ----------
w('01-vector/app-icon.svg', f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024" role="img" aria-label="BuildSmart app icon">
<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F7843D"/><stop offset="1" stop-color="{ORD}"/></linearGradient></defs>
<rect width="1024" height="1024" rx="228" fill="url(#g)"/>
<!-- hard hat -->
<path d="M232 600 C232 420 352 300 512 300 C672 300 792 420 792 600 Z" fill="#fff"/>
<rect x="472" y="270" width="80" height="150" rx="24" fill="#fff"/>
<path d="M412 330 C390 420 386 520 392 600" stroke="{OR}" stroke-width="22" fill="none" stroke-linecap="round"/>
<path d="M612 330 C634 420 638 520 632 600" stroke="{OR}" stroke-width="22" fill="none" stroke-linecap="round"/>
<rect x="180" y="590" width="664" height="78" rx="39" fill="#fff"/>
<!-- smart spark -->
<g transform="translate(512 790)" fill="#fff"><path d="M0-62 L16-16 L62 0 L16 16 L0 62 L-16 16 L-62 0 L-16-16Z"/></g>
</svg>''')

# ---------- outlined wordmark logo via fontTools (no font dependency) ----------
font = TTFont('/home/user/buildsmart/app_flutter/assets/fonts/Heebo.ttf')
# instance at weight 800
from fontTools.varLib.instancer import instantiateVariableFont
f800 = instantiateVariableFont(TTFont('/home/user/buildsmart/app_flutter/assets/fonts/Heebo.ttf'), {'wght': 800})
gs = f800.getGlyphSet(); cmap = f800.getBestCmap(); hm = f800['hmtx']
def outline(text, size, x0=0, y0=0, rtl=False):
    upm = f800['head'].unitsPerEm; sc = size/upm
    chars = list(text)
    if rtl: chars = chars[::-1]   # visual order for pure-Hebrew run (no shaping needed for these letters)
    paths=[]; x=x0
    for ch in chars:
        gn = cmap[ord(ch)]; pen = SVGPathPen(gs)
        tp = TransformPen(pen, (sc,0,0,-sc,x,y0)); gs[gn].draw(tp)
        paths.append(pen.getCommands()); x += hm[gn][0]*sc
    return ' '.join(paths), x - x0
d_en, wen = outline('BuildSmart', 120, 260, 190)
d_he, whe = outline('בילדסמארט', 64, 260, 290, rtl=True)
w('01-vector/logo-outlined.svg', f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {int(300+max(wen,whe))} 340" role="img" aria-label="BuildSmart logo">
<rect width="100%" height="100%" fill="#fff"/>
<g transform="translate(20 40) scale(0.234)"><rect width="1024" height="1024" rx="228" fill="{OR}"/>
<path d="M232 600 C232 420 352 300 512 300 C672 300 792 420 792 600 Z" fill="#fff"/><rect x="472" y="270" width="80" height="150" rx="24" fill="#fff"/><rect x="180" y="590" width="664" height="78" rx="39" fill="#fff"/>
<g transform="translate(512 790)" fill="#fff"><path d="M0-62 L16-16 L62 0 L16 16 L0 62 L-16 16 L-62 0 L-16-16Z"/></g></g>
<path d="{d_en}" fill="{INK}"/>
<path d="{d_he}" fill="{OR}"/>
</svg>''')

# ---------- icon set (24px grid, stroke, currentColor) ----------
icons = {
 'hammer': '<path d="M14 4l6 6-3 3-6-6z"/><path d="M11 7L3 15l3 3 8-8"/>',
 'brick': '<rect x="3" y="6" width="18" height="12" rx="1"/><path d="M3 12h18M9 6v6M15 12v6"/>',
 'pipe': '<path d="M3 8h8a4 4 0 0 1 4 4v9"/><path d="M3 4v8M11 21h8"/>',
 'cement-bag': '<path d="M6 3h12l1 4-1 14H6L5 7z"/><path d="M8 11h8M8 15h5"/>',
 'truck': '<path d="M2 6h12v10H2zM14 10h4l3 3v3h-7"/><circle cx="6" cy="18" r="2"/><circle cx="17" cy="18" r="2"/>',
 'cart': '<path d="M3 4h2l2 11h11l2-8H6"/><circle cx="9" cy="20" r="1.5"/><circle cx="17" cy="20" r="1.5"/>',
 'ruler': '<path d="M3 17L17 3l4 4L7 21z"/><path d="M7 13l2 2M10 10l2 2M13 7l2 2"/>',
 'hard-hat': '<path d="M4 16a8 8 0 0 1 16 0"/><path d="M2 16h20v3H2zM10 8V5h4v3"/>',
 'faucet': '<path d="M4 9h10a3 3 0 0 1 3 3v2"/><path d="M8 9V5h4v4M17 17v2"/>',
 'cable': '<path d="M4 20c0-6 16-4 16-12"/><rect x="16" y="2" width="6" height="5" rx="1"/><path d="M4 20v2"/>',
 'roller': '<rect x="3" y="3" width="15" height="6" rx="2"/><path d="M18 6h3v6h-9v3"/><rect x="10" y="15" width="4" height="7" rx="1"/>',
 'box': '<path d="M3 7l9-4 9 4v10l-9 4-9-4z"/><path d="M3 7l9 4 9-4M12 11v10"/>',
}
cells=[]
for i,(n,p) in enumerate(icons.items()):
    x=(i%6)*120; y=(i//6)*130
    cells.append(f'<g transform="translate({x+30} {y+20}) scale(2.5)" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">{p}</g><text x="{x+60}" y="{y+108}" text-anchor="middle" font-size="13" fill="currentColor" font-family="Heebo">{n}</text>')
    w(f'01-vector/icons/{n}.svg', f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">{p}</svg>')
w('01-vector/icon-set.svg', f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 720 270" width="720" height="270" style="color:{INK};background:#fff"><rect width="720" height="270" fill="#fff"/>{"".join(cells)}</svg>')

# ---------- seamless brick pattern ----------
w('01-vector/pattern-brick.svg', f'''<svg xmlns="http://www.w3.org/2000/svg" width="600" height="300">
<defs><pattern id="b" width="80" height="40" patternUnits="userSpaceOnUse">
<rect width="80" height="40" fill="#E9E2D9"/>
<rect x="2" y="2" width="76" height="16" rx="2" fill="{OR}" opacity=".85"/>
<rect x="-38" y="22" width="76" height="16" rx="2" fill="{ORD}" opacity=".85"/><rect x="42" y="22" width="76" height="16" rx="2" fill="{ORD}" opacity=".85"/>
</pattern></defs><rect width="600" height="300" fill="url(#b)"/></svg>''')

# ---------- isometric illustration: pallet of bricks + cement bags + pipe ----------
def iso(x,y,z): return (300+(x-y)*0.866*1, 260+(x+y)*0.5-z)
def box(x,y,z,dx,dy,dz,top,left,right):
    P=lambda a,b,c: '%.1f,%.1f'%iso(a,b,c)
    t=f'<polygon points="{P(x,y,z+dz)} {P(x+dx,y,z+dz)} {P(x+dx,y+dy,z+dz)} {P(x,y+dy,z+dz)}" fill="{top}"/>'
    l=f'<polygon points="{P(x,y+dy,z)} {P(x+dx,y+dy,z)} {P(x+dx,y+dy,z+dz)} {P(x,y+dy,z+dz)}" fill="{left}"/>'
    r=f'<polygon points="{P(x+dx,y,z)} {P(x+dx,y+dy,z)} {P(x+dx,y+dy,z+dz)} {P(x+dx,y,z+dz)}" fill="{right}"/>'
    return t+l+r
parts=[box(-120,-80,0,240,160,14,'#C9A27A','#8A6B4A','#A7835C')]  # pallet
for layer in range(4):
    for i in range(4):
        for j in range(2):
            parts.append(box(-116+i*58,-76+j*78,14+layer*26,54,74,24,'#F7843D','#B9480B','#D65A0E'))
for k in range(3):
    parts.append(box(150,-60+k*50,0,70,44,22,'#EFE7DA','#B8AE9F','#D7CDBE'))
parts.append(box(150,-60,22,70,44,22,'#EFE7DA','#B8AE9F','#D7CDBE'))
w('01-vector/iso-site.svg', f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 420" width="640" height="420" role="img" aria-label="Isometric pallet of bricks and cement bags"><rect width="640" height="420" fill="#FFF6EE"/><ellipse cx="320" cy="350" rx="260" ry="40" fill="#000" opacity=".06"/>{"".join(parts)}<text x="320" y="400" text-anchor="middle" font-family="Heebo" font-weight="700" font-size="20" fill="{INK}" direction="rtl">משטח בלוקים + שקי מלט · הזמנה לאתר</text></svg>')

# ---------- generative: seeded brick-wall art ----------
rnd=random.Random(7); g=[]
y=0
while y<600:
    h=rnd.choice([18,22,26]); x=-rnd.randint(0,60)
    while x<900:
        wd=rnd.randint(40,110); c=rnd.choice(['#F26B1D','#D65A0E','#F7843D','#B9480B','#E9E2D9','#1A1A1A'] )
        op=0.55+rnd.random()*0.45
        g.append(f'<rect x="{x}" y="{y}" width="{wd-3}" height="{h-3}" rx="2" fill="{c}" opacity="{op:.2f}"/>')
        x+=wd
    y+=h
w('09-generative/brick-wall-seed7.svg', f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 900 600" width="900" height="600"><rect width="900" height="600" fill="#141009"/>{"".join(g)}</svg>')

# ---------- EAN-13 barcode drawn from spec ----------
L=['0001101','0011001','0010011','0111101','0100011','0110001','0101111','0111011','0110111','0001011']
G=['0100111','0110011','0011011','0100001','0011101','0111001','0000101','0010001','0001001','0010111']
R=['1110010','1100110','1101100','1000010','1011100','1001110','1010000','1000100','1001000','1110100']
PAR=['LLLLLL','LLGLGG','LLGGLG','LLGGGL','LGLLGG','LGGLLG','LGGGLL','LGLGLG','LGLGGL','LGGLGL']
def ean13(d12):
    s=sum(int(c)*(3 if i%2 else 1) for i,c in enumerate(d12)); cd=(10-s%10)%10; d=d12+str(cd)
    bits='101'+''.join((L if PAR[int(d[0])][i]=='L' else G)[int(c)] for i,c in enumerate(d[1:7]))+'01010'+''.join(R[int(c)] for c in d[7:])+'101'
    return d,bits
code,bits=ean13('729000123456')
bars=''.join(f'<rect x="{20+i*3}" y="20" width="3" height="{140 if i<3 or 45<=i<50 or i>=92 else 125}" fill="#000"/>' for i,b in enumerate(bits) if b=='1')
w('17-codes/ean13-729000123456.svg', f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 330 190" width="330" height="190"><rect width="330" height="190" fill="#fff"/>{bars}<text x="165" y="175" text-anchor="middle" font-family="monospace" font-size="20" letter-spacing="6">{code}</text></svg>')
json.dump({'ean13':code,'bits':bits},open(os.path.join(S,'17-codes/ean13.json'),'w'))

import qrcode, qrcode.image.svg
img=qrcode.make('https://example.com/buildsmart/product/729000123456', image_factory=qrcode.image.svg.SvgPathImage, box_size=10)
img.save(os.path.join(S,'17-codes/qr-product.svg')); print('wrote qr')
