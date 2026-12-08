# Final jury fixes (app side): legible 84px stamp with softer wear, previous stamp fades as the new one lands,
# history line wraps instead of truncating.
import sys
p=sys.argv[1];s=open(p).read()
def R(a,b,all_=False):
    global s
    assert a in s,'MISSING: '+a[:90];s=s.replace(a,b) if all_ else s.replace(a,b,1)
R(".marks{position:absolute;left:10px;top:12px;width:74px;height:74px;pointer-events:none}",".marks{position:absolute;left:8px;top:10px;width:84px;height:84px;pointer-events:none}")
R(".hist{font-size:13px;font-weight:700;color:var(--muted);margin-top:4px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:250px}",
  ".hist{font-size:12.5px;font-weight:700;color:var(--muted);margin-top:4px;max-width:236px;line-height:1.35}")
R("scale(${.7-(.7-74/200)*e})","scale(${.7-(.7-84/200)*e})")
# softer rubber wear: fewer holes, the word stays legible at 84px
R('values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -3.2 2.25"','values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -2.3 2.05"')
R('values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -3.4 2.3"','values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -2.4 2.1"')
R('values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -3 2.2"','values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -2.2 2.05"')
# the previous stamp lifts away while the new one comes down (never two in the header)
R(" art.innerHTML=html;st.style.top='128px';st.style.display='block';STAMPING={skip:false};",
  " art.innerHTML=html;st.style.top='128px';st.style.display='block';STAMPING={skip:false};{const old=$('#marks .mk');if(old)tween(200,e=>old.style.opacity=.92*(1-e))}")
open(p,'w').write(s);print('patch3',len(s))
# Hebrew ring text: Chrome drops RTL text on a textPath. Lay glyphs in visual order (reverse, keeping digit/latin runs intact)
# with bidi-override LTR on the clockwise path, so the ring reads correctly right-to-left from the top.
s=open(p).read()
a='<text font-family="Heebo" font-weight="800" font-size="14.5" fill="currentColor" letter-spacing=".6"><textPath href="#${id}" startOffset="0">${ring}</textPath></text>'
assert a in s,'ring'
s=s.replace(a,'<text font-family="Heebo" font-weight="800" font-size="14.5" fill="currentColor" letter-spacing=".6" direction="ltr" unicode-bidi="bidi-override" style="direction:ltr;unicode-bidi:bidi-override"><textPath href="#${id}" startOffset="0">${visualRing(ring)}</textPath></text>',1)
a='function stampSVG(word,sub,color,ring,seed){'
assert a in s
s=s.replace(a,"function visualRing(t){const runs=t.match(/[0-9A-Za-z.\\-+]+|[^0-9A-Za-z.\\-+]+/g)||[];return runs.reverse().map(r=>/^[0-9A-Za-z.\\-+]+$/.test(r)?r:[...r].reverse().join('')).join('')}\n"+a,1)
open(p,'w').write(s);print('ring ok')
