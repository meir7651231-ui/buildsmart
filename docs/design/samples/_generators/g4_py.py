# Group 4: image processing (PIL/numpy), app-store composites, icon export, PPTX deck, DXF plan, OBJ mesh,
# colour-blind simulation, vision-critique annotation, video (ffmpeg), contact sheet
import os, json, subprocess, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageOps, ImageEnhance
S='/home/user/buildsmart/docs/design/samples'; R='/home/user/buildsmart'
def P(*a): p=os.path.join(S,*a); os.makedirs(os.path.dirname(p),exist_ok=True); return p
HB='/home/user/buildsmart/app_flutter/assets/fonts/Heebo-Bold.ttf'; HX='/home/user/buildsmart/app_flutter/assets/fonts/Heebo-ExtraBold.ttf'
def font(sz,path=HB): return ImageFont.truetype(path, sz, layout_engine=ImageFont.Layout.RAQM) if ImageFont.core.HAVE_RAQM else ImageFont.truetype(path, sz)
print('raqm (bidi shaping) available:', ImageFont.core.HAVE_RAQM)
def htext(d, xy, s, f, fill, anchor='ra'):
    if ImageFont.core.HAVE_RAQM: d.text(xy, s, font=f, fill=fill, anchor=anchor, direction='rtl', language='he')
    else: d.text(xy, s[::-1], font=f, fill=fill, anchor=anchor)   # naive visual reversal fallback (pure-Hebrew strings only)

