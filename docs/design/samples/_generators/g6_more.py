# Round-2 expansion: designed spreadsheet (BOQ + native chart), designed DOCX spec (RTL), font subsetting,
# image format optimisation, visual-diff QA, bulk (data-merge) label sheet source
import os, subprocess, json
S='/home/user/buildsmart/docs/design/samples'
def P(*a): p=os.path.join(S,*a); os.makedirs(os.path.dirname(p),exist_ok=True); return p

# ---- 26 documents: BOQ spreadsheet, styled, with formulas + native bar chart ----
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
from openpyxl.chart import BarChart, Reference
wb=Workbook(); ws=wb.active; ws.title='כתב כמויות'; ws.sheet_view.rightToLeft=True
hdr=['סעיף','תיאור','יחידה','כמות','מחיר יח׳ ₪','סה״כ ₪']
rows=[('01','בלוק בטון 20 ס״מ','יח׳',400,4.2),('02','מלט פורטלנד 25 ק״ג','שק',12,32.9),('03','צינור PEX 16 מ״מ','גליל 100 מ׳',2,289),('04','דבק קרמיקה C2TE','שק',8,54.9),('05','אריח 60×60','מ״ר',16.2,79)]
ws.append(['BuildSmart · כתב כמויות · רמת גן 12']); ws.merge_cells('A1:F1'); ws['A1'].font=Font(name='Heebo',size=16,bold=True,color='FFFFFF'); ws['A1'].fill=PatternFill('solid',fgColor='141009'); ws.row_dimensions[1].height=30
ws.append(hdr)
for c in ws[2]: c.font=Font(name='Heebo',bold=True,color='FFFFFF'); c.fill=PatternFill('solid',fgColor='F26B1D'); c.alignment=Alignment(horizontal='center')
thin=Side(style='thin',color='E9E2D9')
for i,r in enumerate(rows,3):
    ws.append([*r, f'=D{i}*E{i}'])
    for c in ws[i]: c.font=Font(name='Heebo'); c.border=Border(bottom=thin)
    ws[f'E{i}'].number_format='₪#,##0.00'; ws[f'F{i}'].number_format='₪#,##0.00'
    if i%2:
        for c in ws[i]: c.fill=PatternFill('solid',fgColor='FFF6EE')
n=len(rows)+3; ws.append(['','סה״כ לפני מע״מ','','','',f'=SUM(F3:F{n-1})']); ws.append(['','כולל מע״מ 18%','','','',f'=F{n}*1.18'])
for r in (n,n+1):
    ws[f'B{r}'].font=Font(name='Heebo',bold=True); ws[f'F{r}'].font=Font(name='Heebo',bold=True); ws[f'F{r}'].number_format='₪#,##0.00'
for col,wd in zip('ABCDEF',(7,26,12,8,13,14)): ws.column_dimensions[col].width=wd
ch=BarChart(); ch.type='bar'; ch.title='עלות לפי סעיף'; ch.style=10; ch.y_axis.title='₪'
ch.add_data(Reference(ws,min_col=6,min_row=2,max_row=n-1),titles_from_data=True); ch.set_categories(Reference(ws,min_col=2,min_row=3,max_row=n-1))
ch.series[0].graphicalProperties.solidFill='D65A0E'; ch.height=7; ch.width=16; ws.add_chart(ch,'H2')
x=P('26-documents','boq-ramat-gan.xlsx'); wb.save(x)

# ---- designed DOCX: material spec sheet, RTL ----
from docx import Document; from docx.shared import Pt, RGBColor, Cm; from docx.oxml.ns import qn; from docx.oxml import OxmlElement
doc=Document(); st=doc.styles['Normal']; st.font.name='Heebo'; st.font.size=Pt(11); st.element.rPr.rFonts.set(qn('w:cs'),'Heebo')
def rtl(p):
    pPr=p._p.get_or_add_pPr(); b=OxmlElement('w:bidi'); b.set(qn('w:val'),'1'); pPr.append(b); return p
