import numpy as np, wave
SR=48000;T=15.2;N=int(SR*T);out=np.zeros(N);rng=np.random.default_rng(5)
def add(t,s,g=1):
    i=int(t*SR);n=min(len(s),N-i)
    if n>0: out[i:i+n]+=s[:n]*g
def env(n,a,d):t=np.arange(n)/SR;return np.minimum(t/a,1)*np.exp(-t/d)
def click(f=2600,b=170):
    n=int(SR*.1);t=np.arange(n)/SR
    return rng.standard_normal(n)*env(n,.0004,.003)*.5+np.sin(2*np.pi*f*t)*env(n,.0005,.006)*.3+np.sin(2*np.pi*b*t)*env(n,.001,.03)*.8
def tick(f=4200):
    n=int(SR*.03);t=np.arange(n)/SR;return np.sin(2*np.pi*f*t)*env(n,.0003,.004)
def thunk(f=70):
    n=int(SR*.3);t=np.arange(n)/SR;return np.sin(2*np.pi*f*t)*env(n,.001,.08)+rng.standard_normal(n)*env(n,.0005,.008)*.3
def tone(fs,d,a=.01,dec=.5):
    n=int(SR*d);t=np.arange(n)/SR;return sum(np.sin(2*np.pi*f*t)/(k+1) for k,f in enumerate(fs))*np.minimum(t/a,1)*np.exp(-t/dec)
def whoosh(d=.5):
    n=int(SR*d);x=rng.standard_normal(n);y=np.zeros(n);a=0
    for i in range(n):
        k=.02+.2*np.sin(np.pi*i/n);a+=k*(x[i]-a);y[i]=a
    return y*np.sin(np.pi*np.arange(n)/n)**2
add(0.2,tone([110,165,220],1.6,.05,.9),.25)
for t in [2.0,2.55]: add(t,click(),.6)
add(3.2,tone([660],.2,.005,.08),.08)
add(3.65,click(2000,140),.7);add(3.7,whoosh(.55),.35)
# drag ticks: value path
def dv(t):
    p=min(max((t-4.7)/2.5,0),1)
    e=lambda x:4*x**3 if x<.5 else 1-(-2*x+2)**3/2
    if p<.38: return 30*e(p/.38)
    if p<.5: return 30
    if p<.85: return 30+30*e((p-.5)/.35)
    return 60
prev=0
for i in range(int(4.6*1000),int(7.3*1000)):
    t=i/1000;v=int(dv(t))
    if v!=prev:
        add(t,tick(3800+rng.random()*600),.18);prev=v
for t,v in [(4.7+.38*2.5,30),(4.7+.85*2.5,60)]:
    add(t,thunk(60 if v==60 else 80),.8 if v==60 else .5)
add(7.7,click(2000,140),.7);add(7.75,whoosh(.5),.3);add(8.1,tone([880,1320],.5,.005,.25),.12)
add(8.7,whoosh(.6),.25)
for i in range(7): add(10.2+i*.1,tick(1500+i*200),.12)
add(11.0,tone([523,659,784,1047],1.6,.01,.7),.3)
add(13.4,tone([110,165,220,330],1.8,.05,1.0),.3)
out=out/np.max(np.abs(out))*.85
w=wave.open('sound2.wav','wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR);w.writeframes((out*32767).astype(np.int16).tobytes());w.close();print('ok')