# ---------- 16 image processing: phone mockup with real screen ----------
scr=Image.open(P('02-ui','catalog-light.png')).convert('RGB').resize((390*2,844*2))
W,H=scr.width+80,scr.height+80
ph=Image.new('RGBA',(W,H),(0,0,0,0)); d=ImageDraw.Draw(ph)
d.rounded_rectangle((0,0,W-1,H-1),radius=150,fill=(26,26,26,255)); d.rounded_rectangle((14,14,W-15,H-15),radius=138,fill=(60,60,60,255))
mask=Image.new('L',scr.size,0); ImageDraw.Draw(mask).rounded_rectangle((0,0,scr.width,scr.height),radius=110,fill=255)
ph.paste(scr,(40,40),mask); d.rounded_rectangle((W//2-120,58,W//2+120,118),radius=30,fill=(10,10,10,255))
bg=Image.new('RGB',(1600,2000),(255,246,238)); sh=Image.new('RGBA',(W,H),(0,0,0,0)); ImageDraw.Draw(sh).rounded_rectangle((0,0,W-1,H-1),radius=150,fill=(0,0,0,90))
sh=sh.filter(ImageFilter.GaussianBlur(40)); bg.paste(sh,((1600-W)//2+30,(2000-H)//2+50),sh); bg.paste(ph,((1600-W)//2,(2000-H)//2),ph)
bg.save(P('16-image','phone-mockup.png')); ph.save(P('16-image','phone-frame-transparent.png')); print('mockup')

# ---------- product photo pipeline on a real repo photo ----------
src=os.path.join(R,'app_flutter','web','bathroom.jpg')
if not os.path.exists(src): src=os.path.join(R,'app','public','bathroom.jpg')
im=Image.open(src).convert('RGB'); im.thumbnail((800,800))
v=[('מקור',im),('חיתוך 1:1 חכם',ImageOps.fit(im,(min(im.size),)*2,centering=(0.5,0.45))),('תיקון צבע + חדות',ImageEnhance.Sharpness(ImageEnhance.Contrast(ImageEnhance.Color(im).enhance(1.25)).enhance(1.12)).enhance(1.6)),
   ('דואוטון מותג',ImageOps.colorize(ImageOps.grayscale(im),'#141009','#F26B1D')),('טשטוש רקע + תווית',None)]
lab=im.copy().filter(ImageFilter.GaussianBlur(8)); dl=ImageDraw.Draw(lab); dl.rounded_rectangle((20,lab.height-110,lab.width-20,lab.height-20),24,fill='#F26B1D'); htext(dl,(lab.width-44,lab.height-92),'אמבטיה · גמר',font(46),'white'); v[-1]=(v[-1][0],lab)
TW=360; sheet=Image.new('RGB',(TW*len(v)+20*(len(v)+1),TW+110),'white'); ds=ImageDraw.Draw(sheet)
for i,(n,x) in enumerate(v):
    t=ImageOps.fit(x,(TW,TW)); X=20+i*(TW+20); sheet.paste(t,(X,20)); htext(ds,(X+TW,TW+40),n,font(30),'#1A1A1A')
sheet.save(P('16-image','photo-pipeline.png')); print('pipeline')

# ---------- 20 accessibility: colour-blind simulation (Machado 2009, severity 1.0) ----------
M={'protanopia':[[0.152286,1.052583,-0.204868],[0.114503,0.786281,0.099216],[-0.003882,-0.048116,1.051998]],
   'deuteranopia':[[0.367322,0.860646,-0.227968],[0.280085,0.672501,0.047413],[-0.011820,0.042940,0.968881]],
   'tritanopia':[[1.255528,-0.076749,-0.178779],[-0.078411,0.930809,0.147602],[0.004733,0.691367,0.303900]]}
base=Image.open(P('02-ui','catalog-light.png')).convert('RGB'); a=np.asarray(base).astype(np.float32)/255
lin=np.where(a<=0.04045,a/12.92,((a+0.055)/1.055)**2.4)
out=[('רגיל',base)]
for k,m in M.items():
    s=np.clip(lin@np.array(m).T,0,1); srgb=np.where(s<=0.0031308,s*12.92,1.055*s**(1/2.4)-0.055)
    out.append((k,Image.fromarray((srgb*255).astype('uint8'))))
gw=base.width; cb=Image.new('RGB',(gw*4+50,base.height+70),'white'); dc=ImageDraw.Draw(cb)
for i,(n,x) in enumerate(out): cb.paste(x,(10+i*(gw+10),60)); dc.text((10+i*(gw+10)+gw//2,30),n,font=font(26),fill='#1A1A1A',anchor='mm') if n!='רגיל' else htext(dc,(10+gw,18),n,font(26),'#1A1A1A')
cb.save(P('20-accessibility','colorblind-sim.png')); print('cvd')
# touch-target audit: any interactive element < 44px (from the HTML via a rule list)
json.dump({'rule':'WCAG 2.5.5 target size ≥44×44 CSS px','checked':['plus buttons 44×44 ✓','chips 32px tall ✗ (decorative filter — enlarge hit area)','bottom-nav items ≥ 44 ✓'],'contrast_source':'05-color/contrast-matrix.json'},open(P('20-accessibility','a11y-audit.json'),'w'),ensure_ascii=False,indent=1)

# ---------- 21 vision critique: annotate a REAL app render (Flutter golden output) ----------
kb='/tmp/claude-0/s/552415230352/scratchpad/goldfail/kb_hebrew_testImage.png'
ki=Image.open(kb).convert('RGB'); ki=ki.crop((190,0,610,220)).resize((840,440)); dk=ImageDraw.Draw(ki)
notes=[((8,300,110,410),'1'),((140,300,232,410),'2'),((8,8,832,92),'3')]
for (b,n) in notes:
    dk.rectangle(b,outline='#CE3A32',width=4); dk.ellipse((b[0]-6,b[1]-6,b[0]+34,b[1]+34),fill='#CE3A32'); dk.text((b[0]+14,b[1]+14),n,font=font(24),fill='white',anchor='mm')
ki.save(P('21-vision-critique','keyboard-annotated.png')); print('critique')

# ---------- 18 app store: 6.7" screenshot 1290×2796 + icon export ----------
st=Image.new('RGB',(1290,2796),'#F26B1D'); dd=ImageDraw.Draw(st)
htext(dd,(1290-90,170),'מזמינים חומרים',font(118,HX),'white'); htext(dd,(1290-90,320),'בשתי לחיצות',font(118,HX),'#141009')
mock=Image.open(P('16-image','phone-frame-transparent.png')).convert('RGBA'); mock=mock.resize((int(mock.width*2200/mock.height),2200)); st.paste(mock,((1290-mock.width)//2,520),mock)
st.save(P('18-app-store','screenshot-6.7in-1290x2796.png'))
import cairosvg
for sz in (1024,512,192,180,167,152,120,48):
    cairosvg.svg2png(url=P('01-vector','app-icon.svg'),write_to=P('18-app-store','icons',f'icon-{sz}.png'),output_width=sz,output_height=sz)
print('appstore')

# ---------- 22 presentation: PPTX (python-pptx, RTL paragraphs) → PDF (LibreOffice) → PNG ----------
from pptx import Presentation; from pptx.util import Inches, Pt; from pptx.dml.color import RGBColor; from pptx.oxml.ns import qn
prs=Presentation(); prs.slide_width=Inches(13.333); prs.slide_height=Inches(7.5)
def slide(bg,title,sub,body=None,accent='F26B1D'):
    s=prs.slides.add_slide(prs.slide_layouts[6]); s.background.fill.solid(); s.background.fill.fore_color.rgb=RGBColor.from_string(bg)
    def tb(x,y,w,h,txt,sz,col,bold=True):
        t=s.shapes.add_textbox(Inches(x),Inches(y),Inches(w),Inches(h)).text_frame; t.word_wrap=True
        for i,line in enumerate(txt.split('\n')):
            p=t.paragraphs[0] if i==0 else t.add_paragraph(); p.text=line; p.alignment=3  # right
            p._pPr.set('rtl','1') if p._pPr is not None else p._p.get_or_add_pPr().set('rtl','1')
            for r in p.runs: r.font.size=Pt(sz); r.font.bold=bold; r.font.name='Heebo'; r.font.color.rgb=RGBColor.from_string(col)
    tb(0.8,0.7,11.7,1.6,title,48,'FFFFFF' if bg!='FFFFFF' else '1A1A1A'); tb(0.8,2.4,11.7,1,sub,24,accent,False)
    if body: tb(0.8,3.5,11.7,3.5,body,22,'F4EEE4' if bg!='FFFFFF' else '1A1A1A',False)
    return s
slide('141009','BuildSmart','רכש חומרי בניין לאתר — בזמן, במחיר שקוף')
slide('FFFFFF','הבעיה','קבלן ממוצע מבזבז 6 שעות בשבוע על הזמנות טלפוניות (הנחת עבודה — לאמת)', '• 6 ספקים, 6 קבוצות וואטסאפ\n• טעויות כמות → משאית שנייה\n• אין שקיפות על מועד אספקה')
s3=slide('F26B1D','הפתרון','קטלוג · סל · אספקה · מעקב — באפליקציה אחת','• חיפוש קולי + ברקוד באתר\n• רשימות לפי קומה, הזמנה חוזרת בלחיצה\n• ETA חי וצילום מסירה',accent='141009')
s3.shapes.add_picture(P('16-image','phone-mockup.png'),Inches(0.6),Inches(1.6),height=Inches(5.6))
pp=P('22-presentation','pitch-sample.pptx'); prs.save(pp)
subprocess.run(['soffice','--headless','--convert-to','pdf','--outdir',os.path.dirname(pp),pp],capture_output=True,timeout=180)
subprocess.run(['pdftoppm','-png','-r','40',pp.replace('.pptx','.pdf'),pp.replace('.pptx','-slide')])
print('pptx', os.listdir(os.path.dirname(pp)))

# ---------- 08 3D: OBJ mesh of a hollow concrete block (20×20×40 cm) ----------
def box(x0,y0,z0,x1,y1,z1,o):
    v=[(x,y,z) for x in (x0,x1) for y in (y0,y1) for z in (z0,z1)]
    f=[(1,2,4,3),(5,7,8,6),(1,5,6,2),(3,4,8,7),(1,3,7,5),(2,6,8,4)]
    return v,[tuple(i+o for i in q) for q in f]
V=[];Fc=[]
for b in [(0,0,0,40,20,3),(0,0,17,40,20,20),(0,0,3,3,20,17),(37,0,3,40,20,17),(18.5,0,3,21.5,20,17),(3,0,3,18.5,3,17),(21.5,0,3,37,3,17),(3,17,3,18.5,20,17),(21.5,17,3,37,20,17)]:
    v,f=box(*b,len(V)); V+=v; Fc+=f
obj='# BuildSmart sample: hollow concrete block 40x20x20 cm (2 cores), units = cm\n'+''.join(f'v {x} {z} {y}\n' for x,y,z in V)+''.join('f '+' '.join(map(str,q))+'\n' for q in Fc)
open(P('08-3d','concrete-block.obj'),'w').write(obj); print('obj', len(V),'verts')

# ---------- 24 video: 9:16 app-preview from real renders (ffmpeg) ----------
vd='/tmp/claude-0/s/552415230352/scratchpad/vid'; os.makedirs(vd,exist_ok=True)
frames=[P('02-ui','catalog-light.png'),P('02-ui','product-detail.png'),P('07-motion','fab-dial.png'),P('02-ui','catalog-dark.png')]
caps=['קטלוג מלא','כרטיס מוצר','תפריט מהיר','מצב לילה']
for i,(fp,c) in enumerate(zip(frames,caps)):
    cv=Image.new('RGB',(1080,1920),'#141009'); im2=Image.open(fp).convert('RGB'); im2.thumbnail((900,1500)); cv.paste(im2,((1080-im2.width)//2,300))
    htext(ImageDraw.Draw(cv),(1080-80,120),c,font(96,HX),'#F26B1D'); cv.save(f'{vd}/s{i}.png')
inp=sum([['-loop','1','-t','2','-i',f'{vd}/s{i}.png'] for i in range(4)],[])
flt=';'.join(f'[{i}:v]format=yuv420p,fade=t=in:st=0:d=0.3,fade=t=out:st=1.7:d=0.3[v{i}]' for i in range(4))+';'+''.join(f'[v{i}]' for i in range(4))+'concat=n=4:v=1:a=0[o]'
subprocess.run(['ffmpeg','-y','-loglevel','error',*inp,'-filter_complex',flt,'-map','[o]','-r','30','-c:v','libx264','-pix_fmt','yuv420p',P('24-video','app-preview-9x16.mp4')],check=True)
subprocess.run(['ffmpeg','-y','-loglevel','error','-ss','3','-i',P('24-video','app-preview-9x16.mp4'),'-frames:v','1','-vf','scale=540:-1',P('24-video','app-preview-frame.png')],check=True)
print('video')
