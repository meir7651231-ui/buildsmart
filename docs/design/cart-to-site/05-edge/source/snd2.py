# Film soundtrack from the app's deterministic event log (SLOG) + ambience. usage: snd2.py slog.json total_sec offset_sec out.wav
import numpy as np, wave, json, sys
log=json.load(open(sys.argv[1]));T=float(sys.argv[2]);OFF=float(sys.argv[3]);SR=48000;N=int(SR*T);out=np.zeros(N);rng=np.random.default_rng(7)
def add(t,s,g=1):
    i=int(t*SR);n=min(len(s),N-i)
    if n>0 and i>=0: out[i:i+n]+=s[:n]*g
def env(n,a,d):t=np.arange(n)/SR;return np.minimum(t/a,1)*np.exp(-t/d)
def lp(x,k):return np.convolve(x,np.ones(k)/k,'same')
def bp(x,lo,hi):return lp(x,lo)-lp(x,hi)
def tap():n=int(SR*.07);t=np.arange(n)/SR;return rng.standard_normal(n)*env(n,.0004,.003)*.4+np.sin(2*np.pi*1900*t)*env(n,.0005,.006)*.3+np.sin(2*np.pi*150*t)*env(n,.001,.02)*.6
def tick():n=int(SR*.02);t=np.arange(n)/SR;return np.sin(2*np.pi*(3800+rng.random()*400)*t)*env(n,.0003,.003)
def stamp():
    n=int(SR*.5);t=np.arange(n)/SR
    return np.sin(2*np.pi*55*t)*env(n,.001,.12)+np.sin(2*np.pi*92*t)*env(n,.001,.05)*.6+lp(rng.standard_normal(n),3)*env(n,.0003,.014)*.9
def pen():n=int(SR*.05);return lp(rng.standard_normal(n),5)*env(n,.004,.02)
def paper():n=int(SR*.45);x=bp(rng.standard_normal(n),2,10);am=1+.6*np.sin(np.arange(n)/SR*2*np.pi*23);return x*am*env(n,.03,.14)
def whoosh():n=int(SR*.8);x=bp(rng.standard_normal(n),6,40);t=np.arange(n)/SR;return x*np.sin(np.pi*t/(n/SR))**2
def rumble():n=int(SR*2.8);t=np.arange(n)/SR;x=lp(rng.standard_normal(n),220);return (x*6+np.sin(2*np.pi*42*t)*.3)*np.sin(np.pi*t/(n/SR))
def tone(fs,d,a=.01,dec=.4):n=int(SR*d);t=np.arange(n)/SR;return sum(np.sin(2*np.pi*f*t)/(k+1) for k,f in enumerate(fs))*np.minimum(t/a,1)*np.exp(-t/dec)
G={'tap':(tap,.45),'tick':(tick,.15),'stamp':(stamp,.9),'pen':(pen,.2),'paper':(paper,.35),'whoosh':(whoosh,.3),'rumble':(rumble,.35),'ok':(lambda:tone([880,1320],.45,.004,.18),.12),'send':(lambda:tone([523,659,784,1047],1.6,.01,.7),.22)}
for ms,k in log:
    if k in G: f,g=G[k];add(OFF+ms/1000,f(),g)
# ambience: distant site (low wind + far hammer taps), fades in/out
amb=lp(rng.standard_normal(N),400)*4;amb*=np.minimum(1,np.arange(N)/(SR*2))*np.minimum(1,(N-np.arange(N))/(SR*3))
out+=amb*.12
for k in range(int(T/1.7)):
    tt=1.0+k*1.7+rng.random()*.5
    if tt<T-4: add(tt,stamp()*.15,.18)
# music bed: opening + closing chords
add(0,tone([110,165,220,277],4.6,.6,2.0),.16)
add(T-6.0,tone([131,196,262,330,392],6.0,.8,2.4),.18)
out=out/max(1e-9,np.max(np.abs(out)))*.88
w=wave.open(sys.argv[4],'wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR);w.writeframes((out*32767).astype(np.int16).tobytes());w.close();print('ok',len(log))