def run_rtl(r): r._r.get_or_add_rPr().append(OxmlElement('w:rtl')); return r
h=rtl(doc.add_paragraph()); r=run_rtl(h.add_run('מפרט מוצר · מלט פורטלנד CEM II 42.5')); r.font.size=Pt(22); r.font.bold=True; r.font.color.rgb=RGBColor(0x1A,0x1A,0x1A)
s=rtl(doc.add_paragraph()); r=run_rtl(s.add_run('BuildSmart · דף מוצר להדפסה · דוגמה')); r.font.color.rgb=RGBColor(0xD6,0x5A,0x0E)
t=doc.add_table(rows=0,cols=2); t.style='Light Grid Accent 2'
tblPr=t._tbl.tblPr; bv=OxmlElement('w:bidiVisual'); tblPr.append(bv)
for k,v in [('יצרן','נשר'),('משקל','25 ק״ג'),('תקן','ת״י 1'),('חוזק','42.5 MPa'),('אחסון','יבש, על משטח, עד 3 חודשים'),('מק״ט / ברקוד','7290001234563')]:
    c=t.add_row().cells; run_rtl(rtl(c[0].paragraphs[0]).add_run(k)).bold=True; run_rtl(rtl(c[1].paragraphs[0]).add_run(v))
rtl(doc.add_paragraph())
doc.add_picture(P('17-codes','ean13-729000123456.png'),width=Cm(6))
d=P('26-documents','product-spec.docx'); doc.save(d)
for f in (x,d):
    subprocess.run(['soffice','--headless','--convert-to','pdf','--outdir',os.path.dirname(f),f],capture_output=True,timeout=180)
    subprocess.run(['pdftoppm','-png','-r','60','-singlefile',f.rsplit('.',1)[0]+'.pdf',f.rsplit('.',1)[0]])
print('docs')

# ---- 04 typography production: subset Heebo to Hebrew+Latin+digits for web ----
from fontTools import subset
src='/home/user/buildsmart/app_flutter/assets/fonts/Heebo-Regular.ttf'; out=P('04-typography','Heebo-Regular-subset.woff2')
opts=subset.Options(); opts.flavor='woff2'; opts.layout_features=['*']
f=subset.load_font(src,opts); ss=subset.Subsetter(opts); ss.populate(unicodes=list(range(0x20,0x7F))+list(range(0x5D0,0x5EB))+[0x5F3,0x5F4,0x20AA,0x2013,0x2014,0xB7,0xD7]); ss.subset(f); subset.save_font(f,out,opts)
json.dump({'source_ttf_bytes':os.path.getsize(src),'subset_woff2_bytes':os.path.getsize(out),'saving_pct':round(100*(1-os.path.getsize(out)/os.path.getsize(src)),1),'ranges':'Basic Latin, Hebrew U+05D0–05EA, ״ ׳ ₪ – — · ×'},open(P('04-typography','font-subset-report.json'),'w'),indent=1,ensure_ascii=False)

# ---- 16 image optimisation: PNG → WebP / AVIF / JPEG at sizes, report ----
from PIL import Image
srcp=P('16-image','phone-mockup.png'); im=Image.open(srcp).convert('RGB'); rep={'png_bytes':os.path.getsize(srcp)}
for w in (1600,800,400):
    t=im.copy(); t.thumbnail((w,w*2))
    for fmt,ext,kw in (('WEBP','webp',dict(quality=80,method=6)),('JPEG','jpg',dict(quality=82,optimize=True,progressive=True)),('AVIF','avif',dict(quality=60))):
        try:
            o=P('16-image','optimized',f'phone-mockup-{w}.{ext}'); t.save(o,fmt,**kw); rep[f'{ext}_{w}']=os.path.getsize(o)
        except Exception as e: rep[f'{ext}_{w}']=f'unsupported: {e}'
json.dump(rep,open(P('16-image','optimized','report.json'),'w'),indent=1); print('opt',rep)

# ---- 21 visual diff QA: light vs dark catalog (what changed), ImageMagick compare ----
a=P('02-ui','catalog-light.png'); b=P('02-ui','catalog-dark.png'); o=P('21-vision-critique','diff-light-vs-dark.png')
r=subprocess.run(['compare','-metric','AE','-fuzz','4%',a,b,o],capture_output=True,text=True);
json.dump({'changed_pixels':r.stderr.strip(),'note':'compare -metric AE -fuzz 4% — highlights every pixel that differs between themes'},open(P('21-vision-critique','diff-report.json'),'w'),indent=1)
print('diff',r.stderr.strip())
