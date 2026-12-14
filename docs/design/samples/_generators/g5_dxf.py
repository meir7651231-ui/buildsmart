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


import ezdxf
from ezdxf.addons.drawing import RenderContext, Frontend; from ezdxf.addons.drawing.matplotlib import MatplotlibBackend
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
doc=ezdxf.new('R2010',setup=True); doc.units=ezdxf.units.CM; msp=doc.modelspace()
for n,c in [('WALLS',7),('FIXTURES',30),('PLUMBING',5),('DIMS',1),('TEXT',7)]: doc.layers.add(n,color=c)
Wd,Ht,T=240,180,15
msp.add_lwpolyline([(0,0),(Wd,0),(Wd,Ht),(0,Ht)],close=True,dxfattribs={'layer':'WALLS','const_width':0})
msp.add_lwpolyline([(-T,-T),(Wd+T,-T),(Wd+T,Ht+T),(-T,Ht+T)],close=True,dxfattribs={'layer':'WALLS'})
msp.add_line((150,-T),(150,0),dxfattribs={'layer':'WALLS'}); msp.add_line((230,-T),(230,0),dxfattribs={'layer':'WALLS'})  # door opening
msp.add_arc((150,0),80,0,90,dxfattribs={'layer':'WALLS'})
msp.add_lwpolyline([(5,95),(95,95),(95,175),(5,175)],close=True,dxfattribs={'layer':'FIXTURES'})   # shower 90x80
msp.add_circle((50,135),4,dxfattribs={'layer':'PLUMBING'})  # drain
msp.add_ellipse((200,150),major_axis=(0,-22),ratio=0.7,dxfattribs={'layer':'FIXTURES'})  # WC
msp.add_lwpolyline([(140,165),(175,165),(175,180),(140,180)],close=True,dxfattribs={'layer':'FIXTURES'})
msp.add_lwpolyline([(5,5),(65,5),(65,50),(5,50)],close=True,dxfattribs={'layer':'FIXTURES'})  # vanity
msp.add_lwpolyline([(35,50),(35,95),(50,135)],dxfattribs={'layer':'PLUMBING'})  # drain line
msp.add_lwpolyline([(65,27),(200,27),(200,128)],dxfattribs={'layer':'PLUMBING','linetype':'DASHED'})  # PEX supply
for (a,b,tp,txt,rot) in [((0,-40),(Wd,-40),(Wd/2,-50),'240',0),((-40,0),(-40,Ht),(-52,Ht/2),'180',90)]:
    msp.add_line(a,b,dxfattribs={'layer':'DIMS'})
    for q in (a,b):
        msp.add_line((q[0]-5,q[1]-5),(q[0]+5,q[1]+5),dxfattribs={'layer':'DIMS'})
    msp.add_line((0,-T),(0,-45),dxfattribs={'layer':'DIMS'}) if rot==0 else msp.add_line((-T,0),(-45,0),dxfattribs={'layer':'DIMS'})
    msp.add_line((Wd,-T),(Wd,-45),dxfattribs={'layer':'DIMS'}) if rot==0 else msp.add_line((-T,Ht),(-45,Ht),dxfattribs={'layer':'DIMS'})
    msp.add_text(txt,height=10,rotation=rot,dxfattribs={'layer':'DIMS'}).set_placement(tp,align=ezdxf.enums.TextEntityAlignment.MIDDLE_CENTER)
for txt,pt in [('SHOWER 90x80',(50,160)),('WC',(200,118)),('VANITY',(35,30)),('PEX 16 supply',(130,34)),('DOOR 80',(190,8))]:
    msp.add_text(txt,height=9,dxfattribs={'layer':'TEXT'}).set_placement(pt,align=ezdxf.enums.TextEntityAlignment.MIDDLE_CENTER)
dx=P('23-technical-drawing','bathroom-plan.dxf'); doc.saveas(dx)
from ezdxf.addons.drawing.config import Configuration, BackgroundPolicy, ColorPolicy
fig=plt.figure(figsize=(8,6.5),dpi=110); ax=fig.add_axes([0,0,1,1]); ctx=RenderContext(doc); Frontend(ctx,MatplotlibBackend(ax),config=Configuration(background_policy=BackgroundPolicy.WHITE,color_policy=ColorPolicy.BLACK)).draw_layout(msp); ax.set_aspect('equal'); ax.autoscale(); ax.margins(0.04); ax.set_facecolor('white'); fig.savefig(dx.replace('.dxf','.png'),facecolor='white'); print('dxf')
# quantity take-off computed from the same geometry
floor=(Wd*Ht-90*80)/1e4; wall=(2*(Wd+Ht)*2.4- 0.8*2.1); json.dump({'floor_tiles_m2_net':round(floor,2),'floor_tiles_m2_with_10pct':round(floor*1.1,2),'wall_tiles_m2_h240_minus_door':round(wall/100,2),'pex16_m':round((200-65+128-27)/100*1.15,2)},open(P('23-technical-drawing','takeoff.json'),'w'),indent=1)

