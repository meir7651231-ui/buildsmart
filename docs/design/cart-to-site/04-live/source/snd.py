# Synthesizes the film soundtrack from the app's SLOG (deterministic event log).
import numpy as np, wave, json, sys
log=json.load(open(sys.argv[1]));T=float(sys.argv[2]);SR=48000;N=int(SR*T);out=np.zeros(N);rng=np.random.default_rng(7)
def add(t,s,g=1):
    i=int(t*SR);n=min(len(s),N-i)
    if n>0 and i>=0: out[i:i+n]+=s[:n]*g
def env(n,a,d):t=np.arange(n)/SR;return np.minimum(t/a,1)*np.exp(-t/d)
def tap():n=int(SR*.07);t=np.arange(n)/SR;return rng.standard_normal(n)*env(n,.0004,.003)*.4+np.sin(2*np.pi*1900*t)*env(n,.0005,.006)*.3+np.sin(2*np.pi*150*t)*env(n,.001,.02)*.6
def tick():n=int(SR*.02);t=np.arange(n)/SR;return np.sin(2*np.pi*(3800+rng.random()*400)*t)*env(n,.0003,.003)
def stamp():
    n=int(SR*.45);t=np.arange(n)/SR
    body=np.sin(2*np.pi*58*t)*env(n,.001,.11)+np.sin(2*np.pi*96*t)*env(n,.001,.05)*.6
    slap=rng.standard_normal(n)*env(n,.0003,.012)*.9
    return body+slap
def pen():n=int(SR*.05);b=rng.standard_normal(n);b=np.convolve(b,np.ones(6)/6,'same');return b*env(n,.004,.02)
def tone(fs,d,a=.01,dec=.4):n=int(SR*d);t=np.arange(n)/SR;return sum(np.sin(2*np.pi*f*t)/(k+1) for k,f in enumerate(fs))*np.minimum(t/a,1)*np.exp(-t/dec)
G={'tap':(tap,.5),'tick':(tick,.16),'stamp':(stamp,.85),'pen':(pen,.22),'ok':(lambda:tone([880,1320],.45,.004,.18),.13),'send':(lambda:tone([523,659,784,1047],1.6,.01,.7),.26)}
for ms,k in log:
    if k in G: f,g=G[k];add(ms/1000,f(),g)
# warm pad: opening + closing
add(0,tone([110,165,220],4.0,.5,1.8),.16)
add(T-4.2,tone([131,196,262,330],4.2,.6,1.9),.16)
out=out/max(1e-9,np.max(np.abs(out)))*.85
w=wave.open(sys.argv[3],'wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR);w.writeframes((out*32767).astype(np.int16).tobytes());w.close();print('ok',len(log))
